import SwiftUI

/// Adds songs to an existing playlist or custom album, or starts a new one.
struct AddToCollectionSheet: View {
    let kind: CollectionKind
    let trackIDs: [UUID]

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    private struct Item: Identifiable {
        let id: UUID
        let name: String
        let artwork: ArtworkSource
        let count: Int
        let containsTrack: Bool
    }

    @State private var items: [Item] = []

    var body: some View {
        FormSheet(title: kind == .playlist ? "Add to playlist" : "Add to custom album") {
            List {
                Button {
                    ui.present(kind == .playlist ? .newPlaylist(trackIDs: trackIDs) : .newAlbum(trackIDs: trackIDs))
                } label: {
                    HStack(spacing: AppSpacing.medium) {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(AppColors.accentLight)
                            .frame(width: 56, height: 56)
                            .background(AppColors.card, in: RoundedRectangle(cornerRadius: AppSize.cardRadius, style: .continuous))
                        Text(kind == .playlist ? "New playlist" : "New custom album")
                            .appFont(.itemTitle)
                            .foregroundStyle(AppColors.textPrimary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .cardRow()

                ForEach(items) { item in
                    Button {
                        add(to: item)
                    } label: {
                        CollectionRow(
                            title: item.name,
                            subtitle: Text("\(item.count) songs"),
                            artwork: item.artwork,
                            symbol: kind == .playlist ? "music.note.list" : "square.stack",
                            artworkSize: 56,
                            trailing: {
                                if item.containsTrack {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppColors.accent)
                                }
                            }
                        )
                    }
                    .buttonStyle(.plain)
                    .cardRow()
                }
            }
            .listStyle(.plain)
        }
        .task(id: services.revision.value) { load() }
    }

    private func load() {
        let single = trackIDs.count == 1 ? trackIDs[0] : nil
        switch kind {
        case .playlist:
            let containing = single.map { services.playlists.playlistIDs(containing: $0) } ?? []
            items = services.playlists.all().map { playlist in
                let tracks = services.playlists.tracks(in: playlist)
                return Item(id: playlist.id, name: playlist.name,
                            artwork: ArtworkResolver.collection(customPath: playlist.artworkPath, tracks: tracks),
                            count: tracks.count, containsTrack: containing.contains(playlist.id))
            }
        case .album:
            let containing = single.map { services.albums.albumIDs(containing: $0) } ?? []
            items = services.albums.all().map { album in
                let tracks = services.albums.tracks(in: album)
                return Item(id: album.id, name: album.name,
                            artwork: ArtworkResolver.collection(customPath: album.artworkPath, tracks: tracks),
                            count: tracks.count, containsTrack: containing.contains(album.id))
            }
        }
    }

    private func add(to item: Item) {
        switch kind {
        case .playlist:
            if let playlist = services.playlists.playlist(id: item.id) {
                services.playlists.add(trackIDs: trackIDs, to: playlist)
            }
        case .album:
            if let album = services.albums.album(id: item.id) {
                services.albums.add(trackIDs: trackIDs, to: album)
            }
        }
        ui.showToast(L10n.format("Added to %@", item.name))
        dismiss()
    }
}
