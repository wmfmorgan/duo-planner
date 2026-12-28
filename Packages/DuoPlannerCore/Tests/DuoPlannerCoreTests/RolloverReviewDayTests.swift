import Foundation
import Testing
@testable import DuoPlannerCore

@Test func goalDefaultsRolloverReviewDayToNil() throws {
    let goal = Goal(title: "Day", periodKey: try #require(PeriodKey(rawValue: "2026-04-04")))
    #expect(goal.rolloverReviewDay == nil)
}

@Test func planSetsReviewDayOnUnfinishedGoalsIncludingMovedSubGoals() throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let yesterday = try #require(PeriodKey(rawValue: "2026-04-03"))
    let parent = Goal(title: "Parent", periodKey: yesterday, status: .doing)
    let doingChild = Goal(title: "Doing child", periodKey: yesterday, parentID: parent.id, status: .doing)
    let todoChild = Goal(title: "Todo child", periodKey: yesterday, parentID: parent.id, status: .toDo)
    let doneChild = Goal(title: "Done child", periodKey: yesterday, parentID: parent.id, status: .done)
    let cancelledChild = Goal(
        title: "Cancelled child", periodKey: yesterday, parentID: parent.id, status: .cancelled
    )
    let moved = RolloverPlanner.plan(
        goals: [parent, doingChild, todoChild, doneChild, cancelledChild], today: today
    )
    #expect(moved.first { $0.id == parent.id }?.rolloverReviewDay == today)
    #expect(moved.first { $0.id == doingChild.id }?.rolloverReviewDay == today)
    #expect(moved.first { $0.id == todoChild.id }?.rolloverReviewDay == today)
    #expect(moved.first { $0.id == doneChild.id }?.rolloverReviewDay == nil)
    #expect(moved.first { $0.id == cancelledChild.id }?.rolloverReviewDay == nil)
    #expect(moved.allSatisfy { $0.periodKey == today })
}

@Test func movedDoesNotSetOrClearRolloverReviewDay() throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let yesterday = try #require(PeriodKey(rawValue: "2026-04-03"))
    var goal = Goal(title: "Day", periodKey: yesterday, status: .doing)
    goal.rolloverReviewDay = yesterday
    let moved = RolloverPlanner.moved(goal, to: today)
    #expect(moved.periodKey == today)
    #expect(moved.rolloverReviewDay == yesterday)
    #expect(moved.rolledOverFromPeriodKey == yesterday)
}

@Test func pendingReviewListsOpenTodayGoalsMarkedForReview() throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    var later = Goal(title: "Later", periodKey: today, status: .doing, sortOrder: 2)
    later.rolloverReviewDay = today
    var earlier = Goal(title: "Earlier", periodKey: today, status: .toDo, sortOrder: 1)
    earlier.rolloverReviewDay = today
    var done = Goal(title: "Done", periodKey: today, status: .done)
    done.rolloverReviewDay = today
    var cancelled = Goal(title: "Gone", periodKey: today, status: .cancelled)
    cancelled.rolloverReviewDay = today
    var otherDay = Goal(
        title: "Tomorrow", periodKey: try #require(PeriodKey(rawValue: "2026-04-05")), status: .doing
    )
    otherDay.rolloverReviewDay = today
    var unmarked = Goal(title: "Unmarked", periodKey: today, status: .doing)
    unmarked.rolloverReviewDay = nil
    let pending = RolloverPlanner.pendingReview(
        in: [later, earlier, done, cancelled, otherDay, unmarked], today: today
    )
    #expect(pending.map(\.id) == [earlier.id, later.id])
    #expect(RolloverPlanner.pendingReview(in: [earlier], today: try #require(PeriodKey(rawValue: "2026-W14"))).isEmpty)
}

@Test func applyAndMovesClearReviewDayWithoutClearingOrigin() throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    var goal = Goal(
        title: "Day", periodKey: today, status: .doing, rolledOverFromPeriodKey: PeriodKey(rawValue: "2026-04-03")
    )
    goal.rolloverReviewDay = today
    let kept = RolloverPlanner.apply(.keepToday, to: goal, today: today)
    #expect(kept.periodKey == today)
    #expect(kept.rolloverReviewDay == nil)
    #expect(kept.rolledOverFromPeriodKey?.rawValue == "2026-04-03")

    let tomorrow = RolloverPlanner.apply(.tomorrow, to: goal, today: today)
    #expect(tomorrow.periodKey.rawValue == "2026-04-05")
    #expect(tomorrow.rolloverReviewDay == nil)
    #expect(tomorrow.rolledOverFromPeriodKey?.rawValue == "2026-04-03")

    let cancelled = RolloverPlanner.apply(.cancel, to: goal, today: today)
    #expect(cancelled.status == .cancelled)
    #expect(cancelled.rolloverReviewDay == nil)
    #expect(cancelled.rolledOverFromPeriodKey?.rawValue == "2026-04-03")

    var child = Goal(title: "Child", periodKey: today, parentID: goal.id, status: .doing)
    child.rolloverReviewDay = today
    child.rolledOverFromPeriodKey = PeriodKey(rawValue: "2026-04-03")
    let moved = RolloverPlanner.moves(for: .tomorrow, goal: goal, today: today, in: [goal, child])
    #expect(moved.allSatisfy { $0.rolloverReviewDay == nil })
    #expect(moved.allSatisfy { $0.rolledOverFromPeriodKey?.rawValue == "2026-04-03" })
}
