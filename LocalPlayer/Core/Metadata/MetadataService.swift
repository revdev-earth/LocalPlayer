import AVFoundation
import AudioToolbox
import CoreMedia
import ImageIO

nonisolated struct ExtractedMetadata: Sendable {
    var title: String?
    var artist: String?
    var albumArtist: String?
    var album: String?
    var genre: String?
    var year: Int?
    var trackNumber: Int?
    var discNumber: Int?
    var duration: Double
    var sampleRate: Double?
    var bitrate: Double?
    /// Codec name derived from the stream (e.g. ALAC inside an .m4a container).
    var codec: String?
    var artworkData: Data?
}

nonisolated enum MetadataError: Error {
    case notPlayable
    case noAudioTrack
    case invalidDuration
}

/// Reads tags and stream info with `AVURLAsset`. Runs off the main actor.
nonisolated enum MetadataService {
    /// Validates the file with the audio engine and extracts everything available.
    /// Throws when the file cannot be played.
    @concurrent static func extract(from url: URL) async throws -> ExtractedMetadata {
        let asset = AVURLAsset(url: url)
        guard try await asset.load(.isPlayable) else { throw MetadataError.notPlayable }
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard let audio = audioTracks.first else { throw MetadataError.noAudioTrack }
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw MetadataError.invalidDuration }

        var sampleRate: Double?
        var codec: String?
        if let formats = try? await audio.load(.formatDescriptions),
           let description = formats.first,
           let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee {
            sampleRate = asbd.mSampleRate > 0 ? asbd.mSampleRate : nil
            codec = codecName(for: asbd.mFormatID)
        }
        let dataRate = try? await audio.load(.estimatedDataRate)
        let bitrate = (dataRate ?? 0) > 0 ? dataRate : nil

        let full = (try? await asset.load(.metadata)) ?? []
        let common = (try? await asset.load(.commonMetadata)) ?? []
        let items = full + common

        var result = ExtractedMetadata(duration: duration, sampleRate: sampleRate, bitrate: bitrate.map(Double.init), codec: codec)
        result.title = await firstString(items, [.commonIdentifierTitle, .id3MetadataTitleDescription, .iTunesMetadataSongName])
        result.artist = await firstString(items, [.commonIdentifierArtist, .id3MetadataLeadPerformer, .iTunesMetadataArtist])
        result.albumArtist = await firstString(items, [.iTunesMetadataAlbumArtist, .id3MetadataBand])
        result.album = await firstString(items, [.commonIdentifierAlbumName, .id3MetadataAlbumTitle, .iTunesMetadataAlbum])
        result.genre = await firstString(items, [.quickTimeMetadataGenre, .iTunesMetadataUserGenre, .id3MetadataContentType])
        result.year = await firstYear(items)
        result.trackNumber = await firstInt(items, [.id3MetadataTrackNumber, .iTunesMetadataTrackNumber])
        result.discNumber = await firstInt(items, [.id3MetadataPartOfASet, .iTunesMetadataDiscNumber])
        result.artworkData = await firstArtwork(items)
        return result
    }

    // MARK: - Helpers

    private static func codecName(for formatID: AudioFormatID) -> String? {
        switch formatID {
        case kAudioFormatMPEGLayer3: "MP3"
        case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2, kAudioFormatMPEG4AAC_LD: "AAC"
        case kAudioFormatAppleLossless: "ALAC"
        case kAudioFormatFLAC: "FLAC"
        default: nil
        }
    }

    private static func firstString(_ items: [AVMetadataItem], _ identifiers: [AVMetadataIdentifier]) async -> String? {
        for identifier in identifiers {
            for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                if let value = try? await item.load(.stringValue) {
                    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return trimmed }
                }
            }
        }
        return nil
    }

    /// Reads track/disc numbers from strings like "3/12", numbers, or raw iTunes data.
    private static func firstInt(_ items: [AVMetadataItem], _ identifiers: [AVMetadataIdentifier]) async -> Int? {
        for identifier in identifiers {
            for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                if let string = try? await item.load(.stringValue), let value = leadingInt(string) {
                    return value
                }
                if let number = try? await item.load(.numberValue) {
                    return number.intValue
                }
                // iTunes `trkn`/`disk` atoms: 2 bytes padding, 2 bytes index, 2 bytes total.
                if let data = try? await item.load(.dataValue), data.count >= 4 {
                    let value = Int(data[data.startIndex + 2]) << 8 | Int(data[data.startIndex + 3])
                    if value > 0 { return value }
                }
            }
        }
        return nil
    }

    private static func firstYear(_ items: [AVMetadataItem]) async -> Int? {
        let identifiers: [AVMetadataIdentifier] = [
            .id3MetadataYear, .id3MetadataRecordingTime, .iTunesMetadataReleaseDate,
            .commonIdentifierCreationDate, .quickTimeMetadataCreationDate
        ]
        for identifier in identifiers {
            for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                if let string = try? await item.load(.stringValue),
                   let year = Int(string.prefix(4)), (1000...3000).contains(year) {
                    return year
                }
            }
        }
        return nil
    }

    private static func firstArtwork(_ items: [AVMetadataItem]) async -> Data? {
        let identifiers: [AVMetadataIdentifier] = [.commonIdentifierArtwork, .id3MetadataAttachedPicture, .iTunesMetadataCoverArt]
        for identifier in identifiers {
            for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                if let data = try? await item.load(.dataValue), isValidImage(data) {
                    return data
                }
            }
        }
        return nil
    }

    private static func leadingInt(_ string: String) -> Int? {
        let digits = string.prefix { $0.isNumber }
        return Int(digits)
    }

    private static func isValidImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetCount(source) > 0
    }
}
