import SwiftData
import SwiftUI
import DuoPlannerCore

@main
struct DuoPlannerApp: App {
    @State private var router = PlannerRouter()
    private let container: ModelContainer

    init() {
        do {
            let schema = Schema(versionedSchema: DuoPlannerSchemaV1.self)
            container = try ModelContainer(
                for: schema,
                migrationPlan: DuoPlannerMigrationPlan.self
            )
        } catch {
            fatalError("ModelContainer failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootShellView(router: router)
        }
        .modelContainer(container)
    }
}
