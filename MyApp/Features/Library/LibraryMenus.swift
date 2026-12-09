import SwiftUI

/// Context-menu actions of library items, shared by the Library, Folder and Search screens.

struct PlaylistMenuItems: View {
    let playlist: Playlist
    var isInFolder = false

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    var body: some View {
        Button { play(shuffle: false) } label: { Label("Play", systemImage: "play") }
        Button { play(shuffle: true) } label: { Label("Shuffle play", systemImage: "shuffle") }
        Divider()
        Button { ui.present(.editPlaylist(id: playlist.id)) } label: { Label("Edit details", systemImage: "pencil") }
        Button {
            services.playlists.duplicate(playlist)
            ui.showToast(L10n.string("Playlist duplicated"))
        } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
        Button { ui.present(.moveFolderItem(type: .playlist, id: playlist.id)) } label: {
            Label("Move to folder", systemImage: "folder")
        }
        if isInFolder {
            Button {
                services.folders.moveItem(type: .playlist, itemID: playlist.id, toFolder: nil)
            } label: { Label("Remove from folder", systemImage: "folder.badge.minus") }
        }
        Divider()
        Button(role: .destructive) { ui.pendingDeletion = .playlist(playlist.id) } label: {
            Label("Delete playlist", systemImage: "trash")
        }
    }

    private func play(shuffle: Bool) {
        let tracks = services.playlists.tracks(in: playlist)
        guard !tracks.isEmpty else { return }
        services.player.play(
            tracks: tracks, startIndex: shuffle ? Int.random(in: 0..<tracks.count) : 0, shuffle: shuffle,
            source: PlaybackSource(name: playlist.name, collectionID: playlist.id)
        )
    }
}

struct AlbumMenuItems: View {
    let album: Album
    var isInFolder = false

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    var body: some View {
        Button { play(shuffle: false) } label: { Label("Play", systemImage: "play") }
        Button { play(shuffle: true) } label: { Label("Shuffle play", systemImage: "shuffle") }
        Divider()
        Button { ui.present(.editAlbum(id: album.id)) } label: { Label("Edit details", systemImage: "pencil") }
        Button { ui.present(.moveFolderItem(type: .album, id: album.id)) } label: {
            Label("Move to folder", systemImage: "folder")
        }
        if isInFolder {
            Button {
                services.folders.moveItem(type: .album, itemID: album.id, toFolder: nil)
            } label: { Label("Remove from folder", systemImage: "folder.badge.minus") }
        }
        Divider()
        Button(role: .destructive) { ui.pendingDeletion = .album(album.id) } label: {
            Label("Delete album", systemImage: "trash")
        }
    }

    private func play(shuffle: Bool) {
        let tracks = services.albums.tracks(in: album)
        guard !tracks.isEmpty else { return }
        services.player.play(
            tracks: tracks, startIndex: shuffle ? Int.random(in: 0..<tracks.count) : 0, shuffle: shuffle,
            source: PlaybackSource(name: album.name, collectionID: nil)
        )
    }
}

struct FolderMenuItems: View {
    let folder: Folder

    @Environment(AppUIState.self) private var ui

    var body: some View {
        Button { ui.present(.newFolder(parentID: folder.id)) } label: {
            Label("New folder inside", systemImage: "folder.badge.plus")
        }
        Button { ui.present(.renameFolder(id: folder.id)) } label: { Label("Rename", systemImage: "pencil") }
        Button { ui.present(.moveFolder(id: folder.id)) } label: { Label("Move to folder", systemImage: "folder") }
        Divider()
        Button(role: .destructive) { ui.pendingDeletion = .folder(folder.id) } label: {
            Label("Delete folder", systemImage: "trash")
        }
    }
}

struct TagMenuItems: View {
    let tag: Tag

    @Environment(AppUIState.self) private var ui

    var body: some View {
        Button { ui.present(.editTag(id: tag.id)) } label: { Label("Edit tag", systemImage: "pencil") }
        Divider()
        Button(role: .destructive) { ui.pendingDeletion = .tag(tag.id) } label: {
            Label("Delete tag", systemImage: "trash")
        }
    }
}
