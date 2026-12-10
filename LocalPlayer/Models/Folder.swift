import Foundation
import SwiftData

/// A virtual folder. Independent from the physical folders of the imported files.
@Model
final class Folder {
    @Attribute(.unique) var id: UUID
    var name: String
    var parentFolderID: UUID?
    var createdAt: Date
    var position: Int

    init(id: UUID = UUID(), name: String, parentFolderID: UUID? = nil, position: Int = 0) {
        self.id = id
        self.name = name
        self.parentFolderID = parentFolderID
        self.createdAt = .now
        self.position = position
    }
}
