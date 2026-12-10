import SwiftUI
import UIKit
import ImageIO

/// In-memory cache of downsampled thumbnails. Full-resolution images are never loaded into lists.
final class ImageCacheService {
    static let shared = ImageCacheService()

    private let cache = NSCache<NSString, UIImage>()
    private var colorCache: [String: Color] = [:]

    private static let buckets = [96, 192, 384, 768, 1400]

    init() {
        cache.countLimit = 500
        cache.totalCostLimit = 80 * 1024 * 1024
    }

    /// Rounds a pixel size up to a shared bucket so different sizes reuse the same thumbnail.
    static func bucket(for pixels: Int) -> Int {
        buckets.first { pixels <= $0 } ?? buckets[buckets.count - 1]
    }

    private func key(_ path: String, _ bucket: Int) -> NSString { "\(path)#\(bucket)" as NSString }

    func cachedImage(relativePath: String, maxPixel: Int) -> UIImage? {
        cache.object(forKey: key(relativePath, Self.bucket(for: maxPixel)))
    }

    func image(relativePath: String, maxPixel: Int) async -> UIImage? {
        let bucket = Self.bucket(for: maxPixel)
        let cacheKey = key(relativePath, bucket)
        if let hit = cache.object(forKey: cacheKey) { return hit }
        let url = StorageService.shared.url(forRelativePath: relativePath)
        guard let image = await Self.downsample(url: url, maxPixel: bucket) else { return nil }
        cache.setObject(image, forKey: cacheKey, cost: bucket * bucket * 4)
        return image
    }

    /// Full-quality image for Now Playing / lock screen.
    func nowPlayingImage(relativePath: String) async -> UIImage? {
        await image(relativePath: relativePath, maxPixel: 768)
    }

    func invalidate(relativePath: String?) {
        guard let relativePath else { return }
        for bucket in Self.buckets { cache.removeObject(forKey: key(relativePath, bucket)) }
        colorCache[relativePath] = nil
    }

    /// Average color of a cover, used for the subtle gradients behind collections and the player.
    func averageColor(relativePath: String) async -> Color? {
        if let cached = colorCache[relativePath] { return cached }
        let url = StorageService.shared.url(forRelativePath: relativePath)
        guard let rgb = await Self.averageRGB(url: url) else { return nil }
        let color = Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
        colorCache[relativePath] = color
        return color
    }

    struct RGB: Sendable {
        var r: Double
        var g: Double
        var b: Double
    }

    @concurrent nonisolated static func downsample(url: URL, maxPixel: Int) async -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    @concurrent nonisolated static func averageRGB(url: URL) async -> RGB? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 16
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drew = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drew else { return nil }
        var r = 0.0, g = 0.0, b = 0.0
        let count = Double(width * height)
        for index in stride(from: 0, to: pixels.count, by: 4) {
            r += Double(pixels[index])
            g += Double(pixels[index + 1])
            b += Double(pixels[index + 2])
        }
        return RGB(r: r / count / 255, g: g / count / 255, b: b / count / 255)
    }
}
