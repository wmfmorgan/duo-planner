import Foundation

public enum ProgressRollupCalculator: Sendable {
    public static func progress(for goalID: UUID, in goals: [Goal]) -> Double {
        guard let goal = goals.first(where: { $0.id == goalID }) else { return 0 }
        let active = GoalCascade.descendants(of: goalID, in: goals).filter { $0.status != .cancelled }
        if active.isEmpty { return goal.status == .done ? 1 : 0 }
        return Double(active.filter { $0.status == .done }.count) / Double(active.count)
    }

    public static func shouldPromptParentDone(for goalID: UUID, in goals: [Goal]) -> Bool {
        guard let goal = goals.first(where: { $0.id == goalID }),
              goal.status != .done, goal.status != .cancelled else { return false }
        let active = GoalCascade.descendants(of: goalID, in: goals).filter { $0.status != .cancelled }
        return !active.isEmpty && active.allSatisfy { $0.status == .done }
    }
}
