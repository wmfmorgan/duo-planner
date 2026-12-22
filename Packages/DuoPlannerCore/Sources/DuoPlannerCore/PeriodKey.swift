public struct PeriodKey: Hashable, Sendable, Codable {
    public let level: TimeframeLevel
    public let rawValue: String

    public static let life = PeriodKey(rawValue: "life")!

    public init?(rawValue: String) {
        guard let level = Self.level(for: rawValue) else { return nil }
        self.level = level
        self.rawValue = rawValue
    }

    public init?(level: TimeframeLevel, rawValue: String) {
        guard let parsed = PeriodKey(rawValue: rawValue), parsed.level == level else { return nil }
        self.level = parsed.level
        self.rawValue = parsed.rawValue
    }

    private static func level(for raw: String) -> TimeframeLevel? {
        if raw == "life" { return .life }
        let p = raw.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 1, isYear(p[0]) else { return nil }
        if p.count == 1 { return .year }
        if p.count == 2, p[1].count == 2, p[1].first == "Q", let q = Int(p[1].dropFirst()), (1...4).contains(q) { return .quarter }
        if p.count == 2, p[1].count == 3, p[1].first == "W", let w = Int(p[1].dropFirst()), (1...53).contains(w) { return .week }
        if p.count == 2, isMonth(p[1]) { return .month }
        if p.count == 3, isMonth(p[1]), isDay(p[2], month: p[1], year: p[0]) { return .day }
        return nil
    }

    private static func isYear(_ s: String) -> Bool { s.count == 4 && s.allSatisfy(\.isNumber) }
    private static func isMonth(_ s: String) -> Bool { s.count == 2 && (1...12).contains(Int(s) ?? 0) }

    private static func isDay(_ s: String, month: String, year: String) -> Bool {
        guard s.count == 2, let d = Int(s), let m = Int(month), let y = Int(year), d >= 1 else { return false }
        let lengths = [31, (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        return d <= lengths[m - 1]
    }
}
