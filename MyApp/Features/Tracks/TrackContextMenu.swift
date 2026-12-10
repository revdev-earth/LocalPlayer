import SwiftUI

/// Actions of the song menu. Removing a song from a collection is clearly separate
/// from deleting its file from the library, which asks for confirmation.
struct TrackMenuItems: View {
    let track: Track
    var context = TrackMenuContext()

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    var body: some View {
        Button {
            services.favorites.toggle(track)
        } label: {
            Label(track.isFavorite ? "Remove from favorites" : "Add to favorites",
                  systemImage: track.isFavorite ? "heart.slash" : "heart")
        }

        Button { ui.present(.addToPlaylist(trackIDs: [track.id])) } label: {
            Label("Add to playlist", systemImage: "music.note.list")
        }
        Button { ui.present(.addToAlbum(trackIDs: [track.id])) } label: {
            Label("Add to custom album", systemImage: "square.stack")
        }

        Divider()

        Button {
            services.player.playNext(track)
            ui.showToast(L10n.string("Will play next"))
        } label: {
            Label("Play next", systemImage: "text.line.first.and.arrowtriangle.forward")
        }
        Button {
            services.player.addToQueue(track)
            ui.showToast(L10n.string("Added to queue"))
        } label: {
            Label("Add to queue", systemImage: "text.line.last.and.arrowtriangle.forward")
        }

        Divider()

        Button { ui.present(.editTags(trackIDs: [track.id])) } label: {
            Label("Edit tags", systemImage: "tag")
        }
        Button { ui.present(.editMetadata(trackID: track.id)) } label: {
            Label("Edit metadata", systemImage: "pencil")
        }
        Button { ui.present(.changeCover(trackID: track.id)) } label: {
            Label("Change cover", systemImage: "photo")
        }
        if track.isLinked {
            Button { ui.present(.moveLocalTrack(trackID: track.id)) } label: {
                Label("Move to another folder", systemImage: "folder.badge.gearshape")
            }
        }
        Button { ui.present(.fileInfo(trackID: track.id)) } label: {
            Label("File info", systemImage: "info.circle")
        }

        Divider()

        if let remove = context.removeFromCollection {
            Button(role: .destructive, action: remove) {
                Label(context.removeTitle, systemImage: "minus.circle")
            }
        }
        Button(role: .destructive) {
            ui.pendingDeletion = .tracks([track.id])
        } label: {
            Label("Delete from library", systemImage: "trash")
        }
        if track.isLinked {
            Button(role: .destructive) {
                ui.pendingDeletion = .trackFiles([track.id])
            } label: {
                Label("Delete file from folder", systemImage: "trash.slash")
            }
        }
    }
}

/// Menu for several selected songs (selection mode).
struct TrackBatchMenuItems: View {
    let trackIDs: [UUID]
    var removeFromCollection: (() -> Void)?
    var removeTitle: LocalizedStringKey = "Remove from this collection"

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    private var tracks: [Track] { services.tracks.tracks(ids: trackIDs) }

    var body: some View {
        Button { ui.present(.addToPlaylist(trackIDs: trackIDs)) } label: {
            Label("Add to playlist", systemImage: "music.note.list")
        }
        Button { ui.present(.addToAlbum(trackIDs: trackIDs)) } label: {
            Label("Add to custom album", systemImage: "square.stack")
        }
        Button { ui.present(.editTags(trackIDs: trackIDs)) } label: {
            Label("Edit tags", systemImage: "tag")
        }
        Button { services.favorites.setFavorite(tracks, to: true) } label: {
            Label("Add to favorites", systemImage: "heart")
        }
        Divider()
        Button {
            services.player.playNext(tracks)
            ui.showToast(L10n.string("Will play next"))
        } label: {
            Label("Play next", systemImage: "text.line.first.and.arrowtriangle.forward")
        }
        Button {
            services.player.addToQueue(tracks)
            ui.showToast(L10n.string("Added to queue"))
        } label: {
            Label("Add to queue", systemImage: "text.line.last.and.arrowtriangle.forward")
        }
        Divider()
        if let removeFromCollection {
            Button(role: .destructive, action: removeFromCollection) {
                Label(removeTitle, systemImage: "minus.circle")
            }
        }
        Button(role: .destructive) {
            ui.pendingDeletion = .tracks(trackIDs)
        } label: {
            Label("Delete from library", systemImage: "trash")
        }
        let linkedIDs = tracks.filter(\.isLinked).map(\.id)
        if !linkedIDs.isEmpty {
            Button(role: .destructive) {
                ui.pendingDeletion = .trackFiles(linkedIDs)
            } label: {
                Label("Delete files from folder", systemImage: "trash.slash")
            }
        }
    }
}
