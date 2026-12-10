import Foundation

nonisolated extension String {
    /// Artist name for display; empty tags show a localized placeholder.
    var artistDisplay: String {
        isEmpty ? L10n.string("Unknown Artist") : self
    }

    /// Album name for display; empty tags show a localized placeholder.
    var albumDisplay: String {
        isEmpty ? L10n.string("Unknown Album") : self
    }

    var genreDisplay: String {
        isEmpty ? L10n.string("Unknown Genre") : self
    }
}

nonisolated enum DurationFormatter {
    /// `3:07` or `1:02:45`.
    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Total duration such as "1 hr 12 min" in the current language.
    static func total(_ seconds: Double) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute, .second]
        formatter.calendar = {
            var calendar = Calendar.current
            calendar.locale = AppLanguage.current.locale
            return calendar
        }()
        return formatter.string(from: max(seconds, 0)) ?? ""
    }
}

nonisolated enum ByteFormatter {
    static func string(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
