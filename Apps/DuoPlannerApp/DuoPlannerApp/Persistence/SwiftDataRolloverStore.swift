import DuoPlannerCore
import Foundation
import SwiftData

@MainActor
final class SwiftDataRolloverStore: RolloverStore {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: try mappedGoals(), today: today)
    }

    func applyPeriodMoves(_ goals: [Goal]) async throws {
        let stored = try records()
        for goal in goals {
            stored.first { $0.id == goal.id }?.apply(goal)
        }
        try context.save()
    }

    func goal(id: UUID) async throws -> Goal? {
        try records().first { $0.id == id }.flatMap { $0.asGoal() }
    }

    func allGoals() async throws -> [Goal] {
        try mappedGoals()
    }

    private func records() throws -> [DuoPlannerSchemaV2.GoalRecord] {
        try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.GoalRecord>())
    }

    private func mappedGoals() throws -> [Goal] {
        try records().map { record in
            guard let goal = record.asGoal() else { throw GoalRecordMappingError.invalidRecord }
            return goal
        }.sorted(by: GoalCascade.ordered)
    }
}
