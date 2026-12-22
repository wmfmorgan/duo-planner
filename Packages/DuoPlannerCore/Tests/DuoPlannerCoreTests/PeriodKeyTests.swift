import Foundation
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
    #expect(PeriodKey(rawValue: "2026-+1") == nil)
    #expect(PeriodKey(rawValue: "2026-W+1") == nil)
    #expect(PeriodKey(rawValue: "2026-04-+1") == nil)
    #expect(PeriodKey(rawValue: "٢٠٢٦") == nil)
}

@Test func periodKeyDecodingRejectsInvalidAndMismatchedJSON() throws {
    let decoder = JSONDecoder()
    let valid = try decoder.decode(PeriodKey.self, from: Data(#"{"level":"month","rawValue":"2026-04"}"#.utf8))
    #expect(valid.rawValue == "2026-04")
    #expect(valid.level == .month)
    #expect(throws: DecodingError.self) {
        try decoder.decode(PeriodKey.self, from: Data(#"{"level":"year","rawValue":"2026-04"}"#.utf8))
    }
    #expect(throws: DecodingError.self) {
        try decoder.decode(PeriodKey.self, from: Data(#"{"level":"year","rawValue":"nope"}"#.utf8))
    }
}
