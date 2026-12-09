import UIKit
import ImageIO

/// Stores custom images locally and resolves which cover represents an item.
final class ArtworkService {
    private let storage: StorageService
    private let imageCache: ImageCacheService

    init(storage: StorageService = .shared, imageCache: ImageCacheService = .shared) {
        self.storage = storage
        self.imageCache = imageCache
    }

    /// Saves a custom image (already cropped, if needed) and returns its relative path.
    func saveCustomImage(_ image: UIImage) async -> String? {
        guard let data = image.jpegData(compressionQuality: 0.88) else { return nil }
        return await saveCustomImage(data: data)
    }

    /// Decodes arbitrary image data, limits its size and stores it as JPEG.
    func saveCustomImage(data: Data) async -> String? {
        guard let jpeg = await Self.normalizedJPEG(from: data, maxPixel: 1200) else { return nil }
        let path = "\(StorageService.customArtworkFolder)/\(UUID().uuidString).jpg"
        do {
            try storage.write(jpeg, toRelativePath: path)
            return path
        } catch {
            return nil
        }
    }

    /// Deletes a stored image and forgets its cached thumbnails.
    func delete(path: String?) {
        guard let path, !path.isEmpty else { return }
        storage.deleteFile(relativePath: path)
        imageCache.invalidate(relativePath: path)
    }

    @concurrent nonisolated static func normalizedJPEG(from data: Data, maxPixel: Int) async -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.88)
    }
}

/// Builds `ArtworkSource` values following the priority:
/// custom image, original cover, automatic collage, default.
enum ArtworkResolver {
    /// For playlists and custom albums: a custom image or a collage of up to four different covers.
    static func collection(customPath: String?, tracks: [Track]) -> ArtworkSource {
        ArtworkSource(
            customPath: customPath,
            originalPath: nil,
            collagePaths: tracks.compactMap { $0.customArtworkPath ?? $0.originalArtworkPath }
        )
    }

    /// For original albums and artists: first available cover, no collage.
    static func firstCover(of tracks: [Track]) -> ArtworkSource {
        let path = tracks.lazy.compactMap { $0.customArtworkPath ?? $0.originalArtworkPath }.first
        return ArtworkSource(customPath: nil, originalPath: path)
    }

    /// Collage for items such as artists or genres.
    static func collage(of tracks: [Track]) -> ArtworkSource {
        ArtworkSource(collagePaths: tracks.compactMap { $0.customArtworkPath ?? $0.originalArtworkPath })
    }
}
