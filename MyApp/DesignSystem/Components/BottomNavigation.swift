import SwiftUI

enum AppTab: Hashable {
    case home
    case search
    case library
}

/// Compact bottom bar with four entries. "Create" opens a sheet instead of switching tabs.
struct BottomNavigation: View {
    @Binding var selection: AppTab
    let onCreate: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item(.home, title: "Home", icon: "house", selectedIcon: "house.fill")
            item(.search, title: "Search", icon: "magnifyingglass", selectedIcon: "magnifyingglass")
            item(.library, title: "Library", icon: "books.vertical", selectedIcon: "books.vertical.fill")
            createItem
        }
        .frame(height: AppSize.bottomBarHeight)
        .background(AppColors.background.opacity(0.97).ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            AppColors.separator.frame(height: 0.5)
        }
    }

    private func item(_ tab: AppTab, title: LocalizedStringKey, icon: String, selectedIcon: String) -> some View {
        let isSelected = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? selectedIcon : icon)
                    .font(.system(size: AppSize.icon, weight: isSelected ? .semibold : .regular))
                Text(title)
                    .appFont(.tabLabel)
            }
            .foregroundStyle(isSelected ? AppColors.accent : AppColors.textSecondary)
            .frame(maxWidth: .infinity, minHeight: AppSize.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var createItem: some View {
        Button(action: onCreate) {
            VStack(spacing: 3) {
                Image(systemName: "plus.circle")
                    .font(.system(size: AppSize.icon))
                Text("Create")
                    .appFont(.tabLabel)
            }
            .foregroundStyle(AppColors.textSecondary)
            .frame(maxWidth: .infinity, minHeight: AppSize.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
