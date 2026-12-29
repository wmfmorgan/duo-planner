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
            let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
            #if DEBUG
            let memory = ProcessInfo.processInfo.arguments.contains("-uiTesting")
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: memory)
            container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-uiTesting") && args.contains("-seedRolloverReview") {
                try Self.seedRolloverReview(in: container.mainContext)
            }
            #else
            container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self)
            #endif
        } catch {
            fatalError("ModelContainer failed")
        }
    }

    #if DEBUG
    private static func seedRolloverReview(in context: ModelContext) throws {
        let today = PeriodKey.day(containing: Date(), timeZone: .current)
        for index in 0..<2 {
            let stored = DuoPlannerSchemaV3.GoalRecord()
            stored.apply(Goal(
                title: "UI Rolled \(index)", periodKey: today, status: .doing,
                sortOrder: index, rolloverReviewDay: today
            ))
            context.insert(stored)
        }
        try context.save()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootShellView(router: router)
        }
        .modelContainer(container)
    }
}
