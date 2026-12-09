import SwiftUI

struct EmptyStateView: View {
    let systemImage: String
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Image(systemName: systemImage)
                .font(.system(size: 40))
                .foregroundStyle(AppColors.textTertiary)
            Text(title)
                .appFont(.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .appFont(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .appFont(.itemTitle, weight: .semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 40)
                        .background(AppColors.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, AppSpacing.small)
            }
        }
        .padding(AppSpacing.xLarge)
        .frame(maxWidth: .infinity)
    }
}
