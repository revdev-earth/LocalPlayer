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
    /// Called with songs whose file disappeared from a linked folder.
    var onLinkedFilesMissing: @MainActor ([Track]) -> Void = { _ in }
    private var isSyncing = false
    private var lastSync: Date?
    /// Minimum time between the automatic syncs that run whenever the app becomes active.
    private static let autoSyncInterval: TimeInterval = 10 * 60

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

            // Folders are linked (played in place); single songs are copied.
            let linked = Self.isDirectory(root) ? linkFolder(root) : nil
            var knownLinked = linked.map { linkedPaths(of: $0.id) } ?? []

            let files = await ImportProcessor.collectFiles(root: root)
            session.total += files.count

            for file in files {
                if Task.isCancelled { break rootLoop }
                session.currentName = file.lastPathComponent

                let outcome: PrepareOutcome
                if let linked {
                    let relative = Self.relativePath(of: file, root: root)
                    if knownLinked.contains(relative) {
                        outcome = .duplicate(file.lastPathComponent)
                    } else {
                        outcome = await ImportProcessor.prepareLinked(file: file, relativePath: relative, folderID: linked.id, storage: storage)
                        knownLinked.insert(relative)
                    }
                } else {
                    outcome = await ImportProcessor.prepare(file: file, knownHashes: knownHashes, storage: storage)
                }
                switch outcome {
                case .imported(let draft):
                    insert(draft, sourceFolder: Self.sourceFolder(of: file, root: root), linkedFolderID: linked?.id)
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

    // MARK: - Linked folders

    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// Path of a file inside `root` ("Sub/song.mp3"), independent of symlinks like /private/var.
    private static func relativePath(of file: URL, root: URL) -> String {
        // Files listed under `root` share its path, so no symlink lookups are needed.
        let rawRoot = root.pathComponents
        let rawFile = file.pathComponents
        if rawFile.count > rawRoot.count, rawFile.starts(with: rawRoot) {
            return rawFile.dropFirst(rawRoot.count).joined(separator: "/")
        }
        let rootParts = root.resolvingSymlinksInPath().pathComponents
        let fileParts = file.resolvingSymlinksInPath().pathComponents
        guard fileParts.starts(with: rootParts) else { return file.lastPathComponent }
        return fileParts.dropFirst(rootParts.count).joined(separator: "/")
    }

    private func linkedPaths(of folderID: UUID) -> Set<String> {
        let descriptor = FetchDescriptor<Track>(predicate: #Predicate { $0.linkedFolderID == folderID })
        return Set(((try? context.fetch(descriptor)) ?? []).map(\.relativeFilePath))
    }

    /// Finds the linked folder for a picked folder, or creates it. Picking it again lifts earlier removals.
    private func linkFolder(_ root: URL) -> LinkedFolder? {
        let target = root.resolvingSymlinksInPath().path
        let existing = (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? []
        if let match = existing.first(where: { LinkedFolderAccess.shared.rootURL(for: $0.id)?.resolvingSymlinksInPath().path == target }) {
            match.excludedPaths = []
            return match
        }
        guard let bookmark = try? root.bookmarkData() else { return nil }
        let folder = LinkedFolder(name: root.lastPathComponent, bookmarkData: bookmark)
        context.insert(folder)
        LinkedFolderAccess.shared.register(id: folder.id, url: root)
        return folder
    }

    /// Reopens every linked folder, adds songs that appeared and drops songs whose file is gone.
    /// Runs silently (no progress card) at launch and whenever the app becomes active.
    /// `automatic` syncs are skipped when one ran recently; manual ones always run.
    func syncLinkedFolders(automatic: Bool = false) {
        guard !session.isRunning, !isSyncing else { return }
        if automatic, let lastSync, Date().timeIntervalSince(lastSync) < Self.autoSyncInterval { return }
        isSyncing = true
        Task { [weak self] in
            await self?.runSync()
            self?.lastSync = .now
            self?.isSyncing = false
        }
    }

    private func runSync() async {
        storage.ensureDirectories()
        var changed = false
        for folder in (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? [] {
            if session.isRunning { break }
            guard let opened = LinkedFolderAccess.shared.open(id: folder.id, bookmark: folder.bookmarkData) else { continue }
            if let refreshed = opened.refreshed { folder.bookmarkData = refreshed }
            let root = opened.url
            guard FileManager.default.fileExists(atPath: root.path) else { continue }

            let files = await ImportProcessor.collectFiles(root: root)
            let folderID = folder.id
            let tracks = (try? context.fetch(FetchDescriptor<Track>(predicate: #Predicate { $0.linkedFolderID == folderID }))) ?? []
            var known = Set(tracks.map(\.relativeFilePath))
            let excluded = Set(folder.excludedPaths)
            var present = Set<String>()

            for file in files {
                let relative = Self.relativePath(of: file, root: root)
                present.insert(relative)
                guard !known.contains(relative), !excluded.contains(relative) else { continue }
                known.insert(relative)
                if case .imported(let draft) = await ImportProcessor.prepareLinked(file: file, relativePath: relative, folderID: folderID, storage: storage) {
                    insert(draft, sourceFolder: Self.sourceFolder(of: file, root: root, rootIsDirectory: true), linkedFolderID: folderID)
                    changed = true
                }
            }

            // An empty listing more likely means the folder is unreadable right now than that it was emptied.
            if !files.isEmpty {
                let missing = tracks.filter { !present.contains($0.relativeFilePath) }
                if !missing.isEmpty {
                    onLinkedFilesMissing(missing)
                    changed = true
                }
            }
        }
        if changed { saveAndNotify() } else { try? context.save() }
    }

    private func existingHashes() -> Set<String> {
        var descriptor = FetchDescriptor<Track>()
        descriptor.propertiesToFetch = [\.fileHash]
        let tracks = (try? context.fetch(descriptor)) ?? []
        return Set(tracks.map(\.fileHash))
    }

    /// "Root/Sub" for a file found inside a picked folder; empty when the song was picked on its own.
    private static func sourceFolder(of file: URL, root: URL, rootIsDirectory: Bool? = nil) -> String {
        let isDirectory = rootIsDirectory ?? ((try? root.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true)
        guard isDirectory else { return "" }
        var rootParts = root.pathComponents
        var folderParts = file.deletingLastPathComponent().pathComponents
        if !folderParts.starts(with: rootParts) {
            rootParts = root.resolvingSymlinksInPath().pathComponents
            folderParts = file.resolvingSymlinksInPath().deletingLastPathComponent().pathComponents
        }
        guard folderParts.count >= rootParts.count, folderParts.starts(with: rootParts) else { return "" }
        return ([rootParts.last].compactMap { $0 } + folderParts.dropFirst(rootParts.count)).joined(separator: "/")
    }

    private func insert(_ draft: ImportedTrackDraft, sourceFolder: String, linkedFolderID: UUID? = nil) {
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
        track.sourceFolder = sourceFolder
        track.linkedFolderID = linkedFolderID
        context.insert(track)
    }

    private func saveAndNotify() {
        try? context.save()
        onLibraryChanged()
    }
}
