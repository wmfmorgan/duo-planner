import SwiftData
import SwiftUI
import DuoPlannerCore

@main
struct DuoPlannerApp: App {
    @State private var router = DuoPlannerApp.makeRouter()
    private let container: ModelContainer

    static func makeRouter(now: Date = Date(), timeZone: TimeZone = .current) -> PlannerRouter {
        PlannerRouter(activeSpread: PeriodKey.day(containing: now, timeZone: timeZone))
    }

    init() {
        do {
            let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
            container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self)
        } catch {
            fatalError("ModelContainer failed")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootShellView(router: router)
        }
        .modelContainer(container)
    }
}
