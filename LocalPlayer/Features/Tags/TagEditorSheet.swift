import SwiftUI

/// Create a tag, or rename / recolor an existing one.
struct TagEditorSheet: View {
    enum Mode {
        case create
        case edit(id: UUID)
    }

    let mode: Mode

    @Environment(AppServices.self) private var services
    @State private var name = ""
    @State private var color = AppColors.tagPalette[0]
    @State private var didLoad = false
    @FocusState private var focused: Bool

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    var body: some View {
        FormSheet(
            title: isEditing ? "Edit tag" : "New tag",
            confirmTitle: isEditing ? "Save" : "Create",
            canConfirm: !name.trimmingCharacters(in: .whitespaces).isEmpty,
            onConfirm: save
        ) {
            Form {
                Section {
                    TextField("Tag name", text: $name)
                        .focused($focused)
                    ColorPaletteRow(selection: $color)
                } footer: {
                    HStack {
                        TagChip(name: name.isEmpty ? L10n.string("Preview") : name, colorHex: color)
                    }
                    .padding(.top, AppSpacing.small)
                }
                .cardRow()
            }
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            if case .edit(let id) = mode, let tag = services.tags.tag(id: id) {
                name = tag.name
                color = tag.color
            }
            focused = !isEditing
        }
    }

    private func save() {
        switch mode {
        case .create:
            services.tags.create(name: name, color: color)
        case .edit(let id):
            if let tag = services.tags.tag(id: id) {
                services.tags.rename(tag, to: name)
                services.tags.setColor(tag, to: color)
            }
        }
    }
}
