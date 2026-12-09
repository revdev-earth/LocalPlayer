import SwiftUI

/// Simple settings: language, storage, library counts, display and sorting preferences, about.
struct SettingsView: View {
    @Environment(AppServices.self) private var services

    @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue
    @AppStorage("library.viewMode") private var viewModeRaw = LibraryViewMode.list.rawValue
    @AppStorage("library.sort") private var librarySortRaw = TrackSortOption.dateAdded.rawValue
    @AppStorage("sort.allSongs") private var songsSortRaw = TrackSortOption.alphabetical.rawValue

    @State private var usedBytes: Int64?
    @State private var counts = LibraryCounts()
    @State private var confirmClearHistory = false

    private let collectionSorts: [TrackSortOption] = [.dateAdded, .recentlyPlayed, .alphabetical]
    private let songSorts: [TrackSortOption] = TrackSortOption.allCases.filter { $0 != .manual }

    var body: some View {
        FormSheet(title: "Settings") {
            Form {
                Section("Language") {
                    Picker("App language", selection: $languageRaw) {
                        ForEach(AppLanguage.allCases) { language in
                            if let name = language.nativeName {
                                Text(verbatim: name).tag(language.rawValue)
                            } else {
                                Text("System default").tag(language.rawValue)
                            }
                        }
                    }
                }
                .cardRow()

                Section("Library") {
                    LabeledContent("Songs") { Text("\(counts.tracks)") }
                    LabeledContent("Playlists") { Text("\(counts.playlists)") }
                    LabeledContent("Custom albums") { Text("\(counts.albums)") }
                    LabeledContent("Storage used") {
                        if let usedBytes {
                            Text(verbatim: ByteFormatter.string(usedBytes))
                        } else {
                            ProgressView()
                        }
                    }
                }
                .cardRow()

                Section("Display and sorting") {
                    Picker("Library view", selection: $viewModeRaw) {
                        Text("List").tag(LibraryViewMode.list.rawValue)
                        Text("Grid").tag(LibraryViewMode.grid.rawValue)
                    }
                    Picker("Library order", selection: $librarySortRaw) {
                        ForEach(collectionSorts) { Text($0.title).tag($0.rawValue) }
                    }
                    Picker("Songs order", selection: $songsSortRaw) {
                        ForEach(songSorts) { Text($0.title).tag($0.rawValue) }
                    }
                }
                .cardRow()

                Section {
                    Button("Clear listening history", role: .destructive) {
                        confirmClearHistory = true
                    }
                } footer: {
                    Text("Everything stays on this device. The app has no accounts, ads or tracking and works without internet.")
                }
                .cardRow()

                Section("About") {
                    LabeledContent("Version") { Text(verbatim: versionString) }
                }
                .cardRow()
            }
        }
        .task(id: services.revision.value) {
            counts = services.library.counts(playlists: services.playlists.count(), albums: services.albums.count())
            usedBytes = await StorageService.shared.measuredBytes()
        }
        .alert("Clear listening history?", isPresented: $confirmClearHistory) {
            Button("Clear", role: .destructive) { services.history.clearHistory(); services.revision.bump() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Recently listened lists and play dates will be reset. Your songs are not affected.")
        }
    }

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
