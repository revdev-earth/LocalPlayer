import SwiftUI

/// Square cover. Applies the image priority from `ArtworkSource`
/// (custom, original, collage of up to four covers, placeholder) using cached thumbnails.
struct ArtworkView: View {
    let source: ArtworkSource
    var size: CGFloat?
    var cornerRadius: CGFloat = AppSize.cardRadius
    var symbol: String = "music.note"

    @State private var images: [String: UIImage]

    init(
        source: ArtworkSource,
        size: CGFloat? = nil,
        cornerRadius: CGFloat = AppSize.cardRadius,
        symbol: String = "music.note"
    ) {
        self.source = source
        self.size = size
        self.cornerRadius = cornerRadius
        self.symbol = symbol

        // Seed from the cache so scrolling back never flashes a placeholder.
        let paths = source.resolvedPaths
        var initial: [String: UIImage] = [:]
        let pixels = Self.pixels(size: size, count: paths.count)
        for path in paths {
            if let hit = ImageCacheService.shared.cachedImage(relativePath: path, maxPixel: pixels) {
                initial[path] = hit
            }
        }
        _images = State(initialValue: initial)
    }

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { content }
            .background(AppColors.card)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .frame(width: size, height: size)
            .task(id: source) { await load() }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        let paths = source.resolvedPaths
        if paths.isEmpty {
            Image(systemName: symbol)
                .font(.system(size: (size ?? 80) * 0.4))
                .foregroundStyle(AppColors.textTertiary)
        } else if paths.count == 1 {
            cell(paths[0])
        } else {
            VStack(spacing: 1) {
                HStack(spacing: 1) { cell(paths[safe: 0]); cell(paths[safe: 1]) }
                HStack(spacing: 1) { cell(paths[safe: 2]); cell(paths[safe: 3]) }
            }
        }
    }

    private func cell(_ path: String?) -> some View {
        Color.clear.overlay {
            if let path, let image = images[path] {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                AppColors.elevated
            }
        }
        .clipped()
    }

    private static func pixels(size: CGFloat?, count: Int) -> Int {
        let points = (size ?? 400) / (count > 1 ? 2 : 1)
        return Int(points * 3)
    }

    private func load() async {
        let paths = source.resolvedPaths
        let pixels = Self.pixels(size: size, count: paths.count)
        for path in paths where images[path] == nil {
            if let image = await ImageCacheService.shared.image(relativePath: path, maxPixel: pixels) {
                images[path] = image
            }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
