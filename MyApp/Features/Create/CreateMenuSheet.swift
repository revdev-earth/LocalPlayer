import SwiftUI

/// Compact sheet opened by the "Create" tab.
struct CreateMenuSheet: View {
    @Environment(AppUIState.self) private var ui

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Create")
                .appFont(.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
                .padding(.horizontal, AppSpacing.margin)
                .padding(.top, AppSpacing.large)
                .padding(.bottom, AppSpacing.small)

            row("Import songs", subtitle: "Pick audio files from Files", icon: "square.and.arrow.down") {
                startImport(.songs)
            }
            row("Link music folder", subtitle: "Play your songs where they are: no copies, always in sync", icon: "folder.badge.plus") {
                startImport(.folder)
            }
            row("Create playlist", subtitle: "A list with your own order", icon: "music.note.list") {
                ui.presentFromCreateMenu(.newPlaylist(trackIDs: []))
            }
            row("Create custom album", subtitle: "Independent from song metadata", icon: "square.stack") {
                ui.presentFromCreateMenu(.newAlbum(trackIDs: []))
            }
            row("Create folder", subtitle: "Group playlists and albums", icon: "folder") {
                ui.presentFromCreateMenu(.newFolder(parentID: nil))
            }
            row("Create tag", subtitle: "Classify songs your way", icon: "tag") {
                ui.presentFromCreateMenu(.newTag)
            }
            Spacer(minLength: 0)
        }
    }

    private func startImport(_ mode: ImportMode) {
        ui.isCreateMenuPresented = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            ui.importMode = mode
        }
    }

    private func row(_ title: LocalizedStringKey, subtitle: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: icon)
                    .font(.system(size: AppSize.icon))
                    .foregroundStyle(AppColors.accentLight)
                    .frame(width: 40, height: 40)
                    .background(AppColors.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .appFont(.itemTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text(subtitle)
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, AppSpacing.margin)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
