import Foundation

/// Locations of every file the app owns. Paths stored in the database are always
/// relative to `baseURL`, so they survive app container moves.
nonisolated struct StorageService: Sendable {
    static let shared = StorageService()

    let baseURL: URL

    init(baseURL: URL? = nil) {
        if let baseURL {
            self.baseURL = baseURL
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.baseURL = support.appendingPathComponent("MusicLibrary", isDirectory: true)
        }
    }

    // Relative folder names
    static let audioFolder = "Audio"
    static let artworkFolder = "Artwork"
    static let customArtworkFolder = "CustomArtwork"

    func directory(_ relative: String) -> URL {
        baseURL.appendingPathComponent(relative, isDirectory: true)
    }

    func url(forRelativePath path: String) -> URL {
        baseURL.appendingPathComponent(path)
    }

    func ensureDirectories() {
        for folder in [Self.audioFolder, Self.artworkFolder, Self.customArtworkFolder] {
            try? FileManager.default.createDirectory(at: directory(folder), withIntermediateDirectories: true)
        }
    }

    func fileExists(relativePath: String) -> Bool {
        FileManager.default.fileExists(atPath: url(forRelativePath: relativePath).path)
    }

    func deleteFile(relativePath: String?) {
        guard let relativePath, !relativePath.isEmpty else { return }
        try? FileManager.default.removeItem(at: url(forRelativePath: relativePath))
    }

    func write(_ data: Data, toRelativePath path: String) throws {
        let url = url(forRelativePath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    /// Same as `usedBytes()` but guaranteed to run off the main actor.
    @concurrent func measuredBytes() async -> Int64 {
        usedBytes()
    }

    /// Total bytes used by the library folder. Walks the disk: call off the main thread.
    func usedBytes() -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: baseURL,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            if values?.isRegularFile == true {
                total += Int64(values?.fileSize ?? 0)
            }
        }
        return total
    }
}
