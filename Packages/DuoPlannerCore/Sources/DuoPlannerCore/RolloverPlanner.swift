import Foundation

public enum RolloverChoice: String, Sendable { case keepToday, tomorrow, cancel }

public enum RolloverPlanner: Sendable {
    public static func candidates(in goals: [Goal], today: PeriodKey) -> [Goal] {
        guard today.level == .day else { return [] }
        return goals.filter {
            $0.level == .day && ($0.status == .toDo || $0.status == .doing)
                && $0.periodKey.rawValue < today.rawValue
        }.sorted(by: GoalCascade.ordered)
    }

    public static func plan(goals: [Goal], today: PeriodKey) -> [Goal] {
        candidates(in: goals, today: today).map { moved($0, to: today) }
    }

    public static func apply(_ choice: RolloverChoice, to goal: Goal, today: PeriodKey) -> Goal {
        switch choice {
        case .keepToday: return moved(goal, to: today)
        case .tomorrow: return moved(goal, to: day(after: today) ?? today)
        case .cancel:
            var next = goal
            next.status = .cancelled
            return next
        }
    }

    public static func moved(_ goal: Goal, to day: PeriodKey) -> Goal {
        guard goal.level == .day, day.level == .day, goal.periodKey != day else { return goal }
        var next = goal
        if next.rolledOverFromPeriodKey == nil { next.rolledOverFromPeriodKey = goal.periodKey }
        next.periodKey = day
        if next.dueDate != nil { next.dueDate = day.dateInterval()?.start }
        return next
    }

    private static func day(after today: PeriodKey) -> PeriodKey? {
        guard let start = today.dateInterval()?.start,
              let next = Calendar.gregorianLocal.date(byAdding: .day, value: 1, to: start) else { return nil }
        let p = Calendar.gregorianLocal.dateComponents([.year, .month, .day], from: next)
        guard let y = p.year, let m = p.month, let d = p.day else { return nil }
        return PeriodKey(rawValue: String(format: "%04d-%02d-%02d", y, m, d))
    }
}
