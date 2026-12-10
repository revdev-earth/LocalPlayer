import Foundation
import UniformTypeIdentifiers

nonisolated enum AudioFileSupport {
    /// Formats accepted by the first version. ALAC lives inside `.m4a`.
    static let supportedExtensions: Set<String> = ["mp3", "aac", "m4a", "wav", "flac", "aiff", "aif", "aifc"]

    /// Audio formats we recognize but cannot play; reported as incompatible when found in a folder.
    static let knownUnsupportedExtensions: Set<String> = ["ogg", "oga", "opus", "wma", "ape", "wv", "mka", "dsf", "dff", "mid", "midi", "amr"]

    static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    /// Content types offered by the system file picker for song selection.
    static var pickerContentTypes: [UTType] {
        var types: [UTType] = [.audio, .mp3, .wav, .aiff, .mpeg4Audio]
        if let flac = UTType(filenameExtension: "flac") { types.append(flac) }
        return types
    }
}
