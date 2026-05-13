import SwiftUI
import SwiftData

@main
struct BreadcrumbApp: App {
    @StateObject private var observationEngine = ObservationEngine()

    let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ContextSnapshot.self,
            Session.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(observationEngine)
                .modelContainer(sharedModelContainer)
                .onAppear {
                    // Wire the model context into the engine so it can persist snapshots
                    observationEngine.modelContext = sharedModelContainer.mainContext
                }
        } label: {
            BreadcrumbMenuIcon(isAnalyzing: observationEngine.isAnalyzing)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(observationEngine)
        }
    }
}
