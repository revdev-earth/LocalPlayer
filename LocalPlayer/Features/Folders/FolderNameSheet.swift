import SwiftUI

/// Create or rename a virtual folder.
struct FolderNameSheet: View {
    enum Mode {
        case create(parentID: UUID?)
        case rename(id: UUID)
    }

    let mode: Mode

    @Environment(AppServices.self) private var services
    @State private var name = ""
    @State private var didLoad = false
    @FocusState private var focused: Bool

    private var isRename: Bool {
        if case .rename = mode { return true }
        return false
    }

    var body: some View {
        FormSheet(
            title: isRename ? "Rename folder" : "New folder",
            confirmTitle: isRename ? "Save" : "Create",
            canConfirm: !name.trimmingCharacters(in: .whitespaces).isEmpty,
            onConfirm: save
        ) {
            Form {
                Section {
                    TextField("Folder name", text: $name)
                        .focused($focused)
                }
                .cardRow()
            }
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            if case .rename(let id) = mode, let folder = services.folders.folder(id: id) {
                name = folder.name
            }
            focused = true
        }
    }

    private func save() {
        switch mode {
        case .create(let parentID):
            services.folders.create(name: name, parentID: parentID)
        case .rename(let id):
            if let folder = services.folders.folder(id: id) { services.folders.rename(folder, to: name) }
        }
    }
}
