import Foundation
import SwiftData

/// Something stored inside a virtual folder.
enum FolderEntry: Identifiable {
    case folder(Folder)
    case playlist(Playlist)
    case album(Album)

    var id: UUID {
        switch self {
        case .folder(let folder): folder.id
        case .playlist(let playlist): playlist.id
        case .album(let album): album.id
        }
    }
}

/// Virtual folders that group playlists, custom albums and other folders.
final class FolderService {
    private let context: ModelContext
    private let playlists: PlaylistService
    private let albums: AlbumService
    private let revision: LibraryRevision

    init(context: ModelContext, playlists: PlaylistService, albums: AlbumService, revision: LibraryRevision) {
        self.context = context
        self.playlists = playlists
        self.albums = albums
        self.revision = revision
    }

    // MARK: - Folders

    func all() -> [Folder] {
        (try? context.fetch(FetchDescriptor<Folder>(sortBy: [SortDescriptor(\.position), SortDescriptor(\.createdAt)]))) ?? []
    }

    func folder(id: UUID) -> Folder? {
        var descriptor = FetchDescriptor<Folder>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func rootFolders() -> [Folder] {
        all().filter { $0.parentFolderID == nil }
    }

    func children(of parentID: UUID?) -> [Folder] {
        all().filter { $0.parentFolderID == parentID }
    }

    @discardableResult
    func create(name: String, parentID: UUID? = nil) -> Folder {
        let position = (children(of: parentID).last?.position ?? -1) + 1
        let folder = Folder(name: name.trimmingCharacters(in: .whitespacesAndNewlines), parentFolderID: parentID, position: position)
        context.insert(folder)
        save()
        return folder
    }

    func rename(_ folder: Folder, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        folder.name = trimmed
        save()
    }

    /// Moves a folder under another one (or to the root). Refuses moves that would create a cycle.
    @discardableResult
    func move(_ folder: Folder, toParent parentID: UUID?) -> Bool {
        if let parentID {
            if parentID == folder.id || descendantIDs(of: folder.id).contains(parentID) { return false }
        }
        folder.parentFolderID = parentID
        folder.position = (children(of: parentID).last?.position ?? -1) + 1
        save()
        return true
    }

    /// Deletes the folder and its sub-folders. Playlists and albums inside are kept.
    func delete(_ folder: Folder) {
        let ids = descendantIDs(of: folder.id).union([folder.id])
        for folder in all() where ids.contains(folder.id) {
            for item in items(inFolderID: folder.id) { context.delete(item) }
            context.delete(folder)
        }
        save()
    }

    /// Folders a given folder can be moved into (excludes itself and its descendants).
    func validDestinations(for folder: Folder) -> [Folder] {
        let blocked = descendantIDs(of: folder.id).union([folder.id])
        return all().filter { !blocked.contains($0.id) }
    }

    func breadcrumb(for folderID: UUID) -> [Folder] {
        var path: [Folder] = []
        var current = folder(id: folderID)
        while let folder = current {
            path.insert(folder, at: 0)
            current = folder.parentFolderID.flatMap { self.folder(id: $0) }
        }
        return path
    }

    private func descendantIDs(of folderID: UUID) -> Set<UUID> {
        let all = all()
        var result = Set<UUID>()
        var queue = [folderID]
        while let next = queue.popLast() {
            for child in all where child.parentFolderID == next && !result.contains(child.id) {
                result.insert(child.id)
                queue.append(child.id)
            }
        }
        return result
    }

    // MARK: - Items

    private func items(inFolderID folderID: UUID) -> [FolderItem] {
        let descriptor = FetchDescriptor<FolderItem>(
            predicate: #Predicate { $0.folderID == folderID },
            sortBy: [SortDescriptor(\.position)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Sub-folders first, then playlists and albums in their manual order.
    func entries(in folderID: UUID) -> [FolderEntry] {
        var result: [FolderEntry] = children(of: folderID).map { .folder($0) }
        for item in items(inFolderID: folderID) {
            switch item.itemType {
            case .playlist:
                if let playlist = playlists.playlist(id: item.itemID) { result.append(.playlist(playlist)) }
            case .album:
                if let album = albums.album(id: item.itemID) { result.append(.album(album)) }
            }
        }
        return result
    }

    func itemCount(in folderID: UUID) -> Int {
        children(of: folderID).count + items(inFolderID: folderID).count
    }

    /// Places a playlist or album into a folder (or out of every folder when `folderID` is nil).
    /// An item lives in at most one folder.
    func moveItem(type: FolderItemType, itemID: UUID, toFolder folderID: UUID?) {
        removeReferences(toItemID: itemID)
        if let folderID {
            let position = (items(inFolderID: folderID).last?.position ?? -1) + 1
            context.insert(FolderItem(folderID: folderID, itemID: itemID, itemType: type, position: position))
        }
        save()
    }

    /// IDs of every playlist or album that lives inside some folder.
    func itemIDsInFolders() -> Set<UUID> {
        Set(((try? context.fetch(FetchDescriptor<FolderItem>())) ?? []).map(\.itemID))
    }

    func folderID(containing itemID: UUID) -> UUID? {
        var descriptor = FetchDescriptor<FolderItem>(predicate: #Predicate { $0.itemID == itemID })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor).first)?.folderID
    }

    /// Called when a playlist or album is deleted so no folder keeps a dangling reference.
    func removeReferences(toItemID itemID: UUID) {
        let descriptor = FetchDescriptor<FolderItem>(predicate: #Predicate { $0.itemID == itemID })
        for item in (try? context.fetch(descriptor)) ?? [] { context.delete(item) }
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
