import SwiftUI

struct SectionHeader: View {
    let title: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .appFont(.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .appFont(.secondary, weight: .semibold)
                        .foregroundStyle(AppColors.accentLight)
                        .frame(minHeight: AppSize.minTouch)
                }
            }
        }
        .padding(.horizontal, AppSpacing.margin)
    }
}
