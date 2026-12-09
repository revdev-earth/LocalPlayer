import SwiftUI

/// Create or edit a playlist or custom album: name, optional description and cover.
struct CollectionEditorSheet: View {
    enum Mode {
        case newPlaylist(trackIDs: [UUID])
        case newAlbum(trackIDs: [UUID])
        case editPlaylist(id: UUID)
        case editAlbum(id: UUID)
    }

    let mode: Mode

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var name = ""
    @State private var descriptionText = ""
    @State private var change = CoverChange.none
    @State private var currentArtwork = ArtworkSource.empty
    @State private var didLoad = false

    private var title: LocalizedStringKey {
        switch mode {
        case .newPlaylist: "New playlist"
        case .newAlbum: "New custom album"
        case .editPlaylist, .editAlbum: "Edit details"
        }
    }

    private var isPlaylist: Bool {
        switch mode {
        case .newPlaylist, .editPlaylist: true
        case .newAlbum, .editAlbum: false
        }
    }

    private var isEditing: Bool {
        switch mode {
        case .editPlaylist, .editAlbum: true
        case .newPlaylist, .newAlbum: false
        }
    }

    var body: some View {
        FormSheet(
            title: title,
            confirmTitle: isEditing ? "Save" : "Create",
            canConfirm: !name.trimmingCharacters(in: .whitespaces).isEmpty,
            onConfirm: save
        ) {
            Form {
                Section {
                    CoverEditorView(
                        current: currentArtwork,
                        symbol: isPlaylist ? "music.note.list" : "square.stack",
                        change: $change
                    )
                    .padding(.vertical, AppSpacing.small)
                }
                .listRowBackground(Color.clear)

                Section {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $descriptionText, axis: .vertical)
                        .lineLimit(1...4)
                }
                .cardRow()
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        switch mode {
        case .newPlaylist:
            name = L10n.format("My playlist #%lld", services.playlists.count() + 1)
        case .newAlbum:
            name = L10n.format("My album #%lld", services.albums.count() + 1)
        case .editPlaylist(let id):
            guard let playlist = services.playlists.playlist(id: id) else { return }
            name = playlist.name
            descriptionText = playlist.descriptionText
            currentArtwork = ArtworkResolver.collection(
                customPath: playlist.artworkPath, tracks: services.playlists.tracks(in: playlist))
        case .editAlbum(let id):
            guard let album = services.albums.album(id: id) else { return }
            name = album.name
            descriptionText = album.descriptionText
            currentArtwork = ArtworkResolver.collection(
                customPath: album.artworkPath, tracks: services.albums.tracks(in: album))
        }
    }

    private func save() {
        let change = change
        let name = name
        let description = descriptionText
        let services = services
        let mode = mode

        Task {
            // Store the new image first so the collection is saved only once.
            var newPath: String?
            if case .set(let image) = change {
                newPath = await services.artwork.saveCustomImage(image)
            }
            switch mode {
            case .newPlaylist(let ids):
                let playlist = services.playlists.create(name: name, descriptionText: description, trackIDs: ids)
                if let newPath { services.playlists.setArtwork(playlist, path: newPath) }
                if !ids.isEmpty { ui.showToast(L10n.format("Added to %@", playlist.name)) }
            case .newAlbum(let ids):
                let album = services.albums.create(name: name, descriptionText: description, trackIDs: ids)
                if let newPath { services.albums.setArtwork(album, path: newPath) }
                if !ids.isEmpty { ui.showToast(L10n.format("Added to %@", album.name)) }
            case .editPlaylist(let id):
                guard let playlist = services.playlists.playlist(id: id) else { return }
                services.playlists.update(playlist, name: name, descriptionText: description)
                switch change {
                case .set where newPath != nil: services.playlists.setArtwork(playlist, path: newPath)
                case .remove: services.playlists.setArtwork(playlist, path: nil)
                default: break
                }
            case .editAlbum(let id):
                guard let album = services.albums.album(id: id) else { return }
                services.albums.update(album, name: name, descriptionText: description)
                switch change {
                case .set where newPath != nil: services.albums.setArtwork(album, path: newPath)
                case .remove: services.albums.setArtwork(album, path: nil)
                default: break
                }
            }
        }
    }
}
