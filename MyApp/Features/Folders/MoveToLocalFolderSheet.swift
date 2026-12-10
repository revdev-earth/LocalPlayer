import SwiftUI

/// Moves the real file of a linked song to another folder of its linked folder, creating folders on the way.
struct MoveToLocalFolderSheet: View {
    let trackID: UUID

    @Environment(AppServices.self) private var services

    var body: some View {
        FormSheet(title: "Move to another folder") {
            if let track = services.tracks.track(id: trackID), track.isLinked {
                LocalFolderPicker(track: track, directory: "")
            } else {
                EmptyStateView(systemImage: "folder", title: "This song is not in a linked folder")
            }
        }
    }
}

/// One level of the folder picker. Tapping a folder goes inside it; "Move here" moves the song to this level.
private struct LocalFolderPicker: View {
    let track: Track
    /// Folder shown, relative to the linked folder ("" is its root).
    let directory: String

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    @State private var children: [String] = []
    @State private var isNaming = false
    @State private var newName = ""

    private var linkedID: UUID? { track.linkedFolderID }
    private var rootName: String { track.sourceFolder.split(separator: "/").first.map(String.init) ?? "" }
    private var title: String { directory.isEmpty ? rootName : (directory.split(separator: "/").last.map(String.init) ?? directory) }

    /// Folder the song lives in now, relative to the linked folder.
    private var currentDirectory: String {
        track.relativeFilePath.split(separator: "/").dropLast().joined(separator: "/")
    }

    var body: some View {
        List {
            Section {
                Button { newName = ""; isNaming = true } label: {
                    Label("Create folder here", systemImage: "folder.badge.plus")
                        .frame(minHeight: AppSize.minTouch, alignment: .leading)
                }
                .cardRow()
            }
            Section {
                ForEach(children, id: \.self) { name in
                    NavigationLink {
                        LocalFolderPicker(track: track, directory: join(name))
                    } label: {
                        Label(name, systemImage: "folder.fill")
                            .frame(minHeight: AppSize.minTouch, alignment: .leading)
                    }
                    .cardRow()
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button(action: moveHere) {
                Text(directory == currentDirectory ? "The song is already here" : "Move here")
                    .appFont(.itemTitle, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: AppSize.minTouch)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppColors.accent)
            .disabled(directory == currentDirectory)
            .padding(.horizontal, AppSpacing.margin)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.backgroundSecondary)
        }
        .alert("New folder", isPresented: $isNaming) {
            TextField("Folder name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Create", action: createFolder)
        }
        .onAppear(perform: load)
    }

    private func join(_ name: String) -> String { directory.isEmpty ? name : "\(directory)/\(name)" }

    private func load() {
        guard let linkedID else { return }
        children = services.library.localDirectories(inLinkedFolder: linkedID, under: directory)
    }

    private func createFolder() {
        guard let linkedID else { return }
        if services.library.createLocalDirectory(named: newName, under: directory, inLinkedFolder: linkedID) {
            load()
        } else {
            ui.showToast(L10n.string("Could not create the folder"))
        }
    }

    private func moveHere() {
        if services.library.moveLinkedTrack(track, toDirectory: directory) {
            ui.sheet = nil
            ui.showToast(L10n.format("Moved to %@", title))
        } else {
            ui.showToast(L10n.string("Could not move the song"))
        }
    }
}
