import SwiftUI

/// Compact search field with a clear button.
struct SearchBar: View {
    @Binding var text: String
    var prompt: LocalizedStringKey = "Search"
    var autoFocus = false

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppColors.textSecondary)
            TextField(prompt, text: $text)
                .appFont(.body)
                .foregroundStyle(AppColors.textPrimary)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColors.textTertiary)
                        .frame(minWidth: AppSize.minTouch, minHeight: AppSize.minTouch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, AppSpacing.medium)
        .padding(.trailing, text.isEmpty ? AppSpacing.medium : 0)
        .frame(height: 40)
        .background(AppColors.card, in: RoundedRectangle(cornerRadius: AppSize.cardRadius, style: .continuous))
        .onAppear { if autoFocus { isFocused = true } }
    }
}
