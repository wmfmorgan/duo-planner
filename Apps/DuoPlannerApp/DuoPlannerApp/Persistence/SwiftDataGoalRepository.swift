import DuoPlannerCore
import Foundation
import SwiftData

enum GoalRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
    case duplicateGoalID(UUID)
}

private typealias V3GoalRecord = DuoPlannerSchemaV3.GoalRecord

@MainActor
final class SwiftDataGoalRepository: GoalRepository {
    private let context: ModelContext
    private let persist: (ModelContext) throws -> Void

    init(context: ModelContext, persist: @escaping (ModelContext) throws -> Void = { try $0.save() }) {
        self.context = context
        self.persist = persist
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

    func save(_ goal: Goal) async throws { try await saveAll([goal]) }

    func saveAll(_ goals: [Goal]) async throws {
        guard !goals.isEmpty else { return }
        var seenInput: Set<UUID> = []
        for goal in goals {
            if !seenInput.insert(goal.id).inserted {
                throw GoalRecordMappingError.duplicateGoalID(goal.id)
            }
        }
        if context.hasChanges {
            // Validation ignores main-context unsaved goals; a later main-context save of the same record wins (accepted).
            let batch = ModelContext(context.container)
            batch.autosaveEnabled = false
            try write(goals, seenInput: seenInput, in: batch)
            try persist(batch)
            return
        }
        do {
            try write(goals, seenInput: seenInput, in: context)
            try persist(context)
        } catch {
            context.rollback()
            throw error
        }
    }

    private func write(_ goals: [Goal], seenInput: Set<UUID>, in context: ModelContext) throws {
        let storedRecords = try context.fetch(FetchDescriptor<V3GoalRecord>())
        let priorByID = Dictionary(
            try storedRecords.map { ($0.id, try mapped($0)) },
            uniquingKeysWith: { existing, _ in existing }
        )
        let snapshot = priorByID.values.filter { !seenInput.contains($0.id) } + goals
        for goal in goals {
            try GoalCascade.validateSave(goal, replacing: priorByID[goal.id], in: snapshot)
        }
        var recordByID = Dictionary(
            storedRecords.map { ($0.id, $0) },
            uniquingKeysWith: { existing, _ in existing }
        )
        for goal in goals {
            var persisted = goal
            if let prior = priorByID[goal.id], goal.periodKey != prior.periodKey {
                persisted.rolloverReviewDay = nil
            }
            let stored = recordByID[goal.id] ?? insertRecord(in: context)
            stored.apply(persisted)
            recordByID[goal.id] = stored
        }
        for goal in goals {
            recordByID[goal.id]?.parent = goal.parentID.flatMap { recordByID[$0] }
        }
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
        for task in try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.TaskRecord>())
        where task.goal.map({ ids.contains($0.id) }) == true {
            task.goal = nil
        }
        let stored = try records()
        for goal in subtree.reversed() {
            if let record = stored.first(where: { $0.id == goal.id }) { context.delete(record) }
        }
        try context.save()
    }

    private func records() throws -> [V3GoalRecord] {
        try context.fetch(FetchDescriptor<V3GoalRecord>())
    }

    private func record(id: UUID) throws -> V3GoalRecord? {
        try records().first { $0.id == id }
    }

    private func insertRecord(in context: ModelContext) -> V3GoalRecord {
        let stored = V3GoalRecord()
        context.insert(stored)
        return stored
    }

    private func mapped(_ record: V3GoalRecord) throws -> Goal {
        guard let goal = record.asGoal() else { throw GoalRecordMappingError.invalidRecord }
        return goal
    }
}

extension DuoPlannerSchemaV3.GoalRecord {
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
        rolloverReviewDay = goal.rolloverReviewDay?.rawValue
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
            rolloverReviewDay: rolloverReviewDay.flatMap(PeriodKey.init(rawValue:)),
            updatedAt: updatedAt
        )
    }
}
