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
    public static let loadErrorMessage = "Couldn't load this page."
    public static let addGoalErrorMessage = "Couldn't add your goal."
    public static let updateGoalErrorMessage = "Couldn't update your goal."
    public static let updateGoalLinkErrorMessage = "Couldn't update the goal link."
    public static let applyReviewErrorMessage = "Couldn't apply rollover choices."
    public static let rolloverErrorMessage = "Couldn't check rollover."

    public var goals: [Goal] = []
    public var events: [CalendarEventItem] = []
    public var progressByGoal: [UUID: Double] = [:]
    public var childSummaries: [PeriodRollup] = []
    public var cascadeGoals: [Goal] = []
    public var authStatus: CalendarAuthStatus = .notDetermined
    public var draftTitle = ""
    public var lastErrorMessage: String?
    public private(set) var catalog: [Goal] = []
    public private(set) var pendingReviewCount = 0
    public private(set) var lastRolloverCheckedAt: Date?

    private let repository: any GoalRepository
    private let calendar: any CalendarEventProvider
    private let rollover: (any RolloverService)?
    private let now: @Sendable () -> Date
    private var loadGeneration = 0

    public init(
        repository: any GoalRepository,
        calendar: any CalendarEventProvider,
        rollover: (any RolloverService)? = nil,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.repository = repository
        self.calendar = calendar
        self.rollover = rollover
        self.now = now
    }

    public func load(period: PeriodKey) async {
        loadGeneration += 1
        let generation = loadGeneration
        var rolloverError: String?
        if period.level == .day, let rollover {
            do {
                _ = try await rollover.runRollover(today: period)
                lastRolloverCheckedAt = now()
            } catch {
                rolloverError = Self.rolloverErrorMessage
            }
        }
        guard loadGeneration == generation, !Task.isCancelled else { return }
        do {
            let loadedCatalog = try await repository.allGoals()
            let loadedGoals = loadedCatalog.filter { $0.periodKey == period }.sorted(by: GoalCascade.ordered)
            var progress: [UUID: Double] = [:]
            for goal in loadedGoals {
                progress[goal.id] = GoalCascade.progress(for: goal.id, in: loadedCatalog)
            }
            let summaries = period.childPeriods(in: loadedCatalog).map { GoalCascade.rollup(for: $0, in: loadedCatalog) }
            let pinned = GoalCascade.pinnedGoals(for: period, in: loadedCatalog)
            let status = await calendar.authStatus
            var loadedEvents: [CalendarEventItem] = []
            if status.allowsEventRead, let range = period.dateInterval() {
                loadedEvents = CalendarEventItem.displaySorted(
                    try await calendar.events(from: range.start, to: range.end)
                )
            }
            guard loadGeneration == generation, !Task.isCancelled else { return }
            goals = loadedGoals
            catalog = loadedCatalog
            progressByGoal = progress
            childSummaries = summaries
            cascadeGoals = pinned
            authStatus = status
            events = loadedEvents
            pendingReviewCount = period.level == .day
                ? RolloverPlanner.pendingReview(in: loadedCatalog, today: period).count : 0
            lastErrorMessage = rolloverError
        } catch {
            guard loadGeneration == generation, !Task.isCancelled else { return }
            lastErrorMessage = Self.loadErrorMessage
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
            lastErrorMessage = Self.addGoalErrorMessage
        }
    }

    public func toggle(_ goal: Goal, period: PeriodKey) async {
        await setStatus(goal, to: goal.status == .completed ? .active : .completed, period: period)
    }

    public func setStatus(_ goal: Goal, to status: GoalStatus, period: PeriodKey) async {
        var updated = goal
        updated.status = status
        updated.updatedAt = Date()
        do {
            try await repository.save(updated)
            lastErrorMessage = nil
            await load(period: period)
        } catch {
            lastErrorMessage = Self.updateGoalErrorMessage
        }
    }

    public func parentCandidates(for goal: Goal) -> [Goal] {
        GoalCascade.parentCandidates(for: goal, in: catalog)
    }

    public func pin(_ goal: Goal, to parentID: UUID?, period: PeriodKey) async {
        var updated = goal
        updated.parentID = parentID
        updated.updatedAt = Date()
        do {
            try await repository.save(updated)
            lastErrorMessage = nil
            await load(period: period)
        } catch {
            lastErrorMessage = Self.updateGoalLinkErrorMessage
        }
    }

    @discardableResult
    public func applyReview(_ choices: [UUID: RolloverChoice], period: PeriodKey) async -> Bool {
        guard let rollover else {
            lastErrorMessage = Self.applyReviewErrorMessage
            return false
        }
        let generation = loadGeneration
        do {
            try await rollover.applyReview(choices, today: period)
            guard loadGeneration == generation, !Task.isCancelled else { return false } // not confirmed in this generation
            lastErrorMessage = nil
            await load(period: period)
            return true
        } catch {
            lastErrorMessage = Self.applyReviewErrorMessage
            return false
        }
    }

    public func events(on day: PeriodKey) -> [CalendarEventItem] {
        guard let range = day.dateInterval() else { return [] }
        return events.filter { $0.start < range.end && $0.end > range.start }
    }
}

