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

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let raw = try c.decode(String.self, forKey: .rawValue)
        let level = try c.decode(TimeframeLevel.self, forKey: .level)
        guard let parsed = PeriodKey(rawValue: raw), parsed.level == level else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid PeriodKey"))
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(level, forKey: .level)
        try c.encode(rawValue, forKey: .rawValue)
    }

    public var dayComponents: (year: Int, month: Int, day: Int)? {
        guard level == .day else { return nil }
        let parts = rawValue.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        return (year, month, day)
    }

    private enum CodingKeys: String, CodingKey { case level, rawValue }

    private static func level(for raw: String) -> TimeframeLevel? {
        if raw == "life" { return .life }
        let p = raw.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count >= 1, asciiDigits(p[0], count: 4) != nil else { return nil }
        if p.count == 1 { return .year }
        if p.count == 2, p[1].first == "Q", let q = asciiDigits(p[1].dropFirst(), count: 1), (1...4).contains(q) { return .quarter }
        if p.count == 2, p[1].first == "W", let w = asciiDigits(p[1].dropFirst(), count: 2), (1...53).contains(w) { return .week }
        if p.count == 2, let m = asciiDigits(p[1], count: 2), (1...12).contains(m) { return .month }
        if p.count == 3 { return isDay(p[2], month: p[1], year: p[0]) ? .day : nil }
        return nil
    }

    private static func asciiDigits(_ s: Substring, count: Int) -> Int? {
        s.count == count && s.allSatisfy { $0.isASCII && $0.isNumber } ? Int(s) : nil
    }

    private static func isDay(_ s: Substring, month: Substring, year: Substring) -> Bool {
        guard let d = asciiDigits(s, count: 2), let m = asciiDigits(month, count: 2),
              let y = asciiDigits(year, count: 4), (1...12).contains(m), d >= 1 else { return false }
        let lengths = [31, (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        return d <= lengths[m - 1]
    }
}
