import Foundation
import Observation

public enum ReminderToggleOutcome: Equatable, Sendable {
    case written, ignored, failed
}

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
    public static let updateReminderErrorMessage = "Couldn't update your reminder."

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
    public private(set) var reminderConnection: ReminderConnectionState = .notConnected
    public private(set) var reminderGroups = ReminderDayGroups()

    private let repository: any GoalRepository
    private let calendar: any CalendarEventProvider
    private let rollover: (any RolloverService)?
    private let now: @Sendable () -> Date
    private let reminders: ReminderSource?
    private let dayCalendar: Calendar
    private var loadGeneration = 0
    private var externalGeneration = 0
    private var reminderItems: [ReminderItem] = []
    private var reminderPeriod: PeriodKey?
    private var reminderWrites: Set<String> = []

    public init(
        repository: any GoalRepository,
        calendar: any CalendarEventProvider,
        rollover: (any RolloverService)? = nil,
        now: @escaping @Sendable () -> Date = Date.init,
        reminders: ReminderSource? = nil,
        dayCalendar: Calendar = .gregorianLocal
    ) {
        self.repository = repository
        self.calendar = calendar
        self.rollover = rollover
        self.now = now
        self.reminders = reminders
        self.dayCalendar = dayCalendar
    }

    public func goal(id: UUID) -> Goal? {
        catalog.first(where: { $0.id == id })
    }

    public func load(period: PeriodKey) async {
        loadGeneration += 1
        externalGeneration += 1
        let generation = loadGeneration
        let external = externalGeneration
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
            let (status, loadedEvents) = try await fetchEvents(period: period)
            guard loadGeneration == generation, !Task.isCancelled else { return }
            goals = loadedGoals
            catalog = loadedCatalog
            progressByGoal = progress
            childSummaries = summaries
            cascadeGoals = pinned
            if externalGeneration == external {
                authStatus = status
                events = loadedEvents
            }
            pendingReviewCount = period.level == .day
                ? RolloverPlanner.pendingReview(in: loadedCatalog, today: period).count : 0
            lastErrorMessage = rolloverError
            await loadReminders(period: period, load: generation, external: external)
        } catch {
            guard loadGeneration == generation, !Task.isCancelled else { return }
            lastErrorMessage = Self.loadErrorMessage
        }
    }

    public func reloadExternal(period: PeriodKey) async {
        externalGeneration += 1
        let generation = loadGeneration
        let external = externalGeneration
        do {
            let (status, loadedEvents) = try await fetchEvents(period: period)
            guard loadGeneration == generation, externalGeneration == external, !Task.isCancelled else { return }
            authStatus = status
            events = loadedEvents
            await loadReminders(period: period, load: generation, external: external)
        } catch {
            guard loadGeneration == generation, externalGeneration == external, !Task.isCancelled else { return }
            lastErrorMessage = Self.loadErrorMessage
        }
    }

    private func fetchEvents(period: PeriodKey) async throws -> (CalendarAuthStatus, [CalendarEventItem]) {
        let status = await calendar.authStatus
        var loadedEvents: [CalendarEventItem] = []
        if status.allowsEventRead, let range = period.dateInterval() {
            loadedEvents = CalendarEventItem.displaySorted(
                try await calendar.events(from: range.start, to: range.end)
            )
        }
        return (status, loadedEvents)
    }

    public func connectCalendar(period: PeriodKey) async {
        authStatus = await calendar.requestAccess()
        await load(period: period)
    }

    public func connectReminders(period: PeriodKey) async {
        if let reminders {
            _ = await reminders.provider.requestAccess()
        }
        await load(period: period)
    }

    public func reminderAuthStatus() async -> ReminderAuthStatus {
        guard let reminders else { return .denied }
        return await reminders.provider.authStatus
    }

    public func availableReminderLists() async throws -> [ReminderList] {
        guard let reminders else { throw ReminderSourceError.unavailable }
        return try await reminders.provider.lists()
    }

    public var selectedReminderListIDs: [String] {
        reminders?.lists.selectedIDs ?? []
    }

    public func setSelectedReminderListIDs(_ ids: [String]) {
        reminders?.lists.setSelectedIDs(ids)
    }

    public func toggleReminder(id: String) async -> ReminderToggleOutcome {
        guard let reminders, reminderConnection == .ready,
              !reminderWrites.contains(id),
              let index = reminderItems.firstIndex(where: { $0.id == id })
        else { return .ignored }
        reminderWrites.insert(id)
        defer { reminderWrites.remove(id) }
        let original = reminderItems[index]
        var item = original
        item.isCompleted.toggle()
        item.completionDate = item.isCompleted ? now() : nil
        reminderItems[index] = item
        regroupReminders()
        let gen = loadGeneration
        do {
            try await reminders.provider.setCompleted(id: id, item.isCompleted)
            return .written
        } catch {
            if loadGeneration == gen, let i = reminderItems.firstIndex(where: { $0.id == id }) {
                reminderItems[i] = original
                regroupReminders()
            }
            return .failed
        }
    }

    private func loadReminders(period: PeriodKey, load: Int, external: Int) async {
        guard isCurrent(load: load, external: external) else { return }
        guard period.level == .day else {
            reminderPeriod = nil
            clearReminders(reminderConnection)
            return
        }
        reminderPeriod = period
        guard let reminders else {
            clearReminders(.notConnected)
            return
        }
        let status = await reminders.provider.authStatus
        guard isCurrent(load: load, external: external) else { return }
        switch status {
        case .notDetermined:
            clearReminders(.notConnected)
        case .denied:
            clearReminders(.denied)
        case .fullAccess:
            do {
                let available = try await reminders.provider.lists()
                guard isCurrent(load: load, external: external) else { return }
                let selection = reconcileReminderListSelection(store: reminders.lists, available: available)
                if available.isEmpty, !selection.selectedIDs.isEmpty {
                    clearReminders(.failed)
                    if lastErrorMessage == nil {
                        lastErrorMessage = Self.loadErrorMessage
                    }
                    return
                }
                if selection.needsListChoice {
                    clearReminders(.needsListChoice)
                    return
                }
                let loaded = try await reminders.provider.reminders(listIDs: selection.selectedIDs, on: period)
                guard isCurrent(load: load, external: external) else { return }
                reminderConnection = .ready
                reminderItems = overlayInFlight(loaded)
                regroupReminders()
            } catch {
                guard isCurrent(load: load, external: external) else { return }
                clearReminders(.failed)
                if lastErrorMessage == nil {
                    lastErrorMessage = Self.loadErrorMessage
                }
            }
        }
    }

    private func isCurrent(load: Int, external: Int) -> Bool {
        loadGeneration == load && externalGeneration == external && !Task.isCancelled
    }

    private func clearReminders(_ state: ReminderConnectionState) {
        reminderConnection = state
        reminderItems = []
        reminderGroups = ReminderDayGroups()
    }

    private func overlayInFlight(_ loaded: [ReminderItem]) -> [ReminderItem] {
        guard !reminderWrites.isEmpty else { return loaded }
        var merged = loaded
        for id in reminderWrites {
            guard let local = reminderItems.first(where: { $0.id == id }) else { continue }
            if let index = merged.firstIndex(where: { $0.id == id }) {
                merged[index] = local
            }
        }
        return merged
    }

    private func regroupReminders() {
        guard let reminderPeriod else { return }
        reminderGroups = reminderDayGroups(reminderItems, day: reminderPeriod, calendar: dayCalendar)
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

    @discardableResult public func addTreeGoal(title: String, periodKey: PeriodKey, parentID: UUID? = nil, refreshPeriod: PeriodKey) async -> Goal? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let sortOrder = (catalog.filter { $0.parentID == parentID }.map(\.sortOrder).max() ?? -1) + 1
            let goal = Goal(title: trimmed, periodKey: periodKey, parentID: parentID, sortOrder: sortOrder)
            try await repository.save(goal)
            lastErrorMessage = nil
            await load(period: refreshPeriod)
            return goal
        } catch {
            lastErrorMessage = Self.addGoalErrorMessage
            return nil
        }
    }

    @discardableResult public func saveEditedGoals(_ updated: [Goal], refreshPeriod: PeriodKey) async -> Bool {
        do {
            try await repository.saveAll(updated)
            lastErrorMessage = nil
            await load(period: refreshPeriod)
            return true
        } catch {
            lastErrorMessage = Self.updateGoalErrorMessage
            return false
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

