import Foundation
import SwiftData

/// Relation between a track and a tag. A track can have many tags.
@Model
final class TrackTag {
    var trackID: UUID
    var tagID: UUID

    init(trackID: UUID, tagID: UUID) {
        self.trackID = trackID
        self.tagID = tagID
    }
}
