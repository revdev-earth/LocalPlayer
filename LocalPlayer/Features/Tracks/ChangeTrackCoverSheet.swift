import SwiftUI

/// Assigns a custom cover to a song, or goes back to the original one.
struct ChangeTrackCoverSheet: View {
    let trackID: UUID

    @Environment(AppServices.self) private var services
    @State private var change = CoverChange.none

    var body: some View {
        let track = services.tracks.track(id: trackID)
        FormSheet(title: "Change cover", canConfirm: hasChange, onConfirm: { save(track) }) {
            ScrollView {
                VStack(spacing: AppSpacing.large) {
                    CoverEditorView(
                        current: track?.artworkSource ?? .empty,
                        showsRemove: track?.customArtworkPath != nil || isSet,
                        change: $change
                    )
                    Text("The custom cover replaces the original one only inside this app.")
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppSpacing.xLarge)
                }
                .padding(.top, AppSpacing.xLarge)
            }
        }
    }

    private var isSet: Bool {
        if case .set = change { return true }
        return false
    }

    private var hasChange: Bool {
        if case .none = change { return false }
        return true
    }

    private func save(_ track: Track?) {
        guard let track else { return }
        switch change {
        case .none: break
        case .set(let image): Task { await services.library.setCustomArtwork(track, image: image) }
        case .remove: Task { await services.library.setCustomArtwork(track, image: nil) }
        }
    }
}
