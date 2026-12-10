import SwiftUI

/// Import progress card with cancel and a final summary.
struct ImportProgressView: View {
    let session: ImportSession
    let onCancel: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack {
                Text(titleKey)
                    .appFont(.sectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Spacer()
                if session.isRunning {
                    Button("Cancel", role: .cancel, action: onCancel)
                        .appFont(.itemTitle, weight: .semibold)
                        .foregroundStyle(AppColors.accentLight)
                } else {
                    Button("Done", action: onDismiss)
                        .appFont(.itemTitle, weight: .semibold)
                        .foregroundStyle(AppColors.accentLight)
                }
            }

            ProgressView(value: session.fraction)
                .tint(AppColors.accent)

            if session.isRunning {
                Text(verbatim: session.currentName)
                    .appFont(.secondary)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(1)
            }

            Text("\(session.processed) of \(session.total)")
                .appFont(.time)
                .foregroundStyle(AppColors.textTertiary)

            if session.isFinished && session.total == 0 && !session.wasCancelled {
                Label("No audio files were found. Pick the folder that contains your songs (subfolders are included).",
                      systemImage: "questionmark.folder")
                    .appFont(.secondary)
                    .foregroundStyle(AppColors.textSecondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                summaryLine("Imported: \(session.imported)", systemImage: "checkmark.circle.fill", show: true)
                summaryLine("Duplicates skipped: \(session.duplicates)", systemImage: "square.on.square", show: session.duplicates > 0)
                summaryLine("Incompatible files: \(session.incompatible)", systemImage: "exclamationmark.triangle.fill", show: session.incompatible > 0)
                summaryLine("Could not be read: \(session.failed)", systemImage: "xmark.octagon.fill", show: session.failed > 0)
            }
        }
        .padding(AppSpacing.large)
        .background(AppColors.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, AppSpacing.margin)
        .task(id: session.isFinished) {
            guard session.isFinished, !hasProblems else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { onDismiss() }
        }
    }

    /// Summaries with something to read stay open until the user taps "Done".
    private var hasProblems: Bool {
        session.total == 0 || session.failed > 0 || session.incompatible > 0
    }

    private var titleKey: LocalizedStringKey {
        if session.isRunning { return "Importing…" }
        return session.wasCancelled ? "Import cancelled" : "Import finished"
    }

    @ViewBuilder
    private func summaryLine(_ text: LocalizedStringKey, systemImage: String, show: Bool) -> some View {
        if show {
            Label(text, systemImage: systemImage)
                .appFont(.secondary)
                .foregroundStyle(AppColors.textSecondary)
        }
    }
}
