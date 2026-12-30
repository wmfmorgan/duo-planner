import DuoPlannerCore
import EventKit
import Foundation

enum EventKitReminderError: Error {
    case notFound
    case accessDenied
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
        _ = try? await store.requestFullAccessToReminders()
        return await authStatus
    }

    func lists() async throws -> [ReminderList] {
        guard await authStatus == .fullAccess else { throw EventKitReminderError.accessDenied }
        return store.calendars(for: .reminder).map {
            ReminderList(
                id: $0.calendarIdentifier,
                title: $0.title,
                color: EventKitCalendarProvider.srgb(from: $0.cgColor)
            )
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
        let incompleteItems = await fetch(incomplete, calendar: calendar)
        let completedItems = await fetch(completed, calendar: calendar)
        let fetched = incompleteItems + completedItems
        var seen: Set<String> = []
        return fetched.filter { seen.insert($0.id).inserted }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw EventKitReminderError.notFound
        }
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

    private func fetch(_ predicate: NSPredicate, calendar: Calendar) async -> [ReminderItem] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: Self.items(from: reminders ?? [], calendar: calendar))
            }
        }
    }

    nonisolated private static func items(from reminders: [EKReminder], calendar: Calendar) -> [ReminderItem] {
        reminders.compactMap { reminder in
            item(
                id: reminder.calendarItemIdentifier,
                title: reminder.title ?? "",
                listID: reminder.calendar?.calendarIdentifier ?? "",
                dueComponents: reminder.dueDateComponents,
                isCompleted: reminder.isCompleted,
                completionDate: reminder.completionDate,
                calendar: calendar
            )
        }
    }
}
