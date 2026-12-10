import SwiftUI

/// A linked ("local") folder: its sub-folders as they exist on disk, plus the songs directly inside it.
struct LocalFolderView: View {
    let path: String

    @Environment(AppServices.self) private var services

    @State private var children: [SourceFolderSummary] = []
    @State private var directCount = 0
    @State private var isLoaded = false

    private var title: String { path.split(separator: "/").last.map(String.init) ?? path }

    var body: some View {
        List {
            if isLoaded && children.isEmpty && directCount == 0 {
                EmptyStateView(
                    systemImage: "folder", title: "No songs found here yet",
                    message: "Songs appear when the folder has supported audio files. Pull the folder in again with “Sync now” in Settings.",
                    actionTitle: "Sync now", action: { services.importer.syncLinkedFolders() }
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            ForEach(children) { child in
                NavRow(route: .localFolder(child.path)) {
                    FolderRow(title: child.name, subtitle: Text("\(child.trackCount) songs")) { EmptyView() }
                }
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            if directCount > 0 {
                NavRow(route: .sourceFolder(path)) {
                    CollectionRow(title: L10n.string("Songs in this folder"), subtitle: Text("\(directCount) songs"),
                                  artwork: .empty, symbol: "music.note")
                }
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .appScreenBackground()
        .task(id: services.revision.value) {
            children = services.library.localChildren(of: path)
            directCount = services.library.tracks(inSourceFolder: path).count
            isLoaded = true
        }
    }

    private var rowInsets: EdgeInsets {
        EdgeInsets(top: 4, leading: AppSpacing.margin, bottom: 4, trailing: AppSpacing.margin)
    }
}
