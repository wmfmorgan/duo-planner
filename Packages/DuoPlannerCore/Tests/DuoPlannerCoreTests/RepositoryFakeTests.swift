import Foundation
import Testing
@testable import DuoPlannerCore

@Test func memoryTaskRepositoryFiltersTodayByDueDateAndLinkedDayGoal() async throws {
    let repo = MemoryTaskRepository()
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let interval = try #require(today.dateInterval())
    let day = Goal(title: "Day", periodKey: today)
    let other = Goal(title: "Yesterday", periodKey: try #require(PeriodKey(rawValue: "2026-04-03")))
    let week = Goal(title: "Week", periodKey: try #require(PeriodKey(rawValue: "2026-W14")))
    await repo.saveGoal(day)
    await repo.saveGoal(other)
    await repo.saveGoal(week)

    try await repo.save(TaskItem(title: "Due today", dueDate: interval.start.addingTimeInterval(3_600)))
    try await repo.save(TaskItem(title: "Due yesterday", dueDate: interval.start.addingTimeInterval(-3_600)))
    try await repo.save(TaskItem(title: "Linked today", goalID: day.id))
    try await repo.save(TaskItem(title: "Linked yesterday", goalID: other.id))
    try await repo.save(TaskItem(title: "Linked week", goalID: week.id))

    let matched = try await repo.tasks(matching: .today, today: today)
    #expect(Set(matched.map(\.title)) == ["Due today", "Linked today"])
    #expect(try await repo.tasks(matching: .today, today: nil).isEmpty)
    #expect(try await repo.tasks(matching: .all, today: nil).count == 5)
}

@Test func memoryTaskRepositorySavesLinksAndDeletes() async throws {
    let repo = MemoryTaskRepository()
    let goal = Goal(title: "Day", periodKey: try #require(PeriodKey(rawValue: "2026-04-04")))
    await repo.saveGoal(goal)
    let task = TaskItem(title: "Standalone", status: .doing)
    try await repo.save(task)
    #expect(try await repo.tasks(matching: .standalone, today: nil).map(\.id) == [task.id])
    #expect(try await repo.tasks(matching: .doing, today: nil).map(\.id) == [task.id])

    try await repo.link(taskID: task.id, to: goal.id)
    #expect(try await repo.tasks(matching: .goalLinked, today: nil).first?.goalID == goal.id)
    try await repo.link(taskID: task.id, to: nil)
    #expect(try await repo.tasks(matching: .standalone, today: nil).map(\.id) == [task.id])

    var done = task
    done.status = .done
    try await repo.save(done)
    #expect(try await repo.tasks(matching: .done, today: nil).map(\.id) == [task.id])
    try await repo.delete(id: task.id)
    #expect(try await repo.tasks(matching: .all, today: nil).isEmpty)
}

@Test func memoryReflectionRepositoryIsAppendOnlyAndNewestFirst() async throws {
    let repo = MemoryReflectionRepository()
    let day = try #require(PeriodKey(rawValue: "2026-04-04"))
    let week = try #require(PeriodKey(rawValue: "2026-W14"))
    let first = Reflection(
        periodKey: day, wins: "First", createdAt: Date(timeIntervalSince1970: 10)
    )
    let second = Reflection(
        periodKey: day, wins: "Second", createdAt: Date(timeIntervalSince1970: 20)
    )
    let weekly = Reflection(
        periodKey: week, wins: "Week", createdAt: Date(timeIntervalSince1970: 15)
    )
    try await repo.append(first)
    try await repo.append(second)
    try await repo.append(weekly)

    var mutated = first
    mutated.wins = "Overwrite"
    await #expect(throws: MemoryReflectionRepository.AppendError.duplicateID) {
        try await repo.append(mutated)
    }

    let all = try await repo.reflections(level: nil, periodKey: nil)
    #expect(all.map(\.wins) == ["Second", "Week", "First"])
    #expect(try await repo.reflections(level: .day, periodKey: day).map(\.wins) == ["Second", "First"])
    #expect(all.last?.wins == "First")
}

@Test func memoryVisionRepositoryFetchesOrCreatesByKind() async throws {
    let repo = MemoryVisionRepository()
    #expect(try await repo.entry(for: .idealSelf) == nil)

    let first = VisionEntry(kind: .idealSelf, success: "Calm")
    try await repo.save(first)
    try await repo.save(VisionEntry(kind: .tenYear, vision: "Teach"))
    try await repo.save(VisionEntry(kind: .idealSelf, success: "Kinder"))

    #expect(try await repo.entry(for: .idealSelf)?.success == "Kinder")
    #expect(try await repo.entry(for: .idealSelf)?.id == first.id)
    #expect(try await repo.entry(for: .tenYear)?.vision == "Teach")
    #expect(try await repo.entry(for: .fiveYear) == nil)
}

private actor MemoryTaskRepository: TaskRepository {
    private var stored: [UUID: TaskItem] = [:]
    private var goals: [UUID: Goal] = [:]

    func saveGoal(_ goal: Goal) {
        goals[goal.id] = goal
    }

    func tasks(matching filter: TaskListFilter, today: PeriodKey?) async throws -> [TaskItem] {
        if filter == .today {
            guard let today, today.level == .day else { return [] }
        }
        return stored.values.filter { matches($0, filter: filter, today: today) }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.title < rhs.title
            }
    }

    func save(_ task: TaskItem) async throws { stored[task.id] = task }

    func delete(id: UUID) async throws { stored.removeValue(forKey: id) }

    func link(taskID: UUID, to goalID: UUID?) async throws {
        stored[taskID]?.goalID = goalID
    }

    private func matches(_ task: TaskItem, filter: TaskListFilter, today: PeriodKey?) -> Bool {
        switch filter {
        case .all: true
        case .standalone: task.goalID == nil
        case .goalLinked: task.goalID != nil
        case .doing: task.status == .doing
        case .done: task.status == .done
        case .today:
            dueOnToday(task.dueDate, today: today) || linkedDayGoal(task.goalID, today: today)
        }
    }

    private func dueOnToday(_ dueDate: Date?, today: PeriodKey?) -> Bool {
        guard let dueDate, let interval = today?.dateInterval() else { return false }
        return dueDate >= interval.start && dueDate < interval.end
    }

    private func linkedDayGoal(_ goalID: UUID?, today: PeriodKey?) -> Bool {
        guard let goalID, let today, let goal = goals[goalID] else { return false }
        return goal.level == .day && goal.periodKey == today
    }
}

private actor MemoryReflectionRepository: ReflectionRepository {
    enum AppendError: Error, Equatable { case duplicateID }
    private var stored: [Reflection] = []

    func append(_ reflection: Reflection) async throws {
        if stored.contains(where: { $0.id == reflection.id }) { throw AppendError.duplicateID }
        stored.append(reflection)
    }

    func reflections(level: TimeframeLevel?, periodKey: PeriodKey?) async throws -> [Reflection] {
        stored.filter { reflection in
            if let level, reflection.level != level { return false }
            if let periodKey, reflection.periodKey != periodKey { return false }
            return true
        }.sorted { $0.createdAt > $1.createdAt }
    }
}

private actor MemoryVisionRepository: VisionRepository {
    private var stored: [VisionKind: VisionEntry] = [:]

    func entry(for kind: VisionKind) async throws -> VisionEntry? { stored[kind] }

    func save(_ entry: VisionEntry) async throws {
        if let existing = stored[entry.kind] {
            var updated = entry
            updated.id = existing.id
            stored[entry.kind] = updated
        } else {
            stored[entry.kind] = entry
        }
    }
}
