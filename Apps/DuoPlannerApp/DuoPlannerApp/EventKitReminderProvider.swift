import DuoPlannerCore
import EventKit
import Foundation

enum EventKitReminderError: Error {
    case notFound
}

@MainActor
final class EventKitReminderProvider: ReminderProvider {
    private let store: EKEventStore
    private let calendar: Calendar

    init(store: EKEventStore, calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
    }

    var authStatus: ReminderAuthStatus {
        get async { Self.map(EKEventStore.authorizationStatus(for: .reminder)) }
    }

    func requestAccess() async -> ReminderAuthStatus {
        do {
            _ = try await store.requestFullAccessToReminders()
        } catch {
            return await authStatus
        }
        return await authStatus
    }

    func lists() async throws -> [ReminderList] {
        guard await authStatus == .fullAccess else { return [] }
        return store.calendars(for: .reminder).map {
            ReminderList(id: $0.calendarIdentifier, title: $0.title)
        }
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        guard await authStatus == .fullAccess else { return [] }
        guard let range = day.dateInterval(calendar: calendar) else { return [] }
        let calendars = reminderCalendars(listIDs: listIDs)
        guard !calendars.isEmpty else { return [] }
        let endOfDay = range.end.addingTimeInterval(-1)
        let incomplete = store.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: endOfDay,
            calendars: calendars
        )
        let completed = store.predicateForCompletedReminders(
            withCompletionDateStarting: range.start,
            ending: endOfDay,
            calendars: calendars
        )
        let fetched = await fetch(incomplete) + (await fetch(completed))
        var seen: Set<String> = []
        return fetched.compactMap { reminder in
            guard let item = Self.item(from: reminder, calendar: calendar) else { return nil }
            guard seen.insert(item.id).inserted else { return nil }
            return item
        }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        let reminder = store.calendarItems(withExternalIdentifier: id)
            .compactMap { $0 as? EKReminder }
            .first
        guard let reminder else { throw EventKitReminderError.notFound }
        reminder.isCompleted = completed
        try store.save(reminder, commit: true)
    }

    nonisolated static func map(_ status: EKAuthorizationStatus) -> ReminderAuthStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .fullAccess: return .fullAccess
        case .writeOnly, .denied, .restricted: return .denied
        case .authorized: return .fullAccess
        @unknown default: return .denied
        }
    }

    nonisolated static func due(from components: DateComponents?, calendar: Calendar) -> ReminderDue? {
        guard let components,
              let year = components.year,
              let month = components.month,
              let day = components.day
        else { return nil }
        if components.hour == nil {
            return .allDay(ReminderDay(year: year, month: month, day: day))
        }
        var resolved = components.calendar ?? calendar
        if let timeZone = components.timeZone {
            resolved.timeZone = timeZone
        }
        guard let moment = resolved.date(from: components) else { return nil }
        return .timed(moment)
    }

    nonisolated static func item(
        id: String,
        title: String,
        listID: String,
        dueComponents: DateComponents?,
        isCompleted: Bool,
        completionDate: Date?,
        calendar: Calendar
    ) -> ReminderItem? {
        guard !id.isEmpty, let due = due(from: dueComponents, calendar: calendar) else { return nil }
        return ReminderItem(
            id: id,
            title: title,
            listID: listID,
            due: due,
            isCompleted: isCompleted,
            completionDate: completionDate
        )
    }

    private func reminderCalendars(listIDs: [String]) -> [EKCalendar] {
        let allowed = Set(listIDs)
        return store.calendars(for: .reminder).filter { allowed.contains($0.calendarIdentifier) }
    }

    private func fetch(_ predicate: NSPredicate) async -> [EKReminder] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }
    }

    private static func item(from reminder: EKReminder, calendar: Calendar) -> ReminderItem? {
        item(
            id: reminder.calendarItemExternalIdentifier,
            title: reminder.title ?? "",
            listID: reminder.calendar?.calendarIdentifier ?? "",
            dueComponents: reminder.dueDateComponents,
            isCompleted: reminder.isCompleted,
            completionDate: reminder.completionDate,
            calendar: calendar
        )
    }
}
