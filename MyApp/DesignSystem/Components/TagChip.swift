import SwiftUI

/// Small pill showing a user tag with its color.
struct TagChip: View {
    let name: String
    let colorHex: String
    var isSelected = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(AppColors.tag(colorHex))
                .frame(width: 8, height: 8)
            Text(verbatim: name)
                .appFont(.filter)
                .foregroundStyle(AppColors.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: AppSize.filterHeight)
        .background(isSelected ? AppColors.accentDark : AppColors.card, in: Capsule())
        .overlay {
            Capsule().strokeBorder(isSelected ? AppColors.accent : Color.clear, lineWidth: 1)
        }
    }
}

/// Compact colored card used when browsing tags from the Search screen.
struct TagCard: View {
    let name: String
    let colorHex: String
    let count: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: AppSize.cardRadius, style: .continuous)
                .fill(AppColors.tag(colorHex))
                .overlay {
                    // Soft diagonal shading, as in the reference design.
                    LinearGradient(colors: [.white.opacity(0.18), .black.opacity(0.28)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .clipShape(RoundedRectangle(cornerRadius: AppSize.cardRadius, style: .continuous))
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name)
                    .appFont(.trackTitle, weight: .bold)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text("\(count) songs")
                    .appFont(.secondary)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(AppSpacing.medium)
        }
        .frame(height: 84)
    }
}
