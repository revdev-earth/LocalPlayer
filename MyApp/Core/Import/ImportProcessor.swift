import Foundation

nonisolated struct ImportedTrackDraft: Sendable {
    var id: UUID
    var relativeFilePath: String
    var fileHash: String
    var fileFormat: String
    var fileSize: Int64
    var metadata: ExtractedMetadata
    var artworkRelativePath: String?
    var fallbackTitle: String
}

nonisolated enum PrepareOutcome: Sendable {
    case imported(ImportedTrackDraft)
    case duplicate(String)
    case incompatible(String)
    case failed(String)
}

/// File-system heavy steps of an import. Everything here runs off the main actor.
nonisolated enum ImportProcessor {
    private enum CopyResult {
        case duplicate
        case copied(hash: String, size: Int64)
        case failed
    }

    /// Lists the files to process for a picked URL: the URL itself, or every audio file
    /// found recursively when it is a folder.
    @concurrent static func collectFiles(root: URL) async -> [URL] {
        let values = try? root.resourceValues(forKeys: [.isDirectoryKey])
        guard values?.isDirectory == true else { return [root] }
        return audioFiles(in: root)
    }

    /// Synchronous on purpose: `FileManager.DirectoryEnumerator` cannot be iterated from async code.
    private static func audioFiles(in root: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var files: [URL] = []
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            guard AudioFileSupport.supportedExtensions.contains(ext)
                    || AudioFileSupport.knownUnsupportedExtensions.contains(ext) else { continue }
            files.append(url)
        }
        return files.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    /// Reads a file where it lives (linked folder) without copying it. Only the cover is stored.
    @concurrent static func prepareLinked(file: URL, relativePath: String, folderID: UUID, storage: StorageService) async -> PrepareOutcome {
        let name = file.lastPathComponent
        let ext = file.pathExtension.lowercased()
        guard AudioFileSupport.supportedExtensions.contains(ext) else { return .incompatible(name) }
        // Files managed by a provider (iCloud, sync apps) may not be materialized yet: a coordinated read
        // makes the system bring them in before the audio engine opens them.
        guard materialize(file) else { return .failed(name) }
        do {
            let metadata = try await MetadataService.extract(from: file)
            let id = UUID()
            var artworkPath: String?
            if let data = metadata.artworkData {
                let artExt = data.starts(with: [0x89, 0x50]) ? "png" : "jpg"
                let path = "\(StorageService.artworkFolder)/\(id.uuidString).\(artExt)"
                try? storage.write(data, toRelativePath: path)
                artworkPath = path
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
            return .imported(ImportedTrackDraft(
                id: id,
                relativeFilePath: relativePath,
                fileHash: "linked:\(folderID.uuidString):\(relativePath)",
                fileFormat: metadata.codec ?? ext.uppercased(),
                fileSize: size,
                metadata: metadata,
                artworkRelativePath: artworkPath,
                fallbackTitle: file.deletingPathExtension().lastPathComponent
            ))
        } catch {
            // The extension is supported, so this is a read problem rather than a format one.
            return .failed(name)
        }
    }

    /// Reads one byte under file coordination so the file is really available.
    private static func materialize(_ file: URL) -> Bool {
        var available = false
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &error) { url in
            if let handle = try? FileHandle(forReadingFrom: url) {
                available = (try? handle.read(upToCount: 1)) != nil
                try? handle.close()
            }
        }
        return available && error == nil
    }

    /// Hashes, de-duplicates, copies into private storage, validates with the audio engine
    /// and extracts metadata and artwork. The original file is never modified.
    @concurrent static func prepare(file: URL, knownHashes: Set<String>, storage: StorageService) async -> PrepareOutcome {
        let name = file.lastPathComponent
        let ext = file.pathExtension.lowercased()
        guard AudioFileSupport.supportedExtensions.contains(ext) else { return .incompatible(name) }

        let id = UUID()
        let relativePath = "\(StorageService.audioFolder)/\(id.uuidString).\(ext)"
        let destination = storage.url(forRelativePath: relativePath)

        // Coordinated read makes iCloud Drive download the file when it is not local yet.
        var copyResult = CopyResult.failed
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &coordinationError) { readURL in
            do {
                let hash = try FileHasher.sha256(of: readURL)
                if knownHashes.contains(hash) {
                    copyResult = .duplicate
                    return
                }
                try FileManager.default.copyItem(at: readURL, to: destination)
                let size = (try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? Int64) ?? 0
                copyResult = .copied(hash: hash, size: size)
            } catch {
                copyResult = .failed
            }
        }
        if coordinationError != nil { return .failed(name) }

        switch copyResult {
        case .duplicate:
            return .duplicate(name)
        case .failed:
            try? FileManager.default.removeItem(at: destination)
            return .failed(name)
        case .copied(let hash, let size):
            do {
                let metadata = try await MetadataService.extract(from: destination)
                var artworkPath: String?
                if let data = metadata.artworkData {
                    let artExt = data.starts(with: [0x89, 0x50]) ? "png" : "jpg"
                    let path = "\(StorageService.artworkFolder)/\(id.uuidString).\(artExt)"
                    try? storage.write(data, toRelativePath: path)
                    artworkPath = path
                }
                let draft = ImportedTrackDraft(
                    id: id,
                    relativeFilePath: relativePath,
                    fileHash: hash,
                    fileFormat: metadata.codec ?? ext.uppercased(),
                    fileSize: size,
                    metadata: metadata,
                    artworkRelativePath: artworkPath,
                    fallbackTitle: file.deletingPathExtension().lastPathComponent
                )
                return .imported(draft)
            } catch {
                // The audio engine rejected the file: remove the copy and report it.
                try? FileManager.default.removeItem(at: destination)
                return .incompatible(name)
            }
        }
    }
}
