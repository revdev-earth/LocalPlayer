import SwiftUI

/// Which presentation layer a host belongs to. The full player is a full-screen cover, and
/// SwiftUI cannot present a sheet from a view that is already presenting it, so the player
/// hosts its own sheets while the root hosts everything else.
enum SheetPresenter {
    case root
    case player
}

private struct AppSheetHost: ViewModifier {
    let presenter: SheetPresenter
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    private var isActive: Bool {
        ui.isPlayerPresented == (presenter == .player)
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: sheetBinding) { sheet in
                AppSheetContent(sheet: sheet)
                    .presentationBackground(AppColors.backgroundSecondary)
            }
            .alert(
                deletionTitle,
                isPresented: Binding(
                    get: { isActive && ui.pendingDeletion != nil },
                    set: { if !$0 { ui.pendingDeletion = nil } }
                ),
                presenting: ui.pendingDeletion
            ) { deletion in
                Button("Delete", role: .destructive) { perform(deletion) }
                Button("Cancel", role: .cancel) {}
            } message: { deletion in
                Text(deletionMessage(deletion))
            }
    }

    private var sheetBinding: Binding<AppSheet?> {
        Binding(
            get: { isActive ? ui.sheet : nil },
            set: { newValue in
                if let newValue {
                    ui.sheet = newValue
                } else if isActive {
                    ui.sheet = nil
                }
            }
        )
    }

    // MARK: - Deletion confirmation

    private var deletionTitle: LocalizedStringKey {
        switch ui.pendingDeletion {
        case .tracks(let ids): ids.count > 1 ? "Delete songs from library?" : "Delete song from library?"
        case .trackFiles(let ids): ids.count > 1 ? "Delete files from folder?" : "Delete file from folder?"
        case .playlist: "Delete playlist?"
        case .album: "Delete album?"
        case .folder: "Delete folder?"
        case .tag: "Delete tag?"
        case nil: ""
        }
    }

    private func deletionMessage(_ deletion: PendingDeletion) -> LocalizedStringKey {
        switch deletion {
        case .tracks:
            "This permanently removes the audio file stored in the app, its covers, tags and playlist entries. The original file on your device or iCloud is not changed. This cannot be undone."
        case .trackFiles:
            "The audio files are deleted from your folder and the songs leave the library. If the folder is synced with other devices (Syncthing, iCloud…), the files will be deleted there too. This cannot be undone."
        case .playlist:
            "The playlist will be deleted. Your songs stay in the library."
        case .album:
            "The custom album will be deleted. Your songs stay in the library."
        case .folder:
            "The folder and its sub-folders will be deleted. Playlists and albums inside are kept."
        case .tag:
            "The tag will be removed from every song. Your songs stay in the library."
        }
    }

    private func perform(_ deletion: PendingDeletion) {
        switch deletion {
        case .tracks(let ids):
            services.library.delete(services.tracks.tracks(ids: ids))
            ui.showToast(L10n.string("Deleted from library"))
        case .trackFiles(let ids):
            let count = services.library.deleteLinkedFiles(services.tracks.tracks(ids: ids))
            ui.showToast(count == ids.count ? L10n.string("Files deleted") : L10n.string("Some files could not be deleted"))
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) { services.playlists.delete(playlist) }
        case .album(let id):
            if let album = services.albums.album(id: id) { services.albums.delete(album) }
        case .folder(let id):
            if let folder = services.folders.folder(id: id) { services.folders.delete(folder) }
        case .tag(let id):
            if let tag = services.tags.tag(id: id) { services.tags.delete(tag) }
        }
        ui.pendingDeletion = nil
    }
}

extension View {
    func appSheetHost(_ presenter: SheetPresenter) -> some View {
        modifier(AppSheetHost(presenter: presenter))
    }
}

/// Maps an `AppSheet` to its view.
struct AppSheetContent: View {
    let sheet: AppSheet

    var body: some View {
        switch sheet {
        case .newPlaylist(let ids): CollectionEditorSheet(mode: .newPlaylist(trackIDs: ids))
        case .newAlbum(let ids): CollectionEditorSheet(mode: .newAlbum(trackIDs: ids))
        case .editPlaylist(let id): CollectionEditorSheet(mode: .editPlaylist(id: id))
        case .editAlbum(let id): CollectionEditorSheet(mode: .editAlbum(id: id))
        case .newFolder(let parent): FolderNameSheet(mode: .create(parentID: parent))
        case .renameFolder(let id): FolderNameSheet(mode: .rename(id: id))
        case .newTag: TagEditorSheet(mode: .create)
        case .editTag(let id): TagEditorSheet(mode: .edit(id: id))
        case .addToPlaylist(let ids): AddToCollectionSheet(kind: .playlist, trackIDs: ids)
        case .addToAlbum(let ids): AddToCollectionSheet(kind: .album, trackIDs: ids)
        case .editTags(let ids): EditTagsSheet(trackIDs: ids)
        case .editMetadata(let id): EditMetadataSheet(trackID: id)
        case .fileInfo(let id): FileInfoSheet(trackID: id)
        case .changeCover(let id): ChangeTrackCoverSheet(trackID: id)
        case .moveFolderItem(let type, let id): MoveToFolderSheet(target: .item(type: type, id: id))
        case .moveFolder(let id): MoveToFolderSheet(target: .folder(id: id))
        case .moveLocalTrack(let id): MoveToLocalFolderSheet(trackID: id)
        case .addSongs(let destination): AddSongsSheet(destination: destination)
        case .queue: QueueView()
        case .settings: SettingsView()
        }
    }
}
