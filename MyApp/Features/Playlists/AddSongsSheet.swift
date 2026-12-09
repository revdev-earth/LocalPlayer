import SwiftUI

/// Picks songs from the library to add to a playlist or custom album.
struct AddSongsSheet: View {
    let destination: SongDestination

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var query = ""
    @State private var selection = Set<UUID>()
    @State private var existing = Set<UUID>()
    @State private var allTracks: [Track] = []

    private var filtered: [Track] {
        let tokens = TextNormalizer.fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return allTracks }
        return allTracks.filter { track in tokens.allSatisfy { track.searchKey.contains($0) } }
    }

    var body: some View {
        FormSheet(
            title: "Add songs",
            confirmTitle: "Add",
            canConfirm: !selection.isEmpty,
            onConfirm: add
        ) {
            VStack(spacing: 0) {
                SearchBar(text: $query, prompt: "Search songs")
                    .padding(.horizontal, AppSpacing.margin)
                    .padding(.vertical, AppSpacing.small)

                if allTracks.isEmpty {
                    EmptyStateView(systemImage: "music.note", title: "Your library is empty",
                                   message: "Import songs first, then add them here.")
                } else {
                    List(filtered, id: \.id) { track in
                        let isInCollection = existing.contains(track.id)
                        let isSelected = selection.contains(track.id)
                        Button {
                            guard !isInCollection else { return }
                            if isSelected { selection.remove(track.id) } else { selection.insert(track.id) }
                        } label: {
                            TrackRow(title: track.title, subtitle: track.artist.artistDisplay, artwork: track.artworkSource) {
                                Image(systemName: isInCollection ? "checkmark.circle.fill" : (isSelected ? "checkmark.circle.fill" : "circle"))
                                    .foregroundStyle(isInCollection ? AppColors.textTertiary : (isSelected ? AppColors.accent : AppColors.textTertiary))
                                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                            }
                            .opacity(isInCollection ? 0.5 : 1)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        allTracks = TrackSorter.sort(services.tracks.all(), by: .alphabetical)
        switch destination {
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) {
                existing = Set(services.playlists.tracks(in: playlist).map(\.id))
            }
        case .album(let id):
            if let album = services.albums.album(id: id) {
                existing = Set(services.albums.tracks(in: album).map(\.id))
            }
        }
    }

    private func add() {
        // Keep library order for the new songs.
        let ids = allTracks.map(\.id).filter { selection.contains($0) }
        switch destination {
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) {
                services.playlists.add(trackIDs: ids, to: playlist)
                ui.showToast(L10n.format("Added to %@", playlist.name))
            }
        case .album(let id):
            if let album = services.albums.album(id: id) {
                services.albums.add(trackIDs: ids, to: album)
                ui.showToast(L10n.format("Added to %@", album.name))
            }
        }
    }
}
