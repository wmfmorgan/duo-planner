import Testing
@testable import DuoPlannerCore

@Test func periodKeyCanonicalStrings() {
    #expect(PeriodKey(rawValue: "life")?.level == .life)
    #expect(PeriodKey(rawValue: "2026")?.level == .year)
    #expect(PeriodKey(rawValue: "2026-Q2")?.level == .quarter)
    #expect(PeriodKey(rawValue: "2026-04")?.level == .month)
    #expect(PeriodKey(rawValue: "2026-W14")?.level == .week)
    #expect(PeriodKey(rawValue: "2026-04-03")?.level == .day)
    #expect(PeriodKey.life.rawValue == "life")
}

@Test func periodKeyRejectsMismatchAndInvalid() {
    #expect(PeriodKey(level: .month, rawValue: "2026-Q2") == nil)
    #expect(PeriodKey(rawValue: "2026-13") == nil)
    #expect(PeriodKey(rawValue: "2026-02-30") == nil)
    #expect(PeriodKey(rawValue: "2026-W00") == nil)
    #expect(PeriodKey(level: .day, rawValue: "2026-04-03")?.rawValue == "2026-04-03")
}
