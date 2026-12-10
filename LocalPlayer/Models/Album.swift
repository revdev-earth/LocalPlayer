import Foundation
import SwiftData

/// A custom album, independent from the albums found in file metadata.
@Model
final class Album {
    @Attribute(.unique) var id: UUID
    var name: String
    var descriptionText: String
    var artworkPath: String?
    var createdAt: Date
    var updatedAt: Date

    init(id: UUID = UUID(), name: String, descriptionText: String = "", artworkPath: String? = nil) {
        self.id = id
        self.name = name
        self.descriptionText = descriptionText
        self.artworkPath = artworkPath
        self.createdAt = .now
        self.updatedAt = .now
    }
}
