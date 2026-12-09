import Foundation
import SwiftData

/// Imports songs and folders picked with the system file picker.
/// Copies files into private storage, skips duplicates and reports progress.
final class FileImportService {
    let session = ImportSession()

    private let context: ModelContext
    private let storage: StorageService
    private var task: Task<Void, Never>?
    /// Called whenever new tracks were saved so screens can refresh.
    var onLibraryChanged: @MainActor () -> Void = {}

    init(context: ModelContext, storage: StorageService = .shared) {
        self.context = context
        self.storage = storage
    }

    var isImporting: Bool { session.isRunning }

    func startImport(urls: [URL]) {
        guard !session.isRunning, !urls.isEmpty else { return }
        session.reset()
        session.isRunning = true
        task = Task { [weak self] in
            await self?.run(urls: urls)
        }
    }

    func cancel() {
        guard session.isRunning else { return }
        session.wasCancelled = true
        task?.cancel()
    }

    /// Hides the finished summary.
    func dismissSummary() {
        guard !session.isRunning else { return }
        session.reset()
    }

    // MARK: - Pipeline

    private func run(urls: [URL]) async {
        storage.ensureDirectories()
        var knownHashes = existingHashes()
        var pendingSaves = 0

        rootLoop: for root in urls {
            if Task.isCancelled { break }
            // Security-scoped access must stay open while the contents are read.
            let scoped = root.startAccessingSecurityScopedResource()
            defer { if scoped { root.stopAccessingSecurityScopedResource() } }

            let files = await ImportProcessor.collectFiles(root: root)
            session.total += files.count

            for file in files {
                if Task.isCancelled { break rootLoop }
                session.currentName = file.lastPathComponent

                let outcome = await ImportProcessor.prepare(file: file, knownHashes: knownHashes, storage: storage)
                switch outcome {
                case .imported(let draft):
                    insert(draft)
                    knownHashes.insert(draft.fileHash)
                    session.imported += 1
                    pendingSaves += 1
                    if pendingSaves >= 25 {
                        saveAndNotify()
                        pendingSaves = 0
                    }
                case .duplicate:
                    session.duplicates += 1
                case .incompatible(let name):
                    session.incompatible += 1
                    session.incompatibleNames.append(name)
                case .failed:
                    session.failed += 1
                }
                session.processed += 1
            }
        }

        saveAndNotify()
        session.currentName = ""
        session.isRunning = false
        session.isFinished = true
        task = nil
    }

    private func existingHashes() -> Set<String> {
        var descriptor = FetchDescriptor<Track>()
        descriptor.propertiesToFetch = [\.fileHash]
        let tracks = (try? context.fetch(descriptor)) ?? []
        return Set(tracks.map(\.fileHash))
    }

    private func insert(_ draft: ImportedTrackDraft) {
        let meta = draft.metadata
        let title = meta.title ?? draft.fallbackTitle
        let snapshot = TrackMetadataSnapshot(
            title: title,
            artist: meta.artist ?? "",
            albumArtist: meta.albumArtist ?? "",
            album: meta.album ?? "",
            genre: meta.genre ?? "",
            year: meta.year,
            trackNumber: meta.trackNumber,
            discNumber: meta.discNumber
        )
        let track = Track(
            id: draft.id,
            title: title,
            artist: snapshot.artist,
            albumArtist: snapshot.albumArtist,
            originalAlbum: snapshot.album,
            genre: snapshot.genre,
            year: snapshot.year,
            trackNumber: snapshot.trackNumber,
            discNumber: snapshot.discNumber,
            duration: meta.duration,
            relativeFilePath: draft.relativeFilePath,
            fileHash: draft.fileHash,
            fileFormat: draft.fileFormat,
            fileSize: draft.fileSize,
            sampleRate: meta.sampleRate,
            bitrate: meta.bitrate,
            originalArtworkPath: draft.artworkRelativePath,
            originalMetadata: try? JSONEncoder().encode(snapshot)
        )
        context.insert(track)
    }

    private func saveAndNotify() {
        try? context.save()
        onLibraryChanged()
    }
}
