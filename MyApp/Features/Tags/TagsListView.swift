import SwiftUI

/// All personal tags with their song counts.
struct TagsListView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var tags: [Tag] = []
    @State private var counts: [UUID: Int] = [:]

    var body: some View {
        List {
            if tags.isEmpty {
                EmptyStateView(
                    systemImage: "tag", title: "No tags yet",
                    message: "Tags classify your songs independently from their genre.",
                    actionTitle: "Create tag", action: { ui.present(.newTag) }
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            ForEach(tags, id: \.id) { tag in
                NavRow(route: .tag(tag.id)) {
                    HStack {
                        TagChip(name: tag.name, colorHex: tag.color)
                        Spacer()
                        Text("\(counts[tag.id] ?? 0) songs")
                            .appFont(.secondary)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                    .frame(minHeight: AppSize.minTouch)
                }
                .contextMenu { TagMenuItems(tag: tag) }
                .listRowInsets(EdgeInsets(top: 2, leading: AppSpacing.margin, bottom: 2, trailing: AppSpacing.margin))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .navigationTitle("Tags")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink(value: Route.tagFilter) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                }
                .accessibilityLabel("Combine tag filters")
                Button { ui.present(.newTag) } label: {
                    Image(systemName: "plus")
                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                }
                .accessibilityLabel("Create tag")
            }
        }
        .appScreenBackground()
        .task(id: services.revision.value) {
            tags = services.tags.all()
            counts = services.tags.trackCounts()
        }
    }
}
