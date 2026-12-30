import Foundation
import Testing
@testable import DuoPlannerCore

private func key(_ raw: String) throws -> PeriodKey {
    try #require(PeriodKey(rawValue: raw))
}

private func goal(
    _ title: String,
    _ raw: String,
    parent: UUID? = nil,
    status: GoalStatus = .toDo,
    sort: Int = 0
) throws -> Goal {
    Goal(title: title, periodKey: try key(raw), parentID: parent, status: status, sortOrder: sort)
}

@Test func outlineFlattensDepthFirstInCascadeOrderIncludingSkippedLevelsAndDayToDay() throws {
    let life = Goal(title: "Life root", periodKey: .life, sortOrder: 0)
    let year = try goal("Year", "2026", parent: life.id, sort: 0)
    let quarter = try goal("Quarter", "2026-Q1", parent: year.id, sort: 0)
    let day = try goal("Day under quarter", "2026-01-15", parent: quarter.id, sort: 0)
    let dayParent = try goal("Day parent", "2026-01-16", sort: 1)
    let dayChild = try goal("Day child", "2026-01-16", parent: dayParent.id, sort: 0)
    let laterRoot = try goal("Later root", "2026", sort: 2)
    let siblingFirst = try goal("Alpha child", "2026-Q2", parent: year.id, sort: 1)
    let goals = [laterRoot, dayChild, siblingFirst, day, quarter, year, life, dayParent]

    let rows = GoalTreeOutline.rows(in: goals)
    #expect(rows.map(\.goal.title) == [
        "Life root", "Year", "Quarter", "Day under quarter", "Alpha child",
        "Day parent", "Day child", "Later root"
    ])
    #expect(rows.map(\.depth) == [0, 1, 2, 3, 2, 0, 1, 0])
    #expect(rows[6].parentIsDay)
    #expect(!rows[3].parentIsDay)
    #expect(GoalTreeOutline.levelLabel(for: rows[6]) == "Day → Day")
    #expect(GoalTreeOutline.levelLabel(for: rows[3]) == "Day")
    #expect(GoalTreeOutline.levelLabel(for: rows[2]) == "Quarter")
}

@Test func outlineIndentFollowsDepthAndCapsNarrowAtTwentyFour() {
    #expect(GoalTreeOutline.indent(depth: 0, narrow: false) == 0)
    #expect(GoalTreeOutline.indent(depth: 1, narrow: false) == 16)
    #expect(GoalTreeOutline.indent(depth: 4, narrow: false) == 64)
    #expect(GoalTreeOutline.indent(depth: 1, narrow: true) == 8)
    #expect(GoalTreeOutline.indent(depth: 3, narrow: true) == 24)
    #expect(GoalTreeOutline.indent(depth: 5, narrow: true) == 24)
}

@Test func pillJumpTargetsFirstRowOfLevelAndMissingLevelIsNil() throws {
    let life = Goal(title: "Life root", periodKey: .life)
    let year = try goal("Year", "2026", parent: life.id)
    let day = try goal("Day", "2026-01-15", parent: year.id)
    let rows = GoalTreeOutline.rows(in: [day, year, life])

    #expect(GoalTreeOutline.jumpIndex(for: nil, in: rows) == 0)
    #expect(GoalTreeOutline.jumpIndex(for: .life, in: rows) == 0)
    #expect(GoalTreeOutline.jumpIndex(for: .year, in: rows) == 1)
    #expect(GoalTreeOutline.jumpIndex(for: .day, in: rows) == 2)
    #expect(GoalTreeOutline.jumpIndex(for: .month, in: rows) == nil)
    #expect(GoalTreeOutline.missingLevelAnnouncement(for: .quarter) == "No Quarter goals.")
    #expect(GoalTreeOutline.missingLevelAnnouncement(for: .month) == "No Month goals.")
}
