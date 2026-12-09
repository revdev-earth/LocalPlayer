import SwiftUI

/// Text styles from the design spec. Sizes scale with Dynamic Type.
enum AppTextStyle {
    case screenTitle
    case collectionTitle
    case sectionTitle
    case trackTitle
    case itemTitle
    case secondary
    case filter
    case miniPlayer
    case tabLabel
    case time
    case body

    var size: CGFloat {
        switch self {
        case .screenTitle: 24
        case .collectionTitle: 24
        case .sectionTitle: 19
        case .trackTitle: 16
        case .itemTitle: 15
        case .secondary: 13
        case .filter: 13
        case .miniPlayer: 14
        case .tabLabel: 10
        case .time: 12
        case .body: 15
        }
    }

    var weight: Font.Weight {
        switch self {
        case .screenTitle, .collectionTitle, .sectionTitle: .bold
        case .trackTitle, .itemTitle, .filter, .miniPlayer: .medium
        case .tabLabel: .medium
        case .secondary, .time, .body: .regular
        }
    }

    /// Text style the size scales relative to.
    var relativeTo: Font.TextStyle {
        switch self {
        case .screenTitle, .collectionTitle: .title2
        case .sectionTitle: .title3
        case .trackTitle, .itemTitle, .miniPlayer, .body: .body
        case .secondary, .filter: .footnote
        case .tabLabel, .time: .caption2
        }
    }
}

private struct AppFontModifier: ViewModifier {
    let style: AppTextStyle
    let weight: Font.Weight?
    @ScaledMetric private var size: CGFloat

    init(style: AppTextStyle, weight: Font.Weight?) {
        self.style = style
        self.weight = weight
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight ?? style.weight))
    }
}

extension View {
    /// Applies an app text style (SF Pro, scales with Dynamic Type).
    func appFont(_ style: AppTextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(AppFontModifier(style: style, weight: weight))
    }
}
