import SwiftUI

/// Chooses the virtual folder for a playlist, album or another folder.
struct MoveToFolderSheet: View {
    enum Target {
        case item(type: FolderItemType, id: UUID)
        case folder(id: UUID)
    }

    let target: Target

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    private struct Row: Identifiable {
        let folder: Folder
        let depth: Int
        var id: UUID { folder.id }
    }

    @State private var rows: [Row] = []
    @State private var currentFolderID: UUID?

    var body: some View {
        FormSheet(title: "Move to folder") {
            List {
                destinationRow(title: L10n.string("Library (no folder)"), icon: "books.vertical", depth: 0, folderID: nil)
                ForEach(rows) { row in
                    destinationRow(title: row.folder.name, icon: "folder", depth: row.depth, folderID: row.folder.id)
                }
            }
            .listStyle(.plain)
        }
        .onAppear(perform: load)
    }

    private func destinationRow(title: String, icon: String, depth: Int, folderID: UUID?) -> some View {
        Button {
            move(to: folderID)
        } label: {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: icon)
                    .foregroundStyle(AppColors.accentLight)
                    .frame(width: 28)
                Text(verbatim: title)
                    .appFont(.itemTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Spacer()
                if currentFolderID == folderID {
                    Image(systemName: "checkmark").foregroundStyle(AppColors.accent)
                }
            }
            .padding(.leading, CGFloat(depth) * 20)
            .frame(minHeight: AppSize.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardRow()
    }

    private func load() {
        var excluded = Set<UUID>()
        switch target {
        case .item(_, let id):
            currentFolderID = services.folders.folderID(containing: id)
        case .folder(let id):
            currentFolderID = services.folders.folder(id: id)?.parentFolderID
            if let folder = services.folders.folder(id: id) {
                // A folder cannot be moved into itself or into its own sub-folders.
                let valid = Set(services.folders.validDestinations(for: folder).map(\.id))
                excluded = Set(services.folders.all().map(\.id)).subtracting(valid)
            }
        }
        rows = flatten(parentID: nil, depth: 0, excluded: excluded)
    }

    private func flatten(parentID: UUID?, depth: Int, excluded: Set<UUID>) -> [Row] {
        services.folders.children(of: parentID)
            .filter { !excluded.contains($0.id) }
            .flatMap { folder in
                [Row(folder: folder, depth: depth)] + flatten(parentID: folder.id, depth: depth + 1, excluded: excluded)
            }
    }

    private func move(to folderID: UUID?) {
        switch target {
        case .item(let type, let id):
            services.folders.moveItem(type: type, itemID: id, toFolder: folderID)
        case .folder(let id):
            if let folder = services.folders.folder(id: id) {
                services.folders.move(folder, toParent: folderID)
            }
        }
        dismiss()
    }
}
