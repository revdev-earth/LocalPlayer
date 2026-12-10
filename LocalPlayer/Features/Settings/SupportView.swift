import StoreKit
import SwiftUI

/// Optional tip jar, reached only from Settings.
struct SupportView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        @Bindable var support = services.support
        Form {
            Section {
                Text("Local Player is free: no ads, no subscription, every feature included. If you enjoy it, you can support it.")
                    .appFont(.body)
            }
            .cardRow()

            Section {
                switch support.loadState {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity)
                case .unavailable:
                    Text("Support options are not available right now. Check your connection and try again.")
                        .foregroundStyle(AppColors.textSecondary)
                    Button("Try again") { Task { await support.load() } }
                case .loaded:
                    ForEach(SupportTier.allCases) { tier in
                        if let product = support.products[tier] {
                            row(tier, price: product.displayPrice)
                        }
                    }
                }
            } footer: {
                Text("One-time payment through the App Store. It does not unlock anything.")
            }
            .cardRow()
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.backgroundSecondary)
        .navigationTitle("Support")
        .navigationBarTitleDisplayMode(.inline)
        .task { await support.load() }
        .alert("Thank you!", isPresented: $support.showThanks) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your support keeps Local Player going.")
        }
        .alert("The purchase could not be completed", isPresented: $support.showError) {
            Button("OK", role: .cancel) {}
        }
    }

    private func row(_ tier: SupportTier, price: String) -> some View {
        Button {
            Task { await services.support.purchase(tier) }
        } label: {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: tier.systemImage)
                    .foregroundStyle(AppColors.accentLight)
                    .frame(width: AppSize.icon)
                VStack(alignment: .leading, spacing: 2) {
                    if tier.isSuggested {
                        Text("Our suggestion")
                            .appFont(.tabLabel)
                            .foregroundStyle(AppColors.accentLight)
                    }
                    Text(tier.title)
                        .appFont(.trackTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text(tier.subtitle)
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                }
                Spacer()
                if services.support.purchasing == tier {
                    ProgressView()
                } else {
                    Text(verbatim: price)
                        .appFont(.itemTitle)
                        .foregroundStyle(AppColors.accentLight)
                }
            }
        }
        .disabled(services.support.purchasing != nil)
    }
}
