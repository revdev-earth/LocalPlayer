import SwiftUI

/// Tip levels, cheapest first. Prices follow the Fibonacci sequence (3, 5, 8… 55)
/// and are set in App Store Connect; the app always shows the store's localized price.
enum SupportTier: String, CaseIterable, Identifiable {
    case coffee
    case cake
    case cinema
    case popcorn
    case dinner
    case concert
    case getaway

    var id: String { rawValue }
    var productID: String { "com.rev.localplayer.tip.\(rawValue)" }

    var title: LocalizedStringKey {
        switch self {
        case .coffee: "A coffee"
        case .cake: "Coffee and cake"
        case .cinema: "A cinema ticket"
        case .popcorn: "Cinema with popcorn"
        case .dinner: "A nice dinner"
        case .concert: "A concert night"
        case .getaway: "A weekend getaway"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .coffee: "A small gesture that goes a long way"
        case .cake: "For a long evening of fixing bugs"
        case .cinema: "One film's worth, for an app you keep"
        case .popcorn: "The full experience"
        case .dinner: "Fuel for the next big feature"
        case .concert: "From one music lover to another"
        case .getaway: "Gloriously over the top"
        }
    }

    var systemImage: String {
        switch self {
        case .coffee: "cup.and.saucer.fill"
        case .cake: "birthday.cake.fill"
        case .cinema: "ticket.fill"
        case .popcorn: "popcorn.fill"
        case .dinner: "fork.knife"
        case .concert: "music.mic"
        case .getaway: "airplane"
        }
    }

    /// The developer's suggestion, not a popularity claim.
    var isSuggested: Bool { self == .cinema }
}
