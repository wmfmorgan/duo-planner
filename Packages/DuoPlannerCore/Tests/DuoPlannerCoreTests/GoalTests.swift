import Foundation
import Testing
@testable import DuoPlannerCore

@Test func goalStoresDomainFields() throws {
    let parent = UUID()
    let key = try #require(PeriodKey(rawValue: "2026-04"))
    let stamp = Date(timeIntervalSince1970: 1_775_000_000)
    let goal = Goal(
        title: "Ship chassis",
        level: .month,
        periodKey: key,
        parentID: parent,
        status: .active,
        sortOrder: 2,
        updatedAt: stamp
    )
    #expect(goal.title == "Ship chassis")
    #expect(goal.level == .month)
    #expect(goal.periodKey == key)
    #expect(goal.parentID == parent)
    #expect(goal.status == .active)
    #expect(goal.sortOrder == 2)
    #expect(goal.updatedAt == stamp)
    #expect(goal.goalDescription == nil)
    #expect(goal.tags.isEmpty)
    #expect(goal.domain == nil)
    #expect(goal.rolloverReviewDay == nil)
}
