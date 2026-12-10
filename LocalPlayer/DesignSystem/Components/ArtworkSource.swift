import Foundation

/// Describes which images may represent an item. Priority:
/// custom image, original cover, automatic collage, default placeholder.
nonisolated struct ArtworkSource: Hashable, Sendable {
    var customPath: String?
    var originalPath: String?
    /// Covers used to build a collage when no custom/original image exists.
    var collagePaths: [String] = []

    static let empty = ArtworkSource()

    /// Image paths to render: one path for a single image, up to four for a collage, none for the placeholder.
    var resolvedPaths: [String] {
        if let customPath, !customPath.isEmpty { return [customPath] }
        if let originalPath, !originalPath.isEmpty { return [originalPath] }
        var seen = Set<String>()
        let unique = collagePaths.filter { !$0.isEmpty && seen.insert($0).inserted }
        return Array(unique.prefix(4))
    }
}
