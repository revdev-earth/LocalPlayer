import SwiftUI

/// Combines several tags to find songs that have all of them, or any of them.
struct TagFilterView: View {
    @Environment(AppServices.self) private var services

    @State private var tags: [Tag] = []
    @State private var selected = Set<UUID>()
    @State private var matchAll = true
    @State private var results: [Track] = []

    var body: some View {
        List {
            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: AppSpacing.small)],
                          alignment: .leading, spacing: AppSpacing.small) {
                    ForEach(tags, id: \.id) { tag in
                        Button {
                            if selected.contains(tag.id) { selected.remove(tag.id) } else { selected.insert(tag.id) }
                        } label: {
                            TagChip(name: tag.name, colorHex: tag.color, isSelected: selected.contains(tag.id))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, AppSpacing.small)

                Picker("Match", selection: $matchAll) {
                    Text("All selected tags").tag(true)
                    Text("Any selected tag").tag(false)
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if selected.isEmpty {
                EmptyStateView(systemImage: "tag", title: "Pick one or more tags")
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                Section {
                    ForEach(results, id: \.id) { track in
                        TrackListRow(track: track, onPlay: {
                            services.player.play(
                                track: track, in: results,
                                source: PlaybackSource(name: L10n.string("Tag filter"), collectionID: nil)
                            )
                        })
                        .listRowInsets(EdgeInsets(top: 0, leading: AppSpacing.margin, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    Text("\(results.count) songs")
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .navigationTitle("Combine tags")
        .navigationBarTitleDisplayMode(.inline)
        .appScreenBackground()
        .task(id: services.revision.value) { tags = services.tags.all(); refresh() }
        .onChange(of: selected) { _, _ in refresh() }
        .onChange(of: matchAll) { _, _ in refresh() }
    }

    private func refresh() {
        selected = selected.intersection(Set(tags.map(\.id)))
        results = TrackSorter.sort(services.tags.tracks(withTagIDs: selected, matchAll: matchAll), by: .alphabetical)
    }
}
