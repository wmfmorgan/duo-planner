import Foundation

public func reminderDayGroups(
    _ items: [ReminderItem],
    day: PeriodKey,
    calendar: Calendar = .gregorianLocal
) -> ReminderDayGroups {
    guard let today = ReminderDay(period: day),
          let range = day.dateInterval(calendar: calendar)
    else { return ReminderDayGroups() }

    var overdue: [ReminderItem] = []
    var dueToday: [ReminderItem] = []
    for item in items {
        guard isVisible(item, today: range) else { continue }
        switch group(for: item, today: today, range: range) {
        case .overdue: overdue.append(item)
        case .dueToday: dueToday.append(item)
        case nil: break
        }
    }
    return ReminderDayGroups(
        overdue: sorted(overdue, calendar: calendar),
        dueToday: sorted(dueToday, calendar: calendar)
    )
}

private enum ReminderDayGroup {
    case overdue, dueToday
}

private func isVisible(_ item: ReminderItem, today: DateInterval) -> Bool {
    guard item.isCompleted else { return true }
    guard let completed = item.completionDate else { return false }
    return completed >= today.start && completed < today.end
}

private func group(
    for item: ReminderItem,
    today: ReminderDay,
    range: DateInterval
) -> ReminderDayGroup? {
    switch item.due {
    case .allDay(let dueDay):
        if dueDay < today { return .overdue }
        if dueDay == today { return .dueToday }
        return nil
    case .timed(let moment):
        if moment < range.start { return .overdue }
        if moment < range.end { return .dueToday }
        return nil
    }
}

private struct ReminderSortKey {
    var day: ReminderDay?
    var isAllDay: Bool
    var moment: Date
    var title: String
    var id: String
}

private func sorted(_ items: [ReminderItem], calendar: Calendar) -> [ReminderItem] {
    items.map { ($0, sortKey($0, calendar: calendar)) }
        .sorted { lhs, rhs in
            switch (lhs.1.day, rhs.1.day) {
            case let (left?, right?) where left != right:
                return left < right
            case (nil, _?):
                return false
            case (_?, nil):
                return true
            default:
                break
            }
            if lhs.1.isAllDay != rhs.1.isAllDay { return lhs.1.isAllDay && !rhs.1.isAllDay }
            if lhs.1.moment != rhs.1.moment { return lhs.1.moment < rhs.1.moment }
            let titleOrder = lhs.1.title.localizedStandardCompare(rhs.1.title)
            if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
            return lhs.1.id < rhs.1.id
        }
        .map(\.0)
}

private func sortKey(_ item: ReminderItem, calendar: Calendar) -> ReminderSortKey {
    switch item.due {
    case .allDay(let day):
        let moment = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))
        return ReminderSortKey(
            day: moment == nil ? nil : day,
            isAllDay: true,
            moment: moment ?? .distantFuture,
            title: item.title,
            id: item.id
        )
    case .timed(let moment):
        let parts = calendar.dateComponents([.year, .month, .day], from: moment)
        let day: ReminderDay?
        if let year = parts.year, let month = parts.month, let value = parts.day {
            day = ReminderDay(year: year, month: month, day: value)
        } else {
            day = nil
        }
        return ReminderSortKey(day: day, isAllDay: false, moment: moment, title: item.title, id: item.id)
    }
}
