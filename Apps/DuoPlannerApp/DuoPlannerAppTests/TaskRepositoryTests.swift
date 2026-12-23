import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class TaskRepositoryTests: XCTestCase {
    func testCRUDLinkAndDelete() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let stamp = Date(timeIntervalSince1970: 1_775_000_000)
        let task = TaskItem(title: "Buy milk", notes: "2%", tags: ["home"], sortOrder: 2, updatedAt: stamp)

        try await repo.save(task)
        let all = try await repo.tasks(matching: .all, today: nil)
        XCTAssertEqual(all.map(\.id), [task.id])
        XCTAssertEqual(all.first?.notes, "2%")
        XCTAssertEqual(all.first?.tags, ["home"])
        XCTAssertEqual(all.first?.updatedAt, stamp)
        XCTAssertNil(all.first?.goalID)

        var updated = task
        updated.title = "Buy oat milk"
        updated.status = .doing
        try await repo.save(updated)
        let doing = try await repo.tasks(matching: .doing, today: nil)
        XCTAssertEqual(doing.map(\.title), ["Buy oat milk"])

        try await repo.delete(id: task.id)
        let remaining = try await repo.tasks(matching: .all, today: nil)
        XCTAssertTrue(remaining.isEmpty)
    }

    func testStandaloneGoalLinkedDoingAndDoneFilters() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let goal = insertDayGoal(in: container.mainContext, periodKey: "2026-04-04")
        try container.mainContext.save()

        let standalone = TaskItem(title: "Standalone", sortOrder: 1)
        let linked = TaskItem(title: "Linked", status: .doing, sortOrder: 2, goalID: goal.id)
        let done = TaskItem(title: "Done", status: .done, sortOrder: 3)
        try await repo.save(standalone)
        try await repo.save(linked)
        try await repo.save(done)

        let standaloneTasks = try await repo.tasks(matching: .standalone, today: nil)
        let linkedTasks = try await repo.tasks(matching: .goalLinked, today: nil)
        let doingTasks = try await repo.tasks(matching: .doing, today: nil)
        let doneTasks = try await repo.tasks(matching: .done, today: nil)
        XCTAssertEqual(standaloneTasks.map(\.title), ["Standalone", "Done"])
        XCTAssertEqual(linkedTasks.map(\.title), ["Linked"])
        XCTAssertEqual(doingTasks.map(\.title), ["Linked"])
        XCTAssertEqual(doneTasks.map(\.title), ["Done"])

        try await repo.link(taskID: standalone.id, to: goal.id)
        let afterLink = try await repo.tasks(matching: .goalLinked, today: nil)
        XCTAssertEqual(Set(afterLink.map(\.title)), ["Standalone", "Linked"])
        try await repo.link(taskID: standalone.id, to: nil)
        let afterUnlink = try await repo.tasks(matching: .standalone, today: nil)
        XCTAssertEqual(afterUnlink.map(\.title), ["Standalone", "Done"])
    }

    func testTodayFilterMatchesDueDateLocalDay() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let interval = try XCTUnwrap(today.dateInterval())
        let dueToday = TaskItem(title: "Due today", dueDate: interval.start.addingTimeInterval(3_600))
        let dueYesterday = TaskItem(title: "Due yesterday", dueDate: interval.start.addingTimeInterval(-3_600))
        let dueTomorrow = TaskItem(title: "Due tomorrow", dueDate: interval.end)
        try await repo.save(dueToday)
        try await repo.save(dueYesterday)
        try await repo.save(dueTomorrow)

        let matched = try await repo.tasks(matching: .today, today: today)
        XCTAssertEqual(matched.map(\.title), ["Due today"])
    }

    func testTodayFilterMatchesLinkedDayGoalPeriodKey() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let interval = try XCTUnwrap(today.dateInterval())
        let day = insertDayGoal(in: container.mainContext, periodKey: "2026-04-04")
        let otherDay = insertDayGoal(in: container.mainContext, periodKey: "2026-04-03")
        let week = DuoPlannerSchemaV2.GoalRecord()
        week.title = "Week"
        week.levelRaw = TimeframeLevel.week.rawValue
        week.periodKey = "2026-W14"
        container.mainContext.insert(week)
        try container.mainContext.save()

        try await repo.save(TaskItem(title: "Linked today", goalID: day.id))
        try await repo.save(
            TaskItem(title: "Linked other day", dueDate: interval.start.addingTimeInterval(-3_600), goalID: otherDay.id)
        )
        try await repo.save(TaskItem(title: "Linked week", goalID: week.id))
        try await repo.save(
            TaskItem(
                title: "Due today other link",
                dueDate: interval.start.addingTimeInterval(7_200),
                goalID: otherDay.id
            )
        )

        let matched = try await repo.tasks(matching: .today, today: today)
        XCTAssertEqual(Set(matched.map(\.title)), ["Linked today", "Due today other link"])
    }

    func testTodayFilterMatchesLinkedDaySubGoal() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let parent = insertDayGoal(in: container.mainContext, periodKey: "2026-04-04")
        let child = insertDayGoal(in: container.mainContext, periodKey: "2026-04-04")
        child.parent = parent
        try container.mainContext.save()

        try await repo.save(TaskItem(title: "Sub-goal task", goalID: child.id))
        let matched = try await repo.tasks(matching: .today, today: today)
        XCTAssertEqual(matched.map(\.title), ["Sub-goal task"])
    }

    func testTodayFilterNilOrNonDayTodayReturnsEmpty() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let interval = try XCTUnwrap(today.dateInterval())
        try await repo.save(TaskItem(title: "Due today", dueDate: interval.start.addingTimeInterval(60)))

        let nilToday = try await repo.tasks(matching: .today, today: nil)
        XCTAssertEqual(nilToday, [])
        let week = try XCTUnwrap(PeriodKey(rawValue: "2026-W14"))
        let weekToday = try await repo.tasks(matching: .today, today: week)
        XCTAssertEqual(weekToday, [])
        let all = try await repo.tasks(matching: .all, today: nil)
        XCTAssertEqual(all.map(\.title), ["Due today"])
    }

    func testSaveWithMissingGoalThrowsAndLeavesNoTaskRows() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let task = TaskItem(title: "Orphan link", goalID: UUID())

        do {
            try await repo.save(task)
            XCTFail("Expected missing goal")
        } catch let error as TaskRecordMappingError {
            XCTAssertEqual(error, .missingGoal)
        }

        let before = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV2.TaskRecord>())
        XCTAssertEqual(before.count, 0)
        try container.mainContext.save()
        let after = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV2.TaskRecord>())
        XCTAssertEqual(after.count, 0)
    }

    func testInvalidStatusRawThrows() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let record = DuoPlannerSchemaV2.TaskRecord()
        record.title = "Broken"
        record.statusRaw = "nope"
        container.mainContext.insert(record)
        try container.mainContext.save()

        do {
            _ = try await repo.tasks(matching: .all, today: nil)
            XCTFail("Expected invalid record")
        } catch let error as TaskRecordMappingError {
            XCTAssertEqual(error, .invalidRecord)
        }
    }

    func testLegacyStatusRawMapsOnReadAndRewritesOnSave() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let record = DuoPlannerSchemaV2.TaskRecord()
        record.title = "Legacy"
        record.statusRaw = "completed"
        container.mainContext.insert(record)
        try container.mainContext.save()

        let loaded = try await repo.tasks(matching: .all, today: nil)
        let task = try XCTUnwrap(loaded.first)
        XCTAssertEqual(task.status, .done)
        try await repo.save(task)
        XCTAssertEqual(record.statusRaw, "done")
    }

    private func insertDayGoal(in context: ModelContext, periodKey: String) -> DuoPlannerSchemaV2.GoalRecord {
        let goal = DuoPlannerSchemaV2.GoalRecord()
        goal.title = "Day \(periodKey)"
        goal.levelRaw = TimeframeLevel.day.rawValue
        goal.periodKey = periodKey
        context.insert(goal)
        return goal
    }

    private func makeRepository() throws -> (SwiftDataTaskRepository, ModelContainer) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        return (SwiftDataTaskRepository(context: container.mainContext), container)
    }
}
