import Testing
@testable import DuoPlannerCore

@Test func timeframeLevelOrder() {
    #expect(TimeframeLevel.life < .year)
    #expect(TimeframeLevel.year < .quarter)
    #expect(TimeframeLevel.quarter < .month)
    #expect(TimeframeLevel.month < .week)
    #expect(TimeframeLevel.week < .day)
    #expect(TimeframeLevel.allCases == [.life, .year, .quarter, .month, .week, .day])
}
