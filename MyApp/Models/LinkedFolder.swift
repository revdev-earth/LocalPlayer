import Foundation
import SwiftData

/// A folder of the user's Files that is linked instead of copied: its songs are played from where
/// they live, so no space is used and changes made by other devices that sync the folder show up.
@Model
final class LinkedFolder {
    @Attribute(.unique) var id: UUID
    var name: String
    /// Security-scoped bookmark that lets the app reopen the folder in later launches.
    var bookmarkData: Data
    var createdAt: Date
    /// Files (relative to the folder) the user removed from the library; sync does not bring them back.
    var excludedPaths: [String] = []

    init(id: UUID = UUID(), name: String, bookmarkData: Data) {
        self.id = id
        self.name = name
        self.bookmarkData = bookmarkData
        self.createdAt = .now
    }
}
