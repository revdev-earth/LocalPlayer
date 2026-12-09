import SwiftUI

/// Assigns tags to one or several songs. With several songs a tag can be on all, some or none of them.
struct EditTagsSheet: View {
    let trackIDs: [UUID]

    @Environment(AppServices.self) private var services

    private enum TagState {
        case off, partial, on
    }

    @State private var tags: [Tag] = []
    @State private var states: [UUID: TagState] = [:]
    @State private var originalStates: [UUID: TagState] = [:]
    @State private var newName = ""
    @State private var newColor = AppColors.tagPalette[0]

    var body: some View {
        FormSheet(title: "Edit tags", onConfirm: save) {
            List {
                Section {
                    ForEach(tags, id: \.id) { tag in
                        Button {
                            toggle(tag)
                        } label: {
                            HStack(spacing: AppSpacing.medium) {
                                Circle().fill(AppColors.tag(tag.color)).frame(width: 12, height: 12)
                                Text(verbatim: tag.name)
                                    .foregroundStyle(AppColors.textPrimary)
                                Spacer()
                                Image(systemName: icon(for: states[tag.id] ?? .off))
                                    .foregroundStyle((states[tag.id] ?? .off) == .off ? AppColors.textTertiary : AppColors.accent)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    if tags.isEmpty { Text("No tags yet. Create your first one below.") }
                }
                .cardRow()

                Section("New tag") {
                    TextField("Tag name", text: $newName)
                    ColorPaletteRow(selection: $newColor)
                    Button("Create and assign") { createTag() }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .cardRow()
            }
        }
        .onAppear(perform: load)
    }

    private func icon(for state: TagState) -> String {
        switch state {
        case .off: "circle"
        case .partial: "minus.circle.fill"
        case .on: "checkmark.circle.fill"
        }
    }

    private func toggle(_ tag: Tag) {
        states[tag.id] = (states[tag.id] ?? .off) == .on ? TagState.off : .on
    }

    private func load() {
        tags = services.tags.all()
        var result: [UUID: TagState] = [:]
        let perTrack = trackIDs.map { services.tags.tagIDs(for: $0) }
        for tag in tags {
            let count = perTrack.filter { $0.contains(tag.id) }.count
            result[tag.id] = count == 0 ? .off : (count == trackIDs.count ? .on : .partial)
        }
        states = result
        originalStates = result
    }

    private func createTag() {
        guard let tag = services.tags.create(name: newName, color: newColor) else { return }
        newName = ""
        tags = services.tags.all()
        if originalStates[tag.id] == nil { originalStates[tag.id] = TagState.off }
        states[tag.id] = .on
    }

    private func save() {
        var toAdd = Set<UUID>()
        var toRemove = Set<UUID>()
        for tag in tags {
            let new = states[tag.id] ?? .off
            let old = originalStates[tag.id] ?? .off
            guard new != old else { continue }
            if new == .on { toAdd.insert(tag.id) }
            if new == .off { toRemove.insert(tag.id) }
        }
        if !toAdd.isEmpty { services.tags.assign(tagIDs: toAdd, to: trackIDs) }
        if !toRemove.isEmpty { services.tags.remove(tagIDs: toRemove, from: trackIDs) }
    }
}

/// Row of color swatches for tags.
struct ColorPaletteRow: View {
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.medium) {
                ForEach(AppColors.tagPalette, id: \.self) { hex in
                    Button {
                        selection = hex
                    } label: {
                        Circle()
                            .fill(AppColors.tag(hex))
                            .frame(width: 28, height: 28)
                            .overlay {
                                if selection == hex {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: hex))
                }
            }
        }
    }
}
