import Foundation
import SwiftData

/// Content of a virtual folder: a playlist, a custom album or another folder.
@Model
final class FolderItem {
    @Attribute(.unique) var id: UUID
    var folderID: UUID
    var itemID: UUID
    var itemTypeRaw: String
    var position: Int

    var itemType: FolderItemType {
        get { FolderItemType(rawValue: itemTypeRaw) ?? .playlist }
        set { itemTypeRaw = newValue.rawValue }
    }

    init(folderID: UUID, itemID: UUID, itemType: FolderItemType, position: Int) {
        self.id = UUID()
        self.folderID = folderID
        self.itemID = itemID
        self.itemTypeRaw = itemType.rawValue
        self.position = position
    }
}
