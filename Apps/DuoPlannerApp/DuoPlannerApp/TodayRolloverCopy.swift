import Foundation
import DuoPlannerCore

enum TodayRolloverCopy {
    static func header(_ count: Int) -> String {
        count == 0 ? "Rollover" : "Rollover (\(count))"
    }

    static func summary(_ count: Int) -> String {
        count == 1 ? "1 unfinished goal rolled over" : "\(count) unfinished goals rolled over"
    }

    static func pillHint(_ count: Int) -> String {
        count == 0 ? reviewHint : "\(summary(count)). \(reviewHint)"
    }

    static let reviewHint = "Opens Rollover Review."

    static let cancelledNote = "Cancelled goals stay in your history but are excluded from active progress rollups — dropping what no longer matters never penalizes your parent goals."

    static func unfinishedTitle(_ count: Int) -> String {
        count == 1 ? "1 Unfinished Day Goal" : "\(count) Unfinished Day Goals"
    }

    static func itemCount(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count) items"
    }

    static func goalCount(_ count: Int) -> String {
        count == 1 ? "1 goal" : "\(count) goals"
    }

    static func applyTitle(_ count: Int) -> String {
        "Apply Rollover Decisions (\(count))"
    }

    static func lastChecked(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened)
        format.locale = locale
        format.timeZone = timeZone
        return "Last checked: Today at \(date.formatted(format))"
    }

    static func fromDay(_ period: PeriodKey, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
        guard period.level == .day else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let start = period.dateInterval(calendar: calendar)?.start else { return nil }
        var format = Date.FormatStyle().weekday(.wide).month(.abbreviated).day()
        format.locale = locale
        format.timeZone = timeZone
        return "From \(start.formatted(format))"
    }

    static func followAnnouncement(choice: RolloverChoice, count: Int) -> String? {
        guard count > 0 else { return nil }
        switch choice {
        case .tomorrow:
            return count == 1 ? "1 sub-goal also moves to Tomorrow." : "\(count) sub-goals also move to Tomorrow."
        case .keepToday:
            return count == 1 ? "1 sub-goal also stays on today." : "\(count) sub-goals also stay on today."
        case .cancel:
            return count == 1
                ? "1 sub-goal stays on today and isn't cancelled."
                : "\(count) sub-goals stay on today and aren't cancelled."
        }
    }
}

