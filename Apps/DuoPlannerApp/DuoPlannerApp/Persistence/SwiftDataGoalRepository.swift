import DuoPlannerCore
import Foundation
import SwiftData

enum GoalRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
}

@MainActor
final class SwiftDataGoalRepository: GoalRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func goals(for periodKey: PeriodKey) async throws -> [Goal] {
        try all().filter { $0.periodKey == periodKey }
    }

    func allGoals() async throws -> [Goal] {
        try all()
    }

    func goal(id: UUID) async throws -> Goal? {
        try record(id: id).flatMap { try mapped($0) }
    }

    func children(of id: UUID) throws -> [Goal] {
        GoalCascade.children(of: id, in: try all())
    }

    func descendants(of id: UUID) async throws -> [Goal] {
        GoalCascade.descendants(of: id, in: try all())
    }

    func ancestors(of id: UUID) async throws -> [Goal] {
        GoalCascade.ancestors(of: id, in: try all())
    }

    func all() throws -> [Goal] {
        try records().map { try mapped($0) }.sorted(by: GoalCascade.ordered)
    }

    func save(_ goal: Goal) async throws {
        let storedRecords = try records()
        var snapshot = try storedRecords.map { try mapped($0) }.filter { $0.id != goal.id }
        snapshot.append(goal)
        try GoalCascade.validate(goal, in: snapshot)
        for child in snapshot where child.parentID == goal.id {
            try GoalCascade.validate(child, in: snapshot)
        }
        let stored = storedRecords.first { $0.id == goal.id } ?? insertRecord()
        stored.apply(goal)
        stored.parent = goal.parentID.flatMap { parentID in storedRecords.first { $0.id == parentID } }
        try context.save()
    }

    func delete(id: UUID) async throws {
        if let stored = try record(id: id) {
            context.delete(stored)
            try context.save()
        }
    }

    private func records() throws -> [GoalRecord] {
        try context.fetch(FetchDescriptor<GoalRecord>())
    }

    private func record(id: UUID) throws -> GoalRecord? {
        try records().first { $0.id == id }
    }

    private func insertRecord() -> GoalRecord {
        let stored = GoalRecord()
        context.insert(stored)
        return stored
    }

    private func mapped(_ record: GoalRecord) throws -> Goal {
        guard let goal = record.asGoal() else { throw GoalRecordMappingError.invalidRecord }
        return goal
    }
}

private extension GoalRecord {
    func apply(_ goal: Goal) {
        id = goal.id
        title = goal.title
        levelRaw = goal.level.rawValue
        periodKey = goal.periodKey.rawValue
        statusRaw = goal.status.rawValue
        sortOrder = goal.sortOrder
        updatedAt = goal.updatedAt
    }

    func asGoal() -> Goal? {
        guard let level = TimeframeLevel(rawValue: levelRaw),
              let key = PeriodKey(level: level, rawValue: periodKey),
              let status = GoalStatus(rawValue: statusRaw)
        else { return nil }
        return Goal(
            id: id,
            title: title,
            level: level,
            periodKey: key,
            parentID: parent?.id,
            status: status,
            sortOrder: sortOrder,
            updatedAt: updatedAt
        )
    }
}
