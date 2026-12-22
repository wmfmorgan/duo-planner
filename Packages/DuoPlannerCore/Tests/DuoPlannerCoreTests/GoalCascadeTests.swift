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
    status: GoalStatus = .active,
    sort: Int = 0,
    id: UUID = UUID()
) throws -> Goal {
    Goal(id: id, title: title, periodKey: try key(raw), parentID: parent, status: status, sortOrder: sort)
}

@Test func cascadeAcceptsValidParentLinksIncludingSkippedLevels() throws {
    let year = try goal("Year", "2026")
    let quarter = try goal("Quarter", "2026-Q2", parent: year.id)
    let day = try goal("Day", "2026-04-03", parent: quarter.id)
    let goals = [year, quarter, day]
    try GoalCascade.validate(quarter, in: goals)
    try GoalCascade.validate(day, in: goals)
}

@Test func cascadeRejectsInvalidLevelPeriodSelfParentAndMissingParent() throws {
    let year = try goal("Year", "2026")
    let otherYear = try goal("Other", "2025")
    let month = try goal("Month", "2026-04")
    let mismatched = try goal("Mismatch", "2025-Q1", parent: year.id)
    let inverted = try goal("Inverted", "2026", parent: month.id)
    var selfParent = year
    selfParent.parentID = year.id
    let orphan = try goal("Orphan", "2026-Q2", parent: UUID())

    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(mismatched, in: [year, mismatched])
    }
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validate(inverted, in: [month, inverted])
    }
    #expect(throws: GoalCascadeError.selfParent) {
        try GoalCascade.validate(selfParent, in: [selfParent])
    }
    #expect(throws: GoalCascadeError.parentNotFound) {
        try GoalCascade.validate(orphan, in: [orphan])
    }
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validate(try goal("Same", "2025", parent: otherYear.id), in: [otherYear])
    }
}

@Test func cascadeRejectsCyclesWhenReparenting() throws {
    let life = try goal("Life", "life")
    var year = try goal("Year", "2026", parent: life.id)
    let quarter = try goal("Quarter", "2026-Q2", parent: year.id)
    year.parentID = quarter.id
    #expect(throws: GoalCascadeError.cycle) {
        try GoalCascade.validate(year, in: [life, year, quarter])
    }
}

@Test func ancestorChainWalksFromGoalUpToLife() throws {
    let life = try goal("Life", "life")
    let year = try goal("Year", "2026", parent: life.id)
    let quarter = try goal("Quarter", "2026-Q2", parent: year.id)
    let month = try goal("Month", "2026-04", parent: quarter.id)
    let goals = [month, quarter, year, life]

    #expect(GoalCascade.ancestorChain(of: month.id, in: goals).map(\.title) == ["Month", "Quarter", "Year", "Life"])
    #expect(GoalCascade.ancestors(of: month.id, in: goals).map(\.title) == ["Quarter", "Year", "Life"])
}

@Test func childrenAndDescendantsAreSorted() throws {
    let year = try goal("Year", "2026")
    let later = try goal("Later", "2026-Q2", parent: year.id, sort: 2)
    let earlier = try goal("Earlier", "2026-Q1", parent: year.id, sort: 1)
    let nested = try goal("Nested", "2026-04", parent: earlier.id, sort: 1)
    let goals = [year, later, earlier, nested]

    #expect(GoalCascade.children(of: year.id, in: goals).map(\.title) == ["Earlier", "Later"])
    #expect(GoalCascade.descendants(of: year.id, in: goals).map(\.title) == ["Earlier", "Nested", "Later"])
}

@Test func descendantsAreSafeAgainstCycles() throws {
    var year = try goal("Year", "2026")
    let quarter = try goal("Quarter", "2026-Q2", parent: year.id)
    year.parentID = quarter.id
    #expect(GoalCascade.descendants(of: year.id, in: [year, quarter]).map(\.title) == ["Quarter"])
}

@Test func progressRollsUpLeavesParentsAndArchivedChildren() throws {
    let leafDone = try goal("Done", "2026-04-03", status: .completed)
    let leafOpen = try goal("Open", "2026-04-04")
    #expect(GoalCascade.progress(for: leafDone.id, in: [leafDone]) == 1)
    #expect(GoalCascade.progress(for: leafOpen.id, in: [leafOpen]) == 0)

    let week = try goal("Week", "2026-W14")
    let doneDay = try goal("DoneDay", "2026-04-03", parent: week.id, status: .completed)
    let openDay = try goal("OpenDay", "2026-04-04", parent: week.id)
    let archived = try goal("Archived", "2026-04-05", parent: week.id, status: .archived)
    #expect(GoalCascade.progress(for: week.id, in: [week, doneDay, openDay, archived]) == 0.5)

    let month = try goal("Month", "2026-04")
    var nestedWeek = week
    nestedWeek.parentID = month.id
    let onlyArchived = try goal("MonthArchived", "2026-05", status: .completed)
    let archivedChild = try goal("Gone", "2026-05-01", parent: onlyArchived.id, status: .archived)
    #expect(GoalCascade.progress(for: month.id, in: [month, nestedWeek, doneDay, openDay, archived]) == 1.0 / 3.0)
    #expect(GoalCascade.progress(for: onlyArchived.id, in: [onlyArchived, archivedChild]) == 1)
}
