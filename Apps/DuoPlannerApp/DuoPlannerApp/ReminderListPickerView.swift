import SwiftUI
import DuoPlannerCore

enum ReminderListPickerPresentation {
    case sheet
    case pushed
}

struct ReminderListPickerView: View {
    var session: SpreadSession
    var period: PeriodKey
    var presentation: ReminderListPickerPresentation
    var router: PlannerRouter?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayPosture) private var posture
    @State private var lists: [ReminderList] = []
    @State private var selected: Set<String> = []
    @State private var authStatus: ReminderAuthStatus = .denied
    @State private var loaded = false

    var body: some View {
        Group {
            if presentation == .sheet {
                NavigationStack { pickerBody }
            } else {
                pickerBody
            }
        }
        .accessibilityIdentifier("reminder-lists-picker")
        .todayMeasured("reminder-lists-picker")
        .task { await prepare() }
    }

    private var pickerBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if posture.isNarrowTwoPane {
                    TodayCopy.text("Reminder Lists")
                        .font(.largeTitle.bold())
                        .foregroundStyle(TodayInk.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("reminder-lists-heading")
                        .todayMeasured("reminder-lists-heading")
                }
                TodayCopy.text("Choose which lists show in Today's Tasks.")
                    .font(.body)
                    .foregroundStyle(TodayInk.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reminder-lists-helper")
                    .todayMeasured("reminder-lists-helper")
                if authStatus == .notDetermined {
                    connectCard
                } else if loaded && lists.isEmpty {
                    emptyState
                } else {
                    listRows
                }
                TodayCopy.text("Your lists stay in Reminders. Duo Planner only reads the lists you choose.")
                    .font(.footnote)
                    .foregroundStyle(TodayInk.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reminder-lists-footer")
                    .todayMeasured("reminder-lists-footer")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(TabPlaceholderView.canvas)
        .navigationTitle(posture.isNarrowTwoPane ? "" : "Reminder Lists")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { finish() }
                    .fontWeight(.semibold)
                    .foregroundStyle(TodayInk.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("reminder-lists-done")
                    .todayMeasured("reminder-lists-done")
            }
        }
    }

    private var connectCard: some View {
        Button {
            Task { await connectThenLoad() }
        } label: {
            TodayCopy.text("Connect Reminders")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reminder-lists-connect")
        .todayMeasured("reminder-lists-connect")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            TodayCopy.text("No lists in Reminders")
                .font(.headline)
                .foregroundStyle(TodayInk.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("reminder-lists-empty-title")
                .todayMeasured("reminder-lists-empty-title")
            TodayCopy.text("Create a list in the Reminders app, then come back here.")
                .font(.body)
                .foregroundStyle(TodayInk.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("reminder-lists-empty-body")
                .todayMeasured("reminder-lists-empty-body")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("reminder-lists-empty")
        .todayMeasured("reminder-lists-empty")
    }

    private var listRows: some View {
        VStack(spacing: 0) {
            ForEach(lists) { list in
                Button { toggle(list.id) } label: {
                    HStack(alignment: .center, spacing: 12) {
                        Circle()
                            .fill(dotColor(list.color))
                            .frame(width: 12, height: 12)
                            .accessibilityHidden(true)
                            .accessibilityIdentifier("reminder-list-dot-\(list.id)")
                            .todayMeasured("reminder-list-dot-\(list.id)")
                        TodayCopy.userText(list.title)
                            .font(.body)
                            .foregroundStyle(TodayInk.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selected.contains(list.id) {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(TodayInk.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected.contains(list.id) ? .isSelected : [])
                .accessibilityIdentifier("reminder-list-row-\(list.id)")
                .todayMeasured("reminder-list-row-\(list.id)")
                if list.id != lists.last?.id {
                    TodayInk.hairline.frame(height: 1).padding(.leading, 40)
                }
            }
        }
        .todayCard()
        .accessibilityIdentifier("reminder-lists-rows")
        .todayMeasured("reminder-lists-rows")
    }

    private func dotColor(_ color: CalendarSRGB?) -> Color {
        guard let color else { return TodayInk.tertiary }
        return Color(red: color.red, green: color.green, blue: color.blue)
    }

    private func toggle(_ id: String) {
        session.toggleReminderListSelection(id)
        selected = Set(session.selectedReminderListIDs)
    }

    private func prepare() async {
        authStatus = await session.reminderAuthStatus()
        selected = Set(session.selectedReminderListIDs)
        if authStatus == .fullAccess {
            lists = await session.availableReminderLists()
        } else {
            lists = []
        }
        loaded = true
    }

    private func connectThenLoad() async {
        await session.connectReminders(period: period)
        await prepare()
    }

    private func finish() {
        Task {
            await session.reloadReminders(period: period)
            if presentation == .sheet {
                router?.dismissSheet()
            } else {
                dismiss()
            }
        }
    }
}
