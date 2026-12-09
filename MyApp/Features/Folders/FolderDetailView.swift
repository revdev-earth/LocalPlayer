import SwiftUI

/// Contents of a virtual folder: sub-folders, playlists and custom albums.
struct FolderDetailView: View {
    let folderID: UUID

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    @State private var folder: Folder?
    @State private var entries: [FolderEntry] = []

    var body: some View {
        List {
            if entries.isEmpty {
                EmptyStateView(
                    systemImage: "folder", title: "This folder is empty",
                    message: "Create a folder here, or use “Move to folder” on a playlist or album.",
                    actionTitle: "New folder", action: { ui.present(.newFolder(parentID: folderID)) }
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            ForEach(entries) { entry in
                row(entry)
                    .listRowInsets(EdgeInsets(top: 4, leading: AppSpacing.margin, bottom: 4, trailing: AppSpacing.margin))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .navigationTitle(folder?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { ui.present(.newFolder(parentID: folderID)) } label: {
                        Label("New folder", systemImage: "folder.badge.plus")
                    }
                    if let folder {
                        Button { ui.present(.renameFolder(id: folder.id)) } label: { Label("Rename", systemImage: "pencil") }
                        Button(role: .destructive) { ui.pendingDeletion = .folder(folder.id) } label: {
                            Label("Delete folder", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                }
            }
        }
        .appScreenBackground()
        .task(id: services.revision.value) { load() }
    }

    @ViewBuilder
    private func row(_ entry: FolderEntry) -> some View {
        switch entry {
        case .folder(let folder):
            NavRow(route: .folder(folder.id)) {
                FolderRow(title: folder.name, subtitle: Text("\(services.folders.itemCount(in: folder.id)) items")) { EmptyView() }
            }
            .contextMenu { FolderMenuItems(folder: folder) }
        case .playlist(let playlist):
            NavRow(route: .playlist(playlist.id)) {
                PlaylistRow(
                    title: playlist.name,
                    subtitle: Text("Playlist"),
                    artwork: ArtworkResolver.collection(customPath: playlist.artworkPath, tracks: services.playlists.tracks(in: playlist))
                ) { EmptyView() }
            }
            .contextMenu { PlaylistMenuItems(playlist: playlist, isInFolder: true) }
        case .album(let album):
            NavRow(route: .album(album.id)) {
                AlbumRow(
                    title: album.name,
                    subtitle: Text("Custom album"),
                    artwork: ArtworkResolver.collection(customPath: album.artworkPath, tracks: services.albums.tracks(in: album))
                ) { EmptyView() }
            }
            .contextMenu { AlbumMenuItems(album: album, isInFolder: true) }
        }
    }

    private func load() {
        guard let current = services.folders.folder(id: folderID) else {
            dismiss()
            return
        }
        folder = current
        entries = services.folders.entries(in: folderID)
    }
}
