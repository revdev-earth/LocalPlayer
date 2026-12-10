import SwiftUI
import UniformTypeIdentifiers

/// Simple settings: version, language, support, music folders, library counts and preferences.
struct SettingsView: View {
    @Environment(AppServices.self) private var services

    @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue
    @AppStorage("library.viewMode") private var viewModeRaw = LibraryViewMode.list.rawValue
    @AppStorage("library.sort") private var librarySortRaw = TrackSortOption.dateAdded.rawValue
    @AppStorage("sort.allSongs") private var songsSortRaw = TrackSortOption.alphabetical.rawValue

    @State private var usedBytes: Int64?
    @State private var counts = LibraryCounts()
    @State private var confirmClearHistory = false
    @State private var confirmRemoveImported = false
    @State private var linkedFolders: [LinkedFolderInfo] = []
    @State private var isPickingFolder = false
    @State private var folderToUnlink: LinkedFolderInfo?

    private let collectionSorts: [TrackSortOption] = [.dateAdded, .recentlyPlayed, .alphabetical]
    private let songSorts: [TrackSortOption] = TrackSortOption.allCases.filter { $0 != .manual }

    var body: some View {
        FormSheet(title: "Settings") {
            Form {
                Section {
                    LabeledContent("Version") { Text(verbatim: versionString) }
                }
                .cardRow()

                Section {
                    Picker("Language", selection: $languageRaw) {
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

                Section {
                    NavigationLink {
                        SupportView()
                    } label: {
                        Label("Support", systemImage: "heart")
                    }
                }
                .cardRow()

                Section {
                    NavigationLink {
                        EqualizerView()
                            .navigationTitle("Equalizer")
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label("Equalizer", systemImage: "slider.vertical.3")
                    }
                }
                .cardRow()

                Section {
                    ForEach(linkedFolders) { folder in
                        HStack {
                            Image(systemName: folder.isAvailable ? "folder.fill" : "exclamationmark.triangle")
                                .foregroundStyle(folder.isAvailable ? AppColors.accentLight : AppColors.textSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: folder.name)
                                if folder.isAvailable {
                                    Text("\(folder.trackCount) songs")
                                        .appFont(.secondary)
                                        .foregroundStyle(AppColors.textSecondary)
                                } else {
                                    Text("Not available")
                                        .appFont(.secondary)
                                        .foregroundStyle(AppColors.textSecondary)
                                }
                            }
                            Spacer()
                            Button(role: .destructive) { folderToUnlink = folder } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove")
                        }
                    }
                    Button { isPickingFolder = true } label: {
                        Label("Link music folder", systemImage: "folder.badge.plus")
                    }
                    if !linkedFolders.isEmpty {
                        Button { services.importer.syncLinkedFolders() } label: {
                            Label("Sync now", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                } header: {
                    Text("Music folders")
                } footer: {
                    Text("Songs are played from their folder without copying them, and new or removed files are picked up when you open the app.")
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
                    Button("Remove all imported songs", role: .destructive) {
                        confirmRemoveImported = true
                    }
                } footer: {
                    Text("Everything stays on this device. The app has no accounts, ads or tracking and works without internet.")
                }
                .cardRow()
            }
        }
        .task(id: services.revision.value) {
            linkedFolders = services.library.linkedFolders()
            counts = services.library.counts(playlists: services.playlists.count(), albums: services.albums.count())
            usedBytes = await StorageService.shared.measuredBytes()
        }
        .fileImporter(isPresented: $isPickingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { services.importer.startImport(urls: [url]) }
        }
        .alert("Stop linking this folder?", isPresented: Binding(get: { folderToUnlink != nil }, set: { if !$0 { folderToUnlink = nil } })) {
            Button("Remove", role: .destructive) {
                if let folder = folderToUnlink { services.library.removeLinkedFolder(id: folder.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its songs leave the library. The files in the folder are not touched.")
        }
        .alert("Clear listening history?", isPresented: $confirmClearHistory) {
            Button("Clear", role: .destructive) { services.history.clearHistory(); services.revision.bump() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Recently listened lists and play dates will be reset. Your songs are not affected.")
        }
        .alert("Remove all imported songs?", isPresented: $confirmRemoveImported) {
            Button("Remove", role: .destructive) { services.library.removeAllImported() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every song leaves the library, copied files are deleted and linked folders are forgotten. Playlists stay empty. Your original files are not touched.")
        }
    }

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
