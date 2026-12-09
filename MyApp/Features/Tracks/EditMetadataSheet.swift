import SwiftUI

/// Edits a song's metadata in the app database. The audio file itself is never modified,
/// and the original values can be restored.
struct EditMetadataSheet: View {
    let trackID: UUID

    @Environment(AppServices.self) private var services

    private struct Draft {
        var title = ""
        var artist = ""
        var albumArtist = ""
        var album = ""
        var genre = ""
        var year = ""
        var trackNumber = ""
        var discNumber = ""
    }

    @State private var draft = Draft()
    @State private var didLoad = false
    @State private var confirmRestore = false

    var body: some View {
        let track = services.tracks.track(id: trackID)
        FormSheet(
            title: "Edit metadata",
            canConfirm: !draft.title.trimmingCharacters(in: .whitespaces).isEmpty,
            onConfirm: { save(track) }
        ) {
            Form {
                Section {
                    field("Title", text: $draft.title)
                    field("Artist", text: $draft.artist)
                    field("Album artist", text: $draft.albumArtist)
                    field("Album", text: $draft.album)
                    field("Genre", text: $draft.genre)
                }
                .cardRow()

                Section {
                    field("Year", text: $draft.year, numeric: true)
                    field("Track number", text: $draft.trackNumber, numeric: true)
                    field("Disc number", text: $draft.discNumber, numeric: true)
                }
                .cardRow()

                Section {
                    if track?.hasEditedMetadata == true {
                        Button("Restore original metadata", role: .destructive) {
                            confirmRestore = true
                        }
                    }
                } footer: {
                    Text("Changes are saved inside the app. The audio file is never modified.")
                }
                .cardRow()
            }
        }
        .onAppear { load(track) }
        .alert("Restore original metadata?", isPresented: $confirmRestore) {
            Button("Restore", role: .destructive) {
                if let track {
                    services.library.restoreOriginalMetadata(track)
                    load(track, force: true)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your edits to this song's information will be replaced by what the file originally contained.")
        }
    }

    private func field(_ label: LocalizedStringKey, text: Binding<String>, numeric: Bool = false) -> some View {
        LabeledContent(label) {
            TextField("", text: text)
                .multilineTextAlignment(.trailing)
                .keyboardType(numeric ? .numberPad : .default)
                .foregroundStyle(AppColors.textPrimary)
        }
        .foregroundStyle(AppColors.textSecondary)
    }

    private func load(_ track: Track?, force: Bool = false) {
        guard let track, !didLoad || force else { return }
        didLoad = true
        draft = Draft(
            title: track.title, artist: track.artist, albumArtist: track.albumArtist,
            album: track.originalAlbum, genre: track.genre,
            year: track.year.map(String.init) ?? "",
            trackNumber: track.trackNumber.map(String.init) ?? "",
            discNumber: track.discNumber.map(String.init) ?? ""
        )
    }

    private func save(_ track: Track?) {
        guard let track else { return }
        services.library.updateMetadata(track, to: TrackMetadataSnapshot(
            title: draft.title, artist: draft.artist, albumArtist: draft.albumArtist,
            album: draft.album, genre: draft.genre,
            year: Int(draft.year.trimmingCharacters(in: .whitespaces)),
            trackNumber: Int(draft.trackNumber.trimmingCharacters(in: .whitespaces)),
            discNumber: Int(draft.discNumber.trimmingCharacters(in: .whitespaces))
        ))
    }
}
