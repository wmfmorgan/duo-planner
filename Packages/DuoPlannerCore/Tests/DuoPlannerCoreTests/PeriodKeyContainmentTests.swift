import Testing
@testable import DuoPlannerCore

@Test func periodKeyContainsAcrossAllSixLevels() throws {
    let life = PeriodKey.life
    let year = try #require(PeriodKey(rawValue: "2026"))
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let week = try #require(PeriodKey(rawValue: "2026-W14"))
    let day = try #require(PeriodKey(rawValue: "2026-04-03"))

    #expect(life.contains(life))
    #expect(life.contains(year))
    #expect(life.contains(quarter))
    #expect(life.contains(month))
    #expect(life.contains(week))
    #expect(life.contains(day))

    #expect(year.contains(year))
    #expect(year.contains(quarter))
    #expect(year.contains(month))
    #expect(year.contains(week))
    #expect(year.contains(day))

    #expect(quarter.contains(quarter))
    #expect(quarter.contains(month))
    #expect(quarter.contains(week))
    #expect(quarter.contains(day))

    #expect(month.contains(month))
    #expect(month.contains(week))
    #expect(month.contains(day))

    #expect(week.contains(week))
    #expect(week.contains(day))
    #expect(day.contains(day))
}

@Test func periodKeyISOWeekContainmentAndYearBoundaries() throws {
    let year2025 = try #require(PeriodKey(rawValue: "2025"))
    let year2026 = try #require(PeriodKey(rawValue: "2026"))
    let q1 = try #require(PeriodKey(rawValue: "2026-Q1"))
    let q2 = try #require(PeriodKey(rawValue: "2026-Q2"))
    let march = try #require(PeriodKey(rawValue: "2026-03"))
    let april = try #require(PeriodKey(rawValue: "2026-04"))
    let week01 = try #require(PeriodKey(rawValue: "2026-W01"))
    let week14 = try #require(PeriodKey(rawValue: "2026-W14"))
    let dec29 = try #require(PeriodKey(rawValue: "2025-12-29"))
    let jan1 = try #require(PeriodKey(rawValue: "2026-01-01"))
    let apr3 = try #require(PeriodKey(rawValue: "2026-04-03"))
    let mar30 = try #require(PeriodKey(rawValue: "2026-03-30"))

    #expect(week01.contains(dec29))
    #expect(week01.contains(jan1))
    #expect(year2026.contains(week01))
    #expect(!year2025.contains(week01))
    #expect(year2025.contains(dec29))
    #expect(!year2026.contains(dec29))
    #expect(q1.contains(week01))
    #expect(!q2.contains(week01))

    #expect(week14.contains(mar30))
    #expect(week14.contains(apr3))
    #expect(year2026.contains(week14))
    #expect(q2.contains(week14))
    #expect(!q1.contains(week14))
    #expect(april.contains(week14))
    #expect(!march.contains(week14))
}

@Test func periodKeyRejectsInvalidCrossPeriodContainment() throws {
    let year = try #require(PeriodKey(rawValue: "2026"))
    let q1 = try #require(PeriodKey(rawValue: "2026-Q1"))
    let q2 = try #require(PeriodKey(rawValue: "2026-Q2"))
    let april = try #require(PeriodKey(rawValue: "2026-04"))
    let may = try #require(PeriodKey(rawValue: "2026-05"))
    let week14 = try #require(PeriodKey(rawValue: "2026-W14"))
    let week15 = try #require(PeriodKey(rawValue: "2026-W15"))
    let apr3 = try #require(PeriodKey(rawValue: "2026-04-03"))
    let may1 = try #require(PeriodKey(rawValue: "2026-05-01"))
    let otherYear = try #require(PeriodKey(rawValue: "2025-Q2"))

    #expect(!q1.contains(q2))
    #expect(!q1.contains(april))
    #expect(!april.contains(may))
    #expect(!april.contains(may1))
    #expect(!week14.contains(week15))
    #expect(!week14.contains(may1))
    #expect(!year.contains(otherYear))
    #expect(!q2.contains(year))
    #expect(!april.contains(q2))
    #expect(!apr3.contains(week14))
    #expect(PeriodKey.life.contains(.life))
    #expect(q2.contains(april))
}
