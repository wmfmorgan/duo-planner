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

    public static func pendingReview(in goals: [Goal], today: PeriodKey) -> [Goal] {
        guard today.level == .day else { return [] }
        return goals.filter {
            $0.level == .day && ($0.status == .toDo || $0.status == .doing)
                && $0.periodKey == today && $0.rolloverReviewDay == today
        }.sorted(by: GoalCascade.ordered)
    }

    public static func plan(goals: [Goal], today: PeriodKey) -> [Goal] {
        var byID: [UUID: Goal] = [:]
        for candidate in candidates(in: goals, today: today) {
            for item in movedWithDayDescendants(candidate, to: today, in: goals) {
                var next = item
                if next.status == .toDo || next.status == .doing {
                    next.rolloverReviewDay = today
                }
                byID[item.id] = next
            }
        }
        return byID.values.sorted(by: GoalCascade.ordered)
    }

    public static func apply(_ choice: RolloverChoice, to goal: Goal, today: PeriodKey) -> Goal {
        var next: Goal
        switch choice {
        case .keepToday: next = moved(goal, to: today)
        case .tomorrow: next = moved(goal, to: day(after: today) ?? today)
        case .cancel:
            next = goal
            next.status = .cancelled
        }
        next.rolloverReviewDay = nil
        return next
    }

    public static func moves(
        for choice: RolloverChoice, goal: Goal, today: PeriodKey, in goals: [Goal]
    ) -> [Goal] {
        switch choice {
        case .cancel: return [apply(.cancel, to: goal, today: today)]
        case .keepToday: return clearingReview(movedWithDayDescendants(goal, to: today, in: goals))
        case .tomorrow:
            return clearingReview(movedWithDayDescendants(goal, to: day(after: today) ?? today, in: goals))
        }
    }

    public static func movedWithDayDescendants(_ goal: Goal, to day: PeriodKey, in goals: [Goal]) -> [Goal] {
        let origin = goal.periodKey
        var result = [moved(goal, to: day)]
        for descendant in GoalCascade.descendants(of: goal.id, in: goals)
        where descendant.level == .day && descendant.periodKey == origin {
            result.append(moved(descendant, to: day))
        }
        return result
    }

    public static func moved(_ goal: Goal, to day: PeriodKey) -> Goal {
        guard goal.level == .day, day.level == .day, goal.periodKey != day else { return goal }
        var next = goal
        if next.rolledOverFromPeriodKey == nil { next.rolledOverFromPeriodKey = goal.periodKey }
        next.periodKey = day
        if next.dueDate != nil { next.dueDate = day.dateInterval()?.start }
        return next
    }

    private static func clearingReview(_ goals: [Goal]) -> [Goal] {
        goals.map { goal in
            var next = goal
            next.rolloverReviewDay = nil
            return next
        }
    }

    private static func day(after today: PeriodKey) -> PeriodKey? {
        guard let start = today.dateInterval()?.start,
              let next = Calendar.gregorianLocal.date(byAdding: .day, value: 1, to: start) else { return nil }
        let p = Calendar.gregorianLocal.dateComponents([.year, .month, .day], from: next)
        guard let y = p.year, let m = p.month, let d = p.day else { return nil }
        return PeriodKey(rawValue: String(format: "%04d-%02d-%02d", y, m, d))
    }
}
