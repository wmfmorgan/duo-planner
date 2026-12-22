import DuoPlannerCore
import Foundation
import SwiftData

enum GoalRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
}

private typealias V2GoalRecord = DuoPlannerSchemaV2.GoalRecord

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

    func deleteSubtree(id: UUID) async throws {
        let subtree = GoalCascade.subtree(of: id, in: try all())
        guard !subtree.isEmpty else { return }
        let ids = Set(subtree.map(\.id))
        for task in try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.TaskRecord>())
        where task.goal.map({ ids.contains($0.id) }) == true {
            task.goal = nil
        }
        let stored = try records()
        for goal in subtree.reversed() {
            if let record = stored.first(where: { $0.id == goal.id }) { context.delete(record) }
        }
        try context.save()
    }

    private func records() throws -> [V2GoalRecord] {
        try context.fetch(FetchDescriptor<V2GoalRecord>())
    }

    private func record(id: UUID) throws -> V2GoalRecord? {
        try records().first { $0.id == id }
    }

    private func insertRecord() -> V2GoalRecord {
        let stored = V2GoalRecord()
        context.insert(stored)
        return stored
    }

    private func mapped(_ record: V2GoalRecord) throws -> Goal {
        guard let goal = record.asGoal() else { throw GoalRecordMappingError.invalidRecord }
        return goal
    }
}

extension DuoPlannerSchemaV2.GoalRecord {
    func apply(_ goal: Goal) {
        id = goal.id
        title = goal.title
        levelRaw = goal.level.rawValue
        periodKey = goal.periodKey.rawValue
        statusRaw = goal.status.rawValue
        sortOrder = goal.sortOrder
        updatedAt = goal.updatedAt
        goalDescription = goal.goalDescription
        motivation = goal.motivation
        futureMe = goal.futureMe
        reflectionNote = goal.reflection
        dueDate = goal.dueDate
        domainRaw = goal.parentID == nil ? goal.domain?.rawValue : nil
        tags = goal.tags
        rolledOverFromPeriodKey = goal.rolledOverFromPeriodKey?.rawValue
    }

    func asGoal() -> Goal? {
        guard let level = TimeframeLevel(rawValue: levelRaw),
              let key = PeriodKey(level: level, rawValue: periodKey),
              let status = GoalStatus(rawValue: statusRaw)
        else { return nil }
        return Goal(
            id: id, title: title, level: level, periodKey: key, parentID: parent?.id, status: status,
            goalDescription: goalDescription, motivation: motivation, futureMe: futureMe,
            reflection: reflectionNote, dueDate: dueDate,
            domain: domainRaw.flatMap(LifeDomain.init(rawValue:)), tags: tags, sortOrder: sortOrder,
            rolledOverFromPeriodKey: rolledOverFromPeriodKey.flatMap(PeriodKey.init(rawValue:)),
            updatedAt: updatedAt
        )
    }
}
