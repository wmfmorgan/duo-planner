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
        switch group(for: item, today: today, range: range, calendar: calendar) {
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
    range: DateInterval,
    calendar: Calendar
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

private func sorted(_ items: [ReminderItem], calendar: Calendar) -> [ReminderItem] {
    items.sorted { lhs, rhs in
        let left = sortKey(lhs, calendar: calendar)
        let right = sortKey(rhs, calendar: calendar)
        if left.day != right.day { return left.day < right.day }
        if left.isAllDay != right.isAllDay { return left.isAllDay && !right.isAllDay }
        if left.moment != right.moment { return left.moment < right.moment }
        let titleOrder = lhs.title.localizedStandardCompare(rhs.title)
        if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
        return lhs.id < rhs.id
    }
}

private func sortKey(_ item: ReminderItem, calendar: Calendar) -> (day: ReminderDay, isAllDay: Bool, moment: Date) {
    switch item.due {
    case .allDay(let day):
        let moment = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
        return (day, true, moment)
    case .timed(let moment):
        let parts = calendar.dateComponents([.year, .month, .day], from: moment)
        let day = ReminderDay(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
        return (day, false, moment)
    }
}
