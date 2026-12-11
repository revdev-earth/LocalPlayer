import SwiftUI

/// Main container: three tabs, persistent mini player, compact bottom bar and global sheets.
struct RootView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var ui = ui

        TabView(selection: $ui.selectedTab) {
            HomeView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.home)
            SearchView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.search)
            LibraryView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.library)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if services.player.hasCurrentTrack {
                    MiniPlayerView()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                BottomNavigation(selection: $ui.selectedTab) {
                    ui.isCreateMenuPresented = true
                }
            }
            .animation(AppTheme.animation, value: services.player.hasCurrentTrack)
        }
        .overlay(alignment: .top) { ImportOverlay() }
        .overlay(alignment: .bottom) { ToastView().padding(.bottom, 130) }
        .sheet(isPresented: $ui.isCreateMenuPresented) {
            CreateMenuSheet()
                .presentationDetents([.height(430)])
                .presentationDragIndicator(.visible)
                .presentationBackground(AppColors.backgroundSecondary)
        }
        .fullScreenCover(isPresented: $ui.isPlayerPresented) {
            FullPlayerView()
                .appSheetHost(.player)
                // Clear so the app shows through behind the player while it is dragged down.
                .presentationBackground(.clear)
        }
        .appSheetHost(.root)
        .importFlow()
        .appScreenBackground()
        .onChange(of: scenePhase) { _, phase in
            services.player.setBackground(phase != .active)
            if phase == .active {
                services.importer.syncLinkedFolders(automatic: true)
            } else {
                services.player.refreshNowPlaying()
                services.player.persistState()
            }
        }
    }
}
