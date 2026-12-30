import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayTasksSection: View {
    var period: PeriodKey
    var session: SpreadSession
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var doneHaptic = 0
    @State private var undoHaptic = 0
    @State private var toast: String?
    @State private var toastTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TodayCopy.text("TODAY'S TASKS").font(.caption.weight(.semibold)).tracking(0.7)
                .foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("today-tasks-header").todayMeasured("today-tasks-header")
            content
        }
        .sensoryFeedback(.success, trigger: doneHaptic)
        .sensoryFeedback(.selection, trigger: undoHaptic)
        .overlay(alignment: .bottom) { toastBanner }
        .onChange(of: session.lastErrorMessage) { _, message in
            guard message == SpreadSession.updateReminderErrorMessage else { return }
            showToast(message!)
        }
    }

    @ViewBuilder private var content: some View {
        switch session.reminderConnection {
        case .notConnected:
            stateCard("See today's reminders here", "Show reminders from the lists you choose, and check them off here.", "Connect Reminders", "today-connect-reminders", "today-tasks-connect-title", "today-tasks-connect-body") {
                Task { await session.connectReminders(period: period) }
            }
        case .denied:
            stateCard("Reminders access is off", "To see today's reminders, allow access to Reminders in Settings.", "Open Settings", "today-open-reminders-settings", "today-tasks-denied-title", "today-tasks-denied-body") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        case .needsListChoice:
            stateCard("Choose your lists", "Pick which Reminders lists show up here.", nil, "today-choose-lists", "today-tasks-choose-title", "today-tasks-choose-body") {}
        case .failed:
            stateCard("Couldn't load today's reminders", "Reminders didn't respond. Try again in a moment.", "Try Again", "today-reminders-try-again", "today-tasks-failed-title", "today-tasks-failed-body") {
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

    private func stateCard(_ title: String, _ message: String, _ button: String?, _ buttonID: String, _ titleID: String, _ bodyID: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TodayCopy.styled(title, font: .headline, ink: TodayInk.primary, id: titleID)
            TodayCopy.styled(message, font: .body, ink: TodayInk.secondary, id: bodyID)
            if let button {
                Button(action: action) {
                    TodayCopy.text(button).font(.body.weight(.semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier(buttonID).todayMeasured(buttonID)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).todayCard()
        .accessibilityIdentifier("today-tasks-card").todayMeasured("today-tasks-card")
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
        return HStack(alignment: .top, spacing: 8) {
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
            VStack(alignment: .leading, spacing: 4) {
                HyphenatingTitle(text: item.title, cancelled: false).frame(maxWidth: .infinity, alignment: .leading)
                if let meta {
                    Text(meta).font(.footnote).foregroundStyle(TodayInk.secondary).monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.rowLabel(item, overdue: overdue, metadata: meta))
        .accessibilityIdentifier("today-reminder-row-\(item.id)")
        .todayMeasured("today-reminder-row-\(item.id)")
    }

    private func toggle(_ item: ReminderItem) async {
        let becomingComplete = !item.isCompleted
        await session.toggleReminder(id: item.id)
        guard session.lastErrorMessage != SpreadSession.updateReminderErrorMessage else { return }
        if becomingComplete { doneHaptic += 1 } else { undoHaptic += 1 }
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
        let tick = toastTick
        AccessibilityNotification.Announcement(message).post()
        Task {
            try? await Task.sleep(for: .seconds(4))
            if toastTick == tick { toast = nil }
        }
    }

    static func metadata(_ item: ReminderItem, overdue: Bool, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
        if item.isCompleted && !overdue { return "Completed" }
        switch item.due {
        case .allDay(let day):
            guard overdue else { return nil }
            return formatDate(day, locale: locale, timeZone: timeZone)
        case .timed(let moment):
            if overdue { return formatDate(moment, locale: locale, timeZone: timeZone) }
            var format = Date.FormatStyle().hour().minute()
            format.locale = locale
            format.timeZone = timeZone
            return moment.formatted(format)
        }
    }

    static func rowLabel(_ item: ReminderItem, overdue: Bool, metadata: String?) -> String {
        if item.isCompleted { return "\(item.title), reminder, completed" }
        if overdue { return "\(item.title), reminder, overdue, due \(metadata ?? "")" }
        if let metadata { return "\(item.title), reminder, due today, \(metadata)" }
        return "\(item.title), reminder, due today"
    }

    private static func formatDate(_ day: ReminderDay, locale: Locale, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return formatDate(calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? Date(), locale: locale, timeZone: timeZone)
    }

    private static func formatDate(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        var format = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        format.locale = locale
        format.timeZone = timeZone
        return date.formatted(format)
    }
}
