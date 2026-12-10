import Observation
import StoreKit

/// Optional tips to the developer, sold as consumable in-app purchases. They unlock nothing.
@Observable
final class SupportService {
    enum LoadState { case loading, loaded, unavailable }

    private(set) var loadState = LoadState.loading
    private(set) var products: [SupportTier: Product] = [:]
    private(set) var purchasing: SupportTier?
    var showThanks = false
    var showError = false

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        // Finishes purchases completed outside the buy button (Ask to Buy, interrupted payments).
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.finish(result)
            }
        }
    }

    deinit { updates?.cancel() }

    func load() async {
        guard products.isEmpty else { return }
        loadState = .loading
        let found = (try? await Product.products(for: SupportTier.allCases.map(\.productID))) ?? []
        for product in found {
            if let tier = SupportTier.allCases.first(where: { $0.productID == product.id }) {
                products[tier] = product
            }
        }
        loadState = products.isEmpty ? .unavailable : .loaded
    }

    func purchase(_ tier: SupportTier) async {
        guard purchasing == nil, let product = products[tier] else { return }
        purchasing = tier
        defer { purchasing = nil }
        do {
            if case .success(let result) = try await product.purchase() {
                await finish(result)
            }
        } catch {
            showError = true
        }
    }

    private func finish(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result,
              SupportTier.allCases.contains(where: { $0.productID == transaction.productID }) else { return }
        await transaction.finish()
        showThanks = true
    }
}
