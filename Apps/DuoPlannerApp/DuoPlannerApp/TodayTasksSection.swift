import SwiftUI
import UIKit
import DuoPlannerCore

struct ReminderMeta: Equatable {
    var text: String
    var isTime: Bool
}

struct TodayTasksSection: View {
    var period: PeriodKey
    var session: SpreadSession
    @Environment(\.displayPosture) private var posture
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(PlannerRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var doneHaptic = 0
    @State private var undoHaptic = 0
    @State private var toast: String?
    @State private var toastTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
        }
        .sensoryFeedback(.success, trigger: doneHaptic)
        .sensoryFeedback(.selection, trigger: undoHaptic)
        .overlay(alignment: .bottom) { toastBanner }
        .task(id: toastTick) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            toast = nil
        }
    }

    @ViewBuilder private var content: some View {
        switch session.reminderConnection {
        case .notConnected:
            stateCard("See today's reminders here", "Show reminders from the lists you choose, and check them off here.", "Connect Reminders", "today-connect-reminders") {
                Task { await session.connectReminders(period: period) }
            }
        case .denied:
            stateCard("Reminders access is off", "To see today's reminders, allow access to Reminders in Settings.", "Open Settings", "today-open-reminders-settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        case .needsListChoice:
            stateCard("Choose your lists", "Pick which Reminders lists show up here.", "Choose lists", "today-choose-lists") {
                router.present(.reminderLists)
            }
        case .failed:
            stateCard("Couldn't load today's reminders", "Reminders didn't respond. Try again in a moment.", "Try Again", "today-reminders-try-again") {
                Task { await session.reloadExternal(period: period) }
            }
        case .ready:
            if session.reminderGroups.overdue.isEmpty && session.reminderGroups.dueToday.isEmpty {
                TodayCopy.text("Nothing due today.").font(.body).foregroundStyle(TodayInk.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(narrowTwoPane ? 12 : 16).todayCard()
                    .accessibilityIdentifier("today-tasks-empty").todayMeasured("today-tasks-empty")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    group("OVERDUE", items: session.reminderGroups.overdue, overdue: true)
                    group("DUE TODAY", items: session.reminderGroups.dueToday, overdue: false)
                }
            }
        }
    }

    @ViewBuilder private var header: some View {
        let label = TodayCopy.text("TODAY'S TASKS").font(.caption.weight(.semibold)).tracking(0.7)
            .foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("today-tasks-header").todayMeasured("today-tasks-header")
        if session.reminderConnection == .ready {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { label; listsButton }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 8) { label; Spacer(minLength: 8); listsButton }
                    VStack(alignment: .leading, spacing: 4) { label; listsButton }
                }
            }
        } else {
            label
        }
    }

    private var listsLabel: some View {
        TodayCopy.text("Lists").font(.body).foregroundStyle(TodayInk.accent)
    }

    private var listsButton: some View {
        Button { router.present(.reminderLists) } label: { listsLabel }
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityHint("Chooses which Reminders lists show here.")
        .accessibilityIdentifier("today-tasks-lists")
        .todayMeasured("today-tasks-lists")
    }

    private func stateCard(_ title: String, _ message: String, _ button: String?, _ id: String, action: @escaping () -> Void) -> some View {
        TodayStateCard(title: title, message: message, buttonTitle: button, id: id, cardID: "today-tasks-card", posture: posture, action: action)
    }

    @ViewBuilder private func group(_ title: String, items: [ReminderItem], overdue: Bool) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                TodayCopy.text(title).font(.caption.weight(.semibold)).tracking(0.7).foregroundStyle(TodayInk.secondary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(overdue ? "today-tasks-overdue" : "today-tasks-due-today")
                    .todayMeasured(overdue ? "today-tasks-overdue" : "today-tasks-due-today")
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { TodayInk.hairline.frame(height: 1) }
                        reminderRow(item, overdue: overdue)
                    }
                }
                .padding(.horizontal, narrowTwoPane ? 12 : 16).padding(.vertical, 16).todayCard()
                .accessibilityIdentifier(overdue ? "today-tasks-overdue-card" : "today-tasks-due-today-card")
                .todayMeasured(overdue ? "today-tasks-overdue-card" : "today-tasks-due-today-card")
            }
        }
    }

    private func reminderRow(_ item: ReminderItem, overdue: Bool) -> some View {
        let meta = Self.metadata(item, overdue: overdue)
        let title = HyphenatingTitle(text: item.title, cancelled: false).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("today-reminder-title-\(item.id)").todayMeasured("today-reminder-title-\(item.id)")
        return Group {
            if narrowTwoPane {
                VStack(alignment: .leading, spacing: 6) {
                    title
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 8) { checkButton(item); metaLabel(meta) }
                        VStack(alignment: .leading, spacing: 4) { checkButton(item); metaLabel(meta) }
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    checkButton(item)
                    VStack(alignment: .leading, spacing: 4) { title; metaLabel(meta) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.rowLabel(item, overdue: overdue, metadata: meta?.text))
        .accessibilityIdentifier("today-reminder-row-\(item.id)")
        .todayMeasured("today-reminder-row-\(item.id)")
    }

    private func checkButton(_ item: ReminderItem) -> some View {
        Button { Task { await toggle(item) } } label: {
            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(item.isCompleted ? TodayInk.complete : TodayInk.secondary)
                .frame(width: 22, height: 22).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.isCompleted ? "Mark \(item.title) not complete" : "Mark \(item.title) complete")
        .accessibilityIdentifier("today-reminder-check-\(item.id)")
        .todayMeasured("today-reminder-check-\(item.id)")
    }

    @ViewBuilder private func metaLabel(_ meta: ReminderMeta?) -> some View {
        if let meta {
            Text(meta.text).font(.footnote).foregroundStyle(TodayInk.secondary).monospacedDigit()
                .fixedSize(horizontal: meta.isTime, vertical: true)
        }
    }

    private func toggle(_ item: ReminderItem) async {
        let becomingComplete = !item.isCompleted
        switch await session.toggleReminder(id: item.id) {
        case .written:
            if becomingComplete { doneHaptic += 1 } else { undoHaptic += 1 }
        case .failed:
            showToast(SpreadSession.updateReminderErrorMessage)
        case .ignored:
            break
        }
    }

    @ViewBuilder private var toastBanner: some View {
        if let toast {
            Button { self.toast = nil } label: {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(TodayInk.destructive)
                    TodayCopy.text(toast).font(.subheadline).foregroundStyle(TodayInk.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(TodayInk.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 16)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            .accessibilityIdentifier("today-reminder-toast").todayMeasured("today-reminder-toast")
        }
    }

    private func showToast(_ message: String) {
        toast = message
        toastTick += 1
        AccessibilityNotification.Announcement(message).post()
    }

    static func metadata(_ item: ReminderItem, overdue: Bool, locale: Locale = .current, timeZone: TimeZone = .current) -> ReminderMeta? {
        if item.isCompleted && !overdue { return ReminderMeta(text: "Completed", isTime: false) }
        switch item.due {
        case .allDay(let day):
            guard overdue, let text = formatDate(day, locale: locale, timeZone: timeZone) else { return nil }
            return ReminderMeta(text: text, isTime: false)
        case .timed(let moment):
            if overdue { return ReminderMeta(text: formatDate(moment, locale: locale, timeZone: timeZone), isTime: false) }
            var format = Date.FormatStyle().hour().minute()
            format.locale = locale
            format.timeZone = timeZone
            return ReminderMeta(text: moment.formatted(format), isTime: true)
        }
    }

    static func rowLabel(_ item: ReminderItem, overdue: Bool, metadata: String?) -> String {
        if item.isCompleted { return "\(item.title), reminder, completed" }
        if overdue {
            if let metadata { return "\(item.title), reminder, overdue, due \(metadata)" }
            return "\(item.title), reminder, overdue"
        }
        if let metadata { return "\(item.title), reminder, due today, \(metadata)" }
        return "\(item.title), reminder, due today"
    }

    private static func formatDate(_ day: ReminderDay, locale: Locale, timeZone: TimeZone) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) else { return nil }
        return formatDate(date, locale: locale, timeZone: timeZone)
    }

    private static func formatDate(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        // Weekday-first order is intentional while the app is English-only.
        var format = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        format.locale = locale
        format.timeZone = timeZone
        let full = date.formatted(format)
        var monthDay = Date.FormatStyle().month(.abbreviated).day()
        monthDay.locale = locale
        monthDay.timeZone = timeZone
        let part = date.formatted(monthDay)
        let glued = part.replacingOccurrences(of: " ", with: "\u{00A0}")
        return full.replacingOccurrences(of: part, with: glued)
    }
}
