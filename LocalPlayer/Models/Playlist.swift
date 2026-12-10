import Foundation
import SwiftData

@Model
final class Playlist {
    @Attribute(.unique) var id: UUID
    var name: String
    var descriptionText: String
    var artworkPath: String?
    var createdAt: Date
    var updatedAt: Date
    var lastPlayedAt: Date?

    init(id: UUID = UUID(), name: String, descriptionText: String = "", artworkPath: String? = nil) {
        self.id = id
        self.name = name
        self.descriptionText = descriptionText
        self.artworkPath = artworkPath
        self.createdAt = .now
        self.updatedAt = .now
        self.lastPlayedAt = nil
    }
}
