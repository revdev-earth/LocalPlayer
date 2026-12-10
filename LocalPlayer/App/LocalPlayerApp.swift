import SwiftUI
import SwiftData

@main
struct LocalPlayerApp: App {
    private let container: ModelContainer
    @State private var services: AppServices
    @State private var uiState = AppUIState()
    @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue

    init() {
        let container: ModelContainer
        do {
            container = try AppSchema.makeContainer()
        } catch {
            fatalError("Could not create the library database: \(error)")
        }
        self.container = container
        _services = State(initialValue: AppServices(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(services)
                .environment(uiState)
                .environment(\.locale, (AppLanguage(rawValue: languageRaw) ?? .system).locale)
                .modelContainer(container)
                .appTheme()
        }
    }
}
