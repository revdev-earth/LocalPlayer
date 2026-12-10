import Foundation
import SwiftData

@Model
final class Tag {
    @Attribute(.unique) var id: UUID
    var name: String
    /// Hex color such as `#3478F6`.
    var color: String
    var createdAt: Date

    init(id: UUID = UUID(), name: String, color: String) {
        self.id = id
        self.name = name
        self.color = color
        self.createdAt = .now
    }
}
