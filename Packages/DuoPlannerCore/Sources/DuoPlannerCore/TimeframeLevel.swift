public enum TimeframeLevel: String, CaseIterable, Comparable, Sendable, Codable {
    case life, year, quarter, month, week, day

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rank < rhs.rank
    }

    private var rank: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}
