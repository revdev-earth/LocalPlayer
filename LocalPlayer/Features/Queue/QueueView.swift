import SwiftUI

/// Playback queue. Editing it never changes the playlist or album it came from.
struct QueueView: View {
    @Environment(AppServices.self) private var services

    /// Same row spacing as the other song lists.
    private var rowInsets: EdgeInsets {
        EdgeInsets(top: 0, leading: AppSpacing.margin, bottom: 0, trailing: AppSpacing.margin)
    }

    var body: some View {
        let player = services.player
        let upNext = player.upNextTracks
        FormSheet(title: "Queue") {
            List {
                if let current = player.currentTrack {
                    Section {
                        TrackRow(
                            title: current.title, subtitle: current.artist.artistDisplay,
                            artwork: current.artworkSource, isCurrent: true, isPlaying: player.isPlaying
                        ) { EmptyView() }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(rowInsets)
                    } header: {
                        Text("Now playing")
                    }
                }

                Section {
                    if upNext.isEmpty {
                        Text("Nothing is queued after this song.")
                            .appFont(.secondary)
                            .foregroundStyle(AppColors.textSecondary)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    ForEach(Array(upNext.enumerated()), id: \.offset) { offset, track in
                        TrackRow(title: track.title, subtitle: track.artist.artistDisplay, artwork: track.artworkSource) {
                            EmptyView()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { player.playUpNext(at: offset) }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(rowInsets)
                    }
                    .onMove { source, destination in
                        player.moveUpNext(from: source, to: destination)
                    }
                    .onDelete { offsets in
                        player.removeUpNext(at: offsets)
                    }
                    if !upNext.isEmpty {
                        Button(role: .destructive) {
                            player.clearUpNext()
                        } label: {
                            Label("Clear queue", systemImage: "trash")
                                .frame(maxWidth: .infinity, minHeight: AppSize.minTouch)
                        }
                        .listRowBackground(AppColors.card)
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    if !player.source.name.isEmpty {
                        Text("Next from \(player.source.name)")
                    } else {
                        Text("Next in queue")
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // Always show the drag handles and delete buttons.
            .environment(\.editMode, .constant(.active))
        }
        .presentationDetents([.large])
    }
}
