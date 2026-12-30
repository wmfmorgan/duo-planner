import SwiftData
import SwiftUI
import DuoPlannerCore

@main
struct DuoPlannerApp: App {
    @State private var router = DuoPlannerApp.makeRouter()
    @State private var providers = DuoPlannerApp.makeProviders()
    private let container: ModelContainer

    static func makeRouter(now: Date = Date(), timeZone: TimeZone = .current) -> PlannerRouter {
        PlannerRouter(activeSpread: PeriodKey.day(containing: now, timeZone: timeZone))
    }

    static func makeProviders() -> PlannerProviders {
        #if DEBUG
        let chooseLists = ProcessInfo.processInfo.arguments.contains("-stubTodayChooseLists")
        let overdue = ProcessInfo.processInfo.arguments.contains("-stubTodayRemindersOverdue")
        if ProcessInfo.processInfo.arguments.contains("-stubTodayReminders") || chooseLists {
            return PlannerProviders.stubTodayReminders(chooseLists: chooseLists, overdue: overdue)
        }
        #endif
        return PlannerProviders.eventKit()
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
                try Self.seedRolloverReview(
                    in: container.mainContext,
                    trio: args.contains("-seedRolloverReviewTrio")
                )
            }
            #else
            container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self)
            #endif
        } catch {
            fatalError("ModelContainer failed")
        }
    }

    #if DEBUG
    private static func seedRolloverReview(in context: ModelContext, trio: Bool) throws {
        let now = Date()
        let calendar = Calendar.current
        let timeZone = calendar.timeZone
        let today = PeriodKey.day(containing: now, timeZone: timeZone)
        guard let yesterdayDate = calendar.date(byAdding: .day, value: -1, to: now) else { return }
        let yesterday = PeriodKey.day(containing: yesterdayDate, timeZone: timeZone)
        let parent = Goal(
            title: "UI Rolled Parent",
            periodKey: today,
            status: .doing,
            domain: .health,
            sortOrder: 0,
            rolledOverFromPeriodKey: yesterday,
            rolloverReviewDay: today
        )
        let goals: [Goal]
        if trio {
            let child = Goal(
                title: "UI Rolled Child",
                periodKey: today,
                parentID: parent.id,
                status: .doing,
                sortOrder: 1,
                rolledOverFromPeriodKey: yesterday,
                rolloverReviewDay: today
            )
            let other = Goal(
                title: "UI Rolled Other",
                periodKey: today,
                status: .toDo,
                sortOrder: 2,
                rolledOverFromPeriodKey: yesterday,
                rolloverReviewDay: today
            )
            goals = [parent, child, other]
        } else {
            goals = (0..<2).map { index in
                Goal(
                    title: "UI Rolled \(index)",
                    periodKey: today,
                    status: .doing,
                    domain: index == 0 ? .health : nil,
                    sortOrder: index,
                    rolledOverFromPeriodKey: yesterday,
                    rolloverReviewDay: today
                )
            }
        }
        var records: [UUID: DuoPlannerSchemaV3.GoalRecord] = [:]
        for goal in goals {
            let stored = DuoPlannerSchemaV3.GoalRecord()
            stored.apply(goal)
            context.insert(stored)
            if let parentID = goal.parentID {
                stored.parent = records[parentID]
            }
            records[goal.id] = stored
        }
        try context.save()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootShellView(router: router, providers: providers)
        }
        .modelContainer(container)
    }
}
