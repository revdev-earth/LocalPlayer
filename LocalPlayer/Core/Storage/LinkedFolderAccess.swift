import Foundation

/// Keeps linked folders open (security-scoped) for the whole life of the app, so songs can be
/// played and read from their original location.
nonisolated final class LinkedFolderAccess: @unchecked Sendable {
    static let shared = LinkedFolderAccess()

    private let lock = NSLock()
    private var roots: [UUID: URL] = [:]

    /// Remembers a folder that was just picked (the picker already granted access).
    func register(id: UUID, url: URL) {
        _ = url.startAccessingSecurityScopedResource()
        lock.withLock { roots[id] = url }
    }

    /// Reopens a folder from its bookmark. `refreshed` carries new bookmark data when the old one went stale.
    func open(id: UUID, bookmark: Data) -> (url: URL, refreshed: Data?)? {
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            return nil
        }
        _ = url.startAccessingSecurityScopedResource()
        lock.withLock { roots[id] = url }
        return (url, stale ? (try? url.bookmarkData()) : nil)
    }

    func rootURL(for id: UUID) -> URL? {
        lock.withLock { roots[id] }
    }

    func url(for id: UUID, relativePath: String) -> URL? {
        rootURL(for: id)?.appendingPathComponent(relativePath)
    }
}
