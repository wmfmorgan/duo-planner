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

@Test func outlineKeepsOrphanDescendantsUnderTheOrphanRoot() throws {
    let day = try key("2026-01-15")
    let missing = UUID()
    let orphan = Goal(title: "B", periodKey: day, parentID: missing, sortOrder: 0)
    let child = Goal(title: "A", periodKey: day, parentID: orphan.id, sortOrder: 1)
    let rows = GoalTreeOutline.rows(in: [child, orphan])
    #expect(rows.map(\.goal.title) == ["B", "A"])
    #expect(rows.map(\.depth) == [0, 1])
}

@Test func outlineRendersParentCyclesAsRoots() throws {
    let day = try key("2026-01-15")
    let firstID = UUID()
    let secondID = UUID()
    let first = Goal(id: firstID, title: "Cycle A", periodKey: day, parentID: secondID, sortOrder: 0)
    let second = Goal(id: secondID, title: "Cycle B", periodKey: day, parentID: firstID, sortOrder: 1)
    let rows = GoalTreeOutline.rows(in: [second, first])
    #expect(rows.map(\.goal.title) == ["Cycle A", "Cycle B"])
    #expect(rows.map(\.depth) == [0, 0])
    #expect(rows.count == 2)
}

@Test func rollupAndVoiceLabelShareLeafCounts() throws {
    let day = try key("2026-01-15")
    let leaf = Goal(title: "Leaf", periodKey: day, status: .done)
    let open = Goal(title: "Open", periodKey: day, status: .toDo)
    let cancelled = Goal(title: "Gone", periodKey: day, status: .cancelled)
    let doneSnap = GoalTreeOutline.rollup(for: leaf, in: [leaf])
    #expect(doneSnap.percent == 100)
    #expect(doneSnap.done == 1 && doneSnap.active == 1)
    #expect(!doneSnap.hasActiveDescendants)
    let openSnap = GoalTreeOutline.rollup(for: open, in: [open])
    #expect(openSnap.percent == 0)
    #expect(openSnap.done == 0 && openSnap.active == 1)
    let cancelledSnap = GoalTreeOutline.rollup(for: cancelled, in: [cancelled])
    #expect(cancelledSnap.percent == 0)
    #expect(cancelledSnap.done == 0 && cancelledSnap.active == 0)
    #expect(GoalTreeOutline.voiceLabel(for: leaf, snap: doneSnap, levelPhrase: "Day goal").contains("100% complete, 1 of 1 active steps done"))
    #expect(GoalTreeOutline.voiceLabel(for: open, snap: openSnap, levelPhrase: "Day goal").contains("0% complete, 0 of 1 active steps done"))
}

@Test func inspectorCopyPinsPeriodLabelsCrumbsAndCancelledRollup() throws {
    let locale = Locale(identifier: "en_US")
    let zone = TimeZone(secondsFromGMT: 0)!
    #expect(GoalTreeOutline.periodLabel(.life, locale: locale, timeZone: zone) == "Life")
    #expect(GoalTreeOutline.periodLabel(try key("2027"), locale: locale, timeZone: zone) == "2027")
    #expect(GoalTreeOutline.periodLabel(try key("2027-Q1"), locale: locale, timeZone: zone) == "Q1 2027")
    #expect(GoalTreeOutline.periodLabel(try key("2027-03"), locale: locale, timeZone: zone) == "Mar 2027")
    #expect(GoalTreeOutline.periodLabel(try key("2026-W51"), locale: locale, timeZone: zone) == "Week 51, 2026")
    #expect(GoalTreeOutline.periodLabel(try key("2026-12-30"), locale: locale, timeZone: zone) == "Wed, Dec 30")

    let life = Goal(title: "Thriving Health", periodKey: .life)
    let year = try goal("Half Marathon", "2026", parent: life.id)
    let crumbs = GoalTreeOutline.ancestorCrumbs(for: year, in: [life, year])
    #expect(crumbs.map(\.label) == ["Life: Thriving Health"])
    #expect(GoalTreeOutline.ancestorCrumbs(for: life, in: [life, year]).isEmpty)

    let childDone = Goal(title: "Done child", periodKey: try key("2026-01-15"), parentID: year.id, status: .done)
    let childOpen = Goal(title: "Open child", periodKey: try key("2026-01-16"), parentID: year.id, status: .toDo)
    let childGone = Goal(title: "Gone child", periodKey: try key("2026-01-17"), parentID: year.id, status: .cancelled)
    let catalog = [life, year, childDone, childOpen, childGone]
    let snap = GoalTreeOutline.rollup(for: year, in: catalog)
    #expect(GoalTreeOutline.cancelledDescendantCount(for: year, in: catalog) == 1)
    #expect(GoalTreeOutline.rollupLine(snap: snap, cancelled: 1) == "1 of 2 active steps done · 1 Cancelled excluded from denominator")
    #expect(GoalTreeOutline.rollupLine(snap: snap, cancelled: 0) == "1 of 2 active steps done")
}
