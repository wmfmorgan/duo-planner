import Foundation
import Observation

extension CalendarAuthStatus {
    public var allowsEventRead: Bool { self == .authorized }
}

extension CalendarEventItem {
    public static func displaySorted(_ events: [CalendarEventItem]) -> [CalendarEventItem] {
        events.sorted { lhs, rhs in
            if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            if lhs.title != rhs.title { return lhs.title < rhs.title }
            return lhs.id < rhs.id
        }
    }
}

@MainActor
@Observable
public final class SpreadSession {
    public var goals: [Goal] = []
    public var events: [CalendarEventItem] = []
    public var progressByGoal: [UUID: Double] = [:]
    public var authStatus: CalendarAuthStatus = .notDetermined
    public var draftTitle = ""
    public var lastErrorMessage: String?

    private let repository: any GoalRepository
    private let calendar: any CalendarEventProvider
    private var loadGeneration = 0

    public init(repository: any GoalRepository, calendar: any CalendarEventProvider) {
        self.repository = repository
        self.calendar = calendar
    }

    public func load(period: PeriodKey) async {
        loadGeneration += 1
        let generation = loadGeneration
        do {
            let loadedGoals = try await repository.goals(for: period).sorted(by: GoalCascade.ordered)
            var progress: [UUID: Double] = [:]
            for goal in loadedGoals {
                let descendants = try await repository.descendants(of: goal.id)
                progress[goal.id] = GoalCascade.progress(for: goal.id, in: [goal] + descendants)
            }
            let status = await calendar.authStatus
            var loadedEvents: [CalendarEventItem] = []
            if status.allowsEventRead, let range = period.dateInterval() {
                loadedEvents = CalendarEventItem.displaySorted(
                    try await calendar.events(from: range.start, to: range.end)
                )
            }
            guard loadGeneration == generation, !Task.isCancelled else { return }
            goals = loadedGoals
            progressByGoal = progress
            authStatus = status
            events = loadedEvents
            lastErrorMessage = nil
        } catch {
            guard loadGeneration == generation, !Task.isCancelled else { return }
            lastErrorMessage = error.localizedDescription
        }
    }

    public func connectCalendar(period: PeriodKey) async {
        authStatus = await calendar.requestAccess()
        await load(period: period)
    }

    public func addGoal(period: PeriodKey) async {
        let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        do {
            let sortOrder = (goals.map(\.sortOrder).max() ?? -1) + 1
            try await repository.save(Goal(title: title, periodKey: period, sortOrder: sortOrder))
            draftTitle = ""
            lastErrorMessage = nil
            await load(period: period)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func toggle(_ goal: Goal, period: PeriodKey) async {
        var updated = goal
        updated.status = goal.status == .completed ? .active : .completed
        updated.updatedAt = Date()
        do {
            try await repository.save(updated)
            lastErrorMessage = nil
            await load(period: period)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func events(on day: PeriodKey) -> [CalendarEventItem] {
        guard let range = day.dateInterval() else { return [] }
        return events.filter { $0.start < range.end && $0.end > range.start }
    }
}
