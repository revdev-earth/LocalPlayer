import Foundation
import SwiftData

/// Ordered relation between a track and a playlist or custom album.
/// `position` is explicit so the manual order survives relaunches.
@Model
final class CollectionTrack {
    @Attribute(.unique) var id: UUID
    var collectionID: UUID
    var collectionTypeRaw: String
    var trackID: UUID
    var position: Int
    var dateAdded: Date

    var collectionType: CollectionKind {
        get { CollectionKind(rawValue: collectionTypeRaw) ?? .playlist }
        set { collectionTypeRaw = newValue.rawValue }
    }

    init(collectionID: UUID, collectionType: CollectionKind, trackID: UUID, position: Int) {
        self.id = UUID()
        self.collectionID = collectionID
        self.collectionTypeRaw = collectionType.rawValue
        self.trackID = trackID
        self.position = position
        self.dateAdded = .now
    }
}
