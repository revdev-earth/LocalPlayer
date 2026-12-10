import Foundation
import Observation

/// Sheets that can be opened from any screen (context menus, create menu, player).
enum AppSheet: Identifiable {
    case newPlaylist(trackIDs: [UUID])
    case newAlbum(trackIDs: [UUID])
    case newFolder(parentID: UUID?)
    case newTag
    case editTag(id: UUID)
    case addToPlaylist(trackIDs: [UUID])
    case addToAlbum(trackIDs: [UUID])
    case editTags(trackIDs: [UUID])
    case editMetadata(trackID: UUID)
    case fileInfo(trackID: UUID)
    case changeCover(trackID: UUID)
    case editPlaylist(id: UUID)
    case editAlbum(id: UUID)
    case renameFolder(id: UUID)
    case moveFolderItem(type: FolderItemType, id: UUID)
    case moveFolder(id: UUID)
    case moveLocalTrack(trackID: UUID)
    case addSongs(destination: SongDestination)
    case queue
    case settings

    var id: String {
        switch self {
        case .newPlaylist: "newPlaylist"
        case .newAlbum: "newAlbum"
        case .newFolder(let parent): "newFolder-\(parent?.uuidString ?? "root")"
        case .newTag: "newTag"
        case .editTag(let id): "editTag-\(id)"
        case .addToPlaylist: "addToPlaylist"
        case .addToAlbum: "addToAlbum"
        case .editTags: "editTags"
        case .editMetadata(let id): "editMetadata-\(id)"
        case .fileInfo(let id): "fileInfo-\(id)"
        case .changeCover(let id): "changeCover-\(id)"
        case .editPlaylist(let id): "editPlaylist-\(id)"
        case .editAlbum(let id): "editAlbum-\(id)"
        case .renameFolder(let id): "renameFolder-\(id)"
        case .moveFolderItem(_, let id): "moveFolderItem-\(id)"
        case .moveFolder(let id): "moveFolder-\(id)"
        case .moveLocalTrack(let id): "moveLocalTrack-\(id)"
        case .addSongs(let destination): "addSongs-\(destination.id)"
        case .queue: "queue"
        case .settings: "settings"
        }
    }
}

/// Collection that receives songs chosen in the "add songs" picker.
enum SongDestination: Hashable {
    case playlist(UUID)
    case album(UUID)

    var id: UUID {
        switch self {
        case .playlist(let id), .album(let id): id
        }
    }
}

enum ImportMode: Identifiable {
    case songs
    case folder

    var id: Self { self }
}

/// Destructive actions that need confirmation before running.
enum PendingDeletion: Identifiable {
    case tracks([UUID])
    /// Deletes the real files of linked songs from their folder.
    case trackFiles([UUID])
    case playlist(UUID)
    case album(UUID)
    case folder(UUID)
    case tag(UUID)

    var id: String {
        switch self {
        case .tracks(let ids): "tracks-\(ids.count)-\(ids.first?.uuidString ?? "")"
        case .trackFiles(let ids): "trackFiles-\(ids.count)-\(ids.first?.uuidString ?? "")"
        case .playlist(let id): "playlist-\(id)"
        case .album(let id): "album-\(id)"
        case .folder(let id): "folder-\(id)"
        case .tag(let id): "tag-\(id)"
        }
    }
}

/// Global UI state: selected tab, presented player/sheets, import picker and toasts.
@Observable
final class AppUIState {
    var selectedTab: AppTab = .home
    var isPlayerPresented = false
    var isCreateMenuPresented = false
    var importMode: ImportMode?
    var sheet: AppSheet?
    var pendingDeletion: PendingDeletion?
    var toast: String?

    private var toastTask: Task<Void, Never>?

    func present(_ sheet: AppSheet) {
        self.sheet = sheet
    }

    /// Opens a sheet after the create menu has dismissed.
    func presentFromCreateMenu(_ sheet: AppSheet) {
        isCreateMenuPresented = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            self.sheet = sheet
        }
    }

    func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            self.toast = nil
        }
    }
}
