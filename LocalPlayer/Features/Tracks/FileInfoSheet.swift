import SwiftUI

struct FileInfoSheet: View {
    let trackID: UUID

    @Environment(AppServices.self) private var services

    var body: some View {
        FormSheet(title: "File info") {
            if let track = services.tracks.track(id: trackID) {
                Form {
                    Section("Song") {
                        row("Title", track.title)
                        row("Artist", track.artist.artistDisplay)
                        row("Album", track.originalAlbum.albumDisplay)
                        row("Duration", DurationFormatter.clock(track.duration))
                    }
                    .cardRow()

                    Section("File") {
                        row("Format", track.fileFormat)
                        row("Size", ByteFormatter.string(track.fileSize))
                        if let sampleRate = track.sampleRate {
                            row("Sample rate", String(format: "%.1f kHz", sampleRate / 1000))
                        }
                        if let bitrate = track.bitrate {
                            row("Bitrate", "\(Int((bitrate / 1000).rounded())) kbps")
                        }
                        row("Stored as", track.relativeFilePath)
                        row("Checksum", String(track.fileHash.prefix(16)) + "…")
                    }
                    .cardRow()

                    Section("History") {
                        LabeledContent("Imported") {
                            Text(track.dateAdded, format: .dateTime.day().month().year())
                        }
                        LabeledContent("Play count") { Text("\(track.playCount)") }
                        if let last = track.lastPlayedAt {
                            LabeledContent("Last played") {
                                Text(last, format: .dateTime.day().month().year())
                            }
                        }
                    }
                    .cardRow()
                }
            } else {
                EmptyStateView(systemImage: "questionmark.circle", title: "Song not found")
            }
        }
    }

    private func row(_ label: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent(label) {
            Text(verbatim: value)
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
        }
    }
}
