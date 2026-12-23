import DuoPlannerCore
import Foundation
import SwiftData

enum TaskRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
    case missingGoal
}

private typealias V2TaskRecord = DuoPlannerSchemaV2.TaskRecord
private typealias V2GoalRecord = DuoPlannerSchemaV2.GoalRecord

@MainActor
final class SwiftDataTaskRepository: TaskRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func tasks(matching filter: TaskListFilter, today: PeriodKey?) async throws -> [TaskItem] {
        if filter == .today {
            guard let today, today.level == .day else { return [] }
        }
        var goals: [UUID: V2GoalRecord] = [:]
        if filter == .today {
            for goal in try goalRecords() { goals[goal.id] = goal }
        }
        return try records().map { try mapped($0) }
            .filter { matches($0, filter: filter, today: today, goals: goals) }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.title < rhs.title
            }
    }

    func save(_ task: TaskItem) async throws {
        let goal = try goalRecord(task.goalID)
        let stored = try record(id: task.id) ?? insertRecord()
        stored.apply(task)
        stored.goal = goal
        try context.save()
    }

    func delete(id: UUID) async throws {
        if let stored = try record(id: id) {
            context.delete(stored)
            try context.save()
        }
    }

    func link(taskID: UUID, to goalID: UUID?) async throws {
        guard let stored = try record(id: taskID) else { return }
        stored.goal = try goalRecord(goalID)
        try context.save()
    }

    private func matches(
        _ task: TaskItem, filter: TaskListFilter, today: PeriodKey?, goals: [UUID: V2GoalRecord]
    ) -> Bool {
        switch filter {
        case .all: true
        case .standalone: task.goalID == nil
        case .goalLinked: task.goalID != nil
        case .doing: task.status == .doing
        case .done: task.status == .done
        case .today:
            dueOnToday(task.dueDate, today: today) || linkedDayGoal(task.goalID, today: today, goals: goals)
        }
    }

    private func dueOnToday(_ dueDate: Date?, today: PeriodKey?) -> Bool {
        guard let dueDate, let interval = today?.dateInterval() else { return false }
        return dueDate >= interval.start && dueDate < interval.end
    }

    private func linkedDayGoal(_ goalID: UUID?, today: PeriodKey?, goals: [UUID: V2GoalRecord]) -> Bool {
        guard let goalID, let today, let goal = goals[goalID] else { return false }
        return goal.levelRaw == TimeframeLevel.day.rawValue && goal.periodKey == today.rawValue
    }

    private func records() throws -> [V2TaskRecord] {
        try context.fetch(FetchDescriptor<V2TaskRecord>())
    }

    private func goalRecords() throws -> [V2GoalRecord] {
        try context.fetch(FetchDescriptor<V2GoalRecord>())
    }

    private func record(id: UUID) throws -> V2TaskRecord? {
        try records().first { $0.id == id }
    }

    private func insertRecord() -> V2TaskRecord {
        let stored = V2TaskRecord()
        context.insert(stored)
        return stored
    }

    private func goalRecord(_ id: UUID?) throws -> V2GoalRecord? {
        guard let id else { return nil }
        guard let goal = try goalRecords().first(where: { $0.id == id }) else {
            throw TaskRecordMappingError.missingGoal
        }
        return goal
    }

    private func mapped(_ record: V2TaskRecord) throws -> TaskItem {
        guard let task = record.asTaskItem() else { throw TaskRecordMappingError.invalidRecord }
        return task
    }
}

extension DuoPlannerSchemaV2.TaskRecord {
    func apply(_ task: TaskItem) {
        id = task.id
        title = task.title
        notes = task.notes
        statusRaw = task.status.rawValue
        dueDate = task.dueDate
        tags = task.tags
        sortOrder = task.sortOrder
        updatedAt = task.updatedAt
    }

    func asTaskItem() -> TaskItem? {
        guard let status = GoalStatus(rawValue: statusRaw) else { return nil }
        return TaskItem(
            id: id, title: title, notes: notes, status: status, dueDate: dueDate, tags: tags,
            sortOrder: sortOrder, goalID: goal?.id, updatedAt: updatedAt
        )
    }
}
