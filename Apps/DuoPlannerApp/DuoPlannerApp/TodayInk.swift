import SwiftUI
import DuoPlannerCore

enum TodayInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let tertiary = Color(red: 0x6B / 255, green: 0x65 / 255, blue: 0x5F / 255)
    static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    static let complete = Color(red: 0x15 / 255, green: 0x80 / 255, blue: 0x3D / 255)
    static let hairline = Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255)
    static let bannerFill = Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255)
    static let bannerBorder = Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255)
    static let keepAllTint = Color(red: 0xEF / 255, green: 0xF6 / 255, blue: 0xFF / 255)
    static let quietFill = Color(red: 0xEF / 255, green: 0xEC / 255, blue: 0xE5 / 255)
    static let destructive = Color(red: 0xBA / 255, green: 0x1A / 255, blue: 0x1A / 255)

    static func statusName(_ status: GoalStatus) -> String {
        switch status {
        case .toDo: "To Do"
        case .doing: "Doing"
        case .done: "Done"
        case .cancelled: "Cancelled"
        }
    }

    static func symbol(_ status: GoalStatus) -> String {
        switch status {
        case .toDo: "circle"
        case .doing: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        case .cancelled: "minus.circle"
        }
    }

    static func statusTint(_ status: GoalStatus) -> Color {
        switch status {
        case .toDo: c(0x44403C)
        case .doing: accent
        case .done: complete
        case .cancelled: tertiary
        }
    }

    static func domain(_ domain: LifeDomain) -> (text: Color, fill: Color) {
        switch domain {
        case .marital: (c(0x9D174D), c(0xFCE7F3))
        case .social: (c(0x92400E), c(0xFEF3C7))
        case .career: (c(0x1D4ED8), c(0xDBEAFE))
        case .family: (c(0x0F766E), c(0xCCFBF1))
        case .health: (c(0x15803D), c(0xDCFCE7))
        case .recreation: (c(0x9A3412), c(0xFFEDD5))
        case .spiritual: (c(0x6D28D9), c(0xEDE9FE))
        case .financial: (c(0x3F6212), c(0xECFCCB))
        }
    }

    static func levelName(_ goal: Goal) -> String {
        if goal.level == .quarter, let quarter = goal.periodKey.rawValue.split(separator: "Q").last {
            return "Q\(quarter)"
        }
        return goal.level.rawValue.capitalized
    }

    private static func c(_ hex: Int) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

