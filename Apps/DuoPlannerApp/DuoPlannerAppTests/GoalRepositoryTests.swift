import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class GoalRepositoryTests: XCTestCase {
    func testCRUDFetchByPeriodAndDelete() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let stamp = Date(timeIntervalSince1970: 1_775_000_000)
        let goal = Goal(
            title: "April focus",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04")),
            sortOrder: 1,
            updatedAt: stamp
        )

        try await repo.save(goal)
        let fetched = try await repo.goal(id: goal.id)
        XCTAssertEqual(fetched?.title, "April focus")
        XCTAssertEqual(fetched?.periodKey.rawValue, "2026-04")
        XCTAssertEqual(fetched?.updatedAt, stamp)

        let periodGoals = try await repo.goals(for: goal.periodKey)
        XCTAssertEqual(periodGoals.map(\.id), [goal.id])
        let all = try repo.all()
        XCTAssertEqual(all.count, 1)

        var updated = goal
        updated.title = "April ship"
        try await repo.save(updated)
        let afterUpdate = try await repo.goal(id: goal.id)
        XCTAssertEqual(afterUpdate?.title, "April ship")

        try await repo.delete(id: goal.id)
        let afterDelete = try await repo.goal(id: goal.id)
        let remaining = try repo.all()
        XCTAssertNil(afterDelete)
        XCTAssertTrue(remaining.isEmpty)
    }

    func testV2FieldsRoundTripAndRootLockedDomain() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let origin = try XCTUnwrap(PeriodKey(rawValue: "2026-04-02"))
        let root = Goal(
            title: "Life health",
            periodKey: .life,
            goalDescription: "SMART",
            motivation: "Why",
            futureMe: "Future",
            reflection: "Note",
            domain: .health,
            tags: ["focus"],
            rolledOverFromPeriodKey: origin
        )
        try await repo.save(root)
        let fetched = try await repo.goal(id: root.id)
        XCTAssertEqual(fetched?.goalDescription, "SMART")
        XCTAssertEqual(fetched?.motivation, "Why")
        XCTAssertEqual(fetched?.futureMe, "Future")
        XCTAssertEqual(fetched?.reflection, "Note")
        XCTAssertEqual(fetched?.domain, .health)
        XCTAssertEqual(fetched?.tags, ["focus"])
        XCTAssertEqual(fetched?.rolledOverFromPeriodKey, origin)
        XCTAssertNil(fetched?.rolloverReviewDay)
        XCTAssertEqual(fetched?.status, .toDo)

        let child = Goal(
            title: "Year",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026")),
            parentID: root.id,
            domain: .career
        )
        try await repo.save(child)
        let fetchedChild = try await repo.goal(id: child.id)
        let storedChild = try XCTUnwrap(fetchedChild)
        XCTAssertNil(storedChild.domain)
        let records = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertNil(records.first { $0.id == child.id }?.domainRaw)
        XCTAssertEqual(records.first { $0.id == root.id }?.statusRaw, "toDo")
    }

    func testLegacyStatusRawMapsOnReadAndRewritesOnSave() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let context = container.mainContext
        let record = DuoPlannerSchemaV3.GoalRecord()
        record.title = "Legacy"
        record.levelRaw = "month"
        record.periodKey = "2026-04"
        record.statusRaw = "completed"
        context.insert(record)
        try context.save()

        let fetched = try await repo.goal(id: record.id)
        let loaded = try XCTUnwrap(fetched)
        XCTAssertEqual(loaded.status, .done)
        try await repo.save(loaded)
        XCTAssertEqual(record.statusRaw, "done")
    }

    func testDeleteSubtreeUnlinksTasksAndRemovesDescendants() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let week = Goal(title: "Week", periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-W14")))
        let day = Goal(
            title: "Day",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04-03")),
            parentID: week.id
        )
        try await repo.save(week)
        try await repo.save(day)

        let context = container.mainContext
        let goals = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        let dayRecord = try XCTUnwrap(goals.first { $0.id == day.id })
        let task = DuoPlannerSchemaV3.TaskRecord()
        task.title = "Keep me"
        task.goal = dayRecord
        context.insert(task)
        try context.save()

        try await repo.deleteSubtree(id: week.id)
        XCTAssertTrue(try repo.all().isEmpty)
        let surviving = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.TaskRecord>())
        XCTAssertEqual(surviving.map(\.title), ["Keep me"])
        XCTAssertNil(surviving.first?.goal)
    }

    func testParentChildPersistenceRoundTrip() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let year = Goal(title: "Year", periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026")))
        let quarter = Goal(
            title: "Quarter",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-Q2")),
            parentID: year.id
        )
        try await repo.save(year)
        try await repo.save(quarter)

        let stored = try await repo.goal(id: quarter.id)
        XCTAssertEqual(stored?.parentID, year.id)
        let kids = try repo.children(of: year.id)
        XCTAssertEqual(kids.map(\.id), [quarter.id])
        let ancestors = try await repo.ancestors(of: quarter.id)
        XCTAssertEqual(ancestors.map(\.id), [year.id])
        let descendants = try await repo.descendants(of: year.id)
        XCTAssertEqual(descendants.map(\.id), [quarter.id])
    }

    func testRolledApartParentChildCanStillBeMarkedDone() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day1 = try XCTUnwrap(PeriodKey(rawValue: "2026-04-01"))
        let day2 = try XCTUnwrap(PeriodKey(rawValue: "2026-04-02"))
        let day3 = try XCTUnwrap(PeriodKey(rawValue: "2026-04-03"))
        let parent = Goal(title: "Parent", periodKey: day1, status: .doing)
        let child = Goal(title: "Child", periodKey: day1, parentID: parent.id, status: .doing)
        try await repo.save(parent)
        try await repo.save(child)

        let rolloverStore = SwiftDataRolloverStore(context: container.mainContext)
        var moves = RolloverPlanner.movedWithDayDescendants(parent, to: day2, in: [parent, child])
        try await rolloverStore.applyPeriodMoves(moves)
        let rolledParent = try await rolloverStore.goal(id: parent.id)
        let rolledChild = try await rolloverStore.goal(id: child.id)
        let storedParent = try XCTUnwrap(rolledParent)
        let storedChild = try XCTUnwrap(rolledChild)
        XCTAssertEqual(storedChild.periodKey, day2)

        var doneParent = storedParent
        doneParent.status = .done
        try await repo.save(doneParent)
        let persistedParentOptional = try await repo.goal(id: parent.id)
        let persistedParent = try XCTUnwrap(persistedParentOptional)
        let persistedChildOptional = try await rolloverStore.goal(id: child.id)
        let persistedChild = try XCTUnwrap(persistedChildOptional)
        moves = RolloverPlanner.moves(
            for: .tomorrow, goal: persistedChild, today: day2, in: [persistedParent, persistedChild]
        )
        try await rolloverStore.applyPeriodMoves(moves)

        let splitChildOptional = try await rolloverStore.goal(id: child.id)
        let splitChild = try XCTUnwrap(splitChildOptional)
        XCTAssertEqual(splitChild.periodKey, day3)
        var doneChild = splitChild
        doneChild.status = .done
        try await repo.save(doneChild)

        let savedParent = try await repo.goal(id: parent.id)
        let savedChild = try await repo.goal(id: child.id)
        let unwrappedParent = try XCTUnwrap(savedParent)
        let unwrappedChild = try XCTUnwrap(savedChild)
        XCTAssertEqual(unwrappedParent.status, .done)
        XCTAssertEqual(unwrappedChild.status, .done)
        XCTAssertEqual(unwrappedChild.parentID, parent.id)
    }

    func testRolloverReviewDayRoundTripAndManualDateChangeClearsIt() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let tomorrow = try XCTUnwrap(PeriodKey(rawValue: "2026-04-05"))
        let origin = try XCTUnwrap(PeriodKey(rawValue: "2026-04-03"))
        var goal = Goal(
            title: "Review me",
            periodKey: today,
            status: .doing,
            rolledOverFromPeriodKey: origin,
            rolloverReviewDay: today
        )
        try await repo.save(goal)
        let stored = try await repo.goal(id: goal.id)
        XCTAssertEqual(stored?.rolloverReviewDay, today)
        XCTAssertEqual(stored?.rolledOverFromPeriodKey, origin)

        goal.title = "Still reviewing"
        try await repo.save(goal)
        let unchangedPeriod = try await repo.goal(id: goal.id)
        XCTAssertEqual(unchangedPeriod?.rolloverReviewDay, today)

        goal.periodKey = tomorrow
        try await repo.save(goal)
        let moved = try await repo.goal(id: goal.id)
        XCTAssertEqual(moved?.periodKey, tomorrow)
        XCTAssertNil(moved?.rolloverReviewDay)
        XCTAssertEqual(moved?.rolledOverFromPeriodKey, origin)
        let records = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertNil(records.first { $0.id == goal.id }?.rolloverReviewDay)
        XCTAssertEqual(records.first { $0.id == goal.id }?.rolledOverFromPeriodKey, origin.rawValue)
    }

    func testInvalidCascadeIsRejectedOnSave() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let year = Goal(title: "Year", periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026")))
        try await repo.save(year)

        let mismatched = Goal(
            title: "Wrong year",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2025-Q1")),
            parentID: year.id
        )
        do {
            try await repo.save(mismatched)
            XCTFail("Expected cascade rejection")
        } catch let error as GoalCascadeError {
            XCTAssertEqual(error, .periodNotContained)
        }

        var cycleYear = year
        let quarter = Goal(
            title: "Quarter",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-Q2")),
            parentID: year.id
        )
        try await repo.save(quarter)
        cycleYear.parentID = quarter.id
        do {
            try await repo.save(cycleYear)
            XCTFail("Expected cycle rejection")
        } catch let error as GoalCascadeError {
            XCTAssertEqual(error, .cycle)
        }
    }

    func testSaveAllMovesDayParentAndSameDayChildrenAtomicallyAndRejectsInvalidBatch() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day1 = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let day2 = try XCTUnwrap(PeriodKey(rawValue: "2026-04-08"))
        let origin = try XCTUnwrap(PeriodKey(rawValue: "2026-04-03"))
        let parent = Goal(
            title: "Parent",
            periodKey: day1,
            status: .doing,
            rolledOverFromPeriodKey: origin,
            rolloverReviewDay: day1
        )
        let doneChild = Goal(title: "Done Kid", periodKey: day1, parentID: parent.id, status: .done)
        let cancelledChild = Goal(title: "Cancelled Kid", periodKey: day1, parentID: parent.id, status: .cancelled)
        try await repo.saveAll([parent, doneChild, cancelledChild])

        var movedParent = parent
        movedParent.title = "Moved Parent"
        movedParent.periodKey = day2
        movedParent.parentID = nil
        var movedDone = doneChild
        movedDone.periodKey = day2
        var movedCancelled = cancelledChild
        movedCancelled.periodKey = day2
        try await repo.saveAll([movedParent, movedDone, movedCancelled])
        let storedParent = try await repo.goal(id: parent.id)
        let storedDone = try await repo.goal(id: doneChild.id)
        let storedCancelled = try await repo.goal(id: cancelledChild.id)
        XCTAssertEqual(storedParent?.periodKey, day2)
        XCTAssertNil(storedParent?.rolloverReviewDay)
        XCTAssertEqual(storedParent?.rolledOverFromPeriodKey, origin)
        XCTAssertEqual(storedDone?.periodKey, day2)
        XCTAssertEqual(storedCancelled?.periodKey, day2)

        var badParent = try XCTUnwrap(storedParent)
        badParent.periodKey = day1
        do {
            try await repo.saveAll([badParent])
            XCTFail("Expected atomic batch rejection when children remain on day2")
        } catch let error as GoalCascadeError {
            XCTAssertEqual(error, .periodNotContained)
        }
        let unchangedParent = try await repo.goal(id: parent.id)
        XCTAssertEqual(unchangedParent?.periodKey, day2)
    }

    func testSaveAllRollsBackOnPersistFailureLeavingStoreUnchanged() async throws {
        struct ForcedPersistFailure: Error {}
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let original = Goal(title: "Original", periodKey: day)
        try await repo.save(original)

        let failingRepo = SwiftDataGoalRepository(context: container.mainContext) { _ in
            throw ForcedPersistFailure()
        }
        var modified = original
        modified.title = "Mutated"
        let inserted = Goal(title: "Unsaved New", periodKey: day)
        do {
            try await failingRepo.saveAll([modified, inserted])
            XCTFail("Expected forced persist failure")
        } catch is ForcedPersistFailure {}

        let remaining = try repo.all()
        XCTAssertEqual(remaining.map(\.id), [original.id])
        XCTAssertEqual(remaining.first?.title, "Original")
    }

    func testSaveAllPersistFailureKeepsUnrelatedUnsavedInsert() async throws {
        struct ForcedPersistFailure: Error {}
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let context = container.mainContext
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let original = Goal(title: "Original", periodKey: day)
        try await repo.save(original)

        let unrelated = DuoPlannerSchemaV3.GoalRecord()
        unrelated.title = "Unrelated unsaved"
        unrelated.levelRaw = TimeframeLevel.day.rawValue
        unrelated.periodKey = day.rawValue
        unrelated.statusRaw = GoalStatus.toDo.rawValue
        context.insert(unrelated)
        XCTAssertTrue(context.hasChanges)

        let failingRepo = SwiftDataGoalRepository(context: context) { _ in
            throw ForcedPersistFailure()
        }
        var modified = original
        modified.title = "Mutated"
        do {
            try await failingRepo.saveAll([modified])
            XCTFail("Expected forced persist failure")
        } catch is ForcedPersistFailure {}

        XCTAssertTrue(context.hasChanges)
        let pending = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertTrue(pending.contains { $0.title == "Unrelated unsaved" })
        let stored = try await repo.goal(id: original.id)
        XCTAssertEqual(stored?.title, "Original")
    }

    func testSaveAllWhileMainDirtyPersistsAndMainReadsNewValues() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let context = container.mainContext
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let original = Goal(title: "Original", periodKey: day)
        try await repo.save(original)

        let unrelated = DuoPlannerSchemaV3.GoalRecord()
        unrelated.title = "Unrelated unsaved"
        unrelated.levelRaw = TimeframeLevel.day.rawValue
        unrelated.periodKey = day.rawValue
        unrelated.statusRaw = GoalStatus.toDo.rawValue
        context.insert(unrelated)
        XCTAssertTrue(context.hasChanges)

        var modified = original
        modified.title = "Updated"
        try await repo.saveAll([modified])

        let stored = try await repo.goal(id: original.id)
        XCTAssertEqual(stored?.title, "Updated")
        XCTAssertTrue(context.hasChanges)
        let pending = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertTrue(pending.contains { $0.title == "Unrelated unsaved" })
    }

    func testSaveAllThrowsTypedErrorOnDuplicateInputIDs() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let first = Goal(title: "First", periodKey: day)
        var duplicate = first
        duplicate.title = "Duplicate"

        do {
            try await repo.saveAll([first, duplicate])
            XCTFail("Expected duplicateGoalID error")
        } catch let error as GoalRecordMappingError {
            XCTAssertEqual(error, .duplicateGoalID(first.id))
        }
        XCTAssertTrue(try repo.all().isEmpty)
    }

    private func makeRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        return (SwiftDataGoalRepository(context: container.mainContext), container)
    }
}
