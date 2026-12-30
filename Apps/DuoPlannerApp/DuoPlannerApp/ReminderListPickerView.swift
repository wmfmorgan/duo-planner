import SwiftUI
import UIKit
import DuoPlannerCore

enum ReminderListPickerPresentation { case sheet, pushed }

enum PickerState {
    case connect, denied, failed, empty
    case lists([ReminderList])
}

struct ReminderListPickerView: View {
    var session: SpreadSession
    var period: PeriodKey
    var presentation: ReminderListPickerPresentation
    var router: PlannerRouter?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayPosture) private var posture
    @Environment(\.scenePhase) private var scenePhase
    @State private var pickerState: PickerState?
    @State private var selected: Set<String> = []
    @State private var seededSelection = false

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
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await prepare() } }
        }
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
                }
                copy("Choose which lists show in Today's Tasks.", font: .body, ink: TodayInk.secondary, id: "reminder-lists-helper")
                stateBody
                copy(
                    "Your lists stay in Reminders. Duo Planner only reads the lists you choose.",
                    font: .footnote,
                    ink: TodayInk.secondary,
                    id: "reminder-lists-footer"
                )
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

    @ViewBuilder
    private var stateBody: some View {
        switch pickerState {
        case nil:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 44)
        case .connect:
            stateCard(
                "See today's reminders here",
                "Show reminders from the lists you choose, and check them off here.",
                "Connect Reminders",
                "reminder-lists-connect"
            ) {
                Task {
                    await session.connectReminders(period: period)
                    await prepare()
                }
            }
        case .denied:
            stateCard(
                "Reminders access is off",
                "To see today's reminders, allow access to Reminders in Settings.",
                "Open Settings",
                "reminder-lists-open-settings"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        case .failed:
            stateCard(
                "Couldn't load your lists",
                "Check your connection to Reminders and try again.",
                "Try Again",
                "reminder-lists-try-again"
            ) {
                Task { await prepare() }
            }
        case .empty:
            VStack(alignment: .leading, spacing: 8) {
                copy("No lists in Reminders", font: .headline, ink: TodayInk.primary, id: "reminder-lists-empty-title")
                copy(
                    "Create a list in the Reminders app, then come back here.",
                    font: .body,
                    ink: TodayInk.secondary,
                    id: "reminder-lists-empty-body"
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .lists(let lists):
            listRows(lists)
        }
    }

    private func copy(_ text: String, font: Font, ink: Color, id: String) -> some View {
        TodayCopy.text(text)
            .font(font)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(id)
            .todayMeasured(id)
    }

    private func stateCard(
        _ title: String, _ message: String, _ button: String, _ id: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TodayCopy.text(title)
                .font(.headline)
                .foregroundStyle(TodayInk.primary)
                .fixedSize(horizontal: false, vertical: true)
            TodayCopy.text(message)
                .font(.body)
                .foregroundStyle(TodayInk.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: action) {
                TodayCopy.text(button)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, posture.isNarrowTwoPane ? 4 : 12)
                    .frame(maxWidth: posture.isNarrowTwoPane ? .infinity : nil, minHeight: 44)
            }
            .frame(minWidth: 44, minHeight: 44)
            .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityIdentifier(id)
            .todayMeasured(id)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TodayInk.hairline, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reminder-lists-card")
        .todayMeasured("reminder-lists-card")
    }

    private func listRows(_ lists: [ReminderList]) -> some View {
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
                                .accessibilityIdentifier("reminder-list-check-\(list.id)")
                                .todayMeasured("reminder-list-check-\(list.id)")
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
                    TodayInk.hairline
                        .frame(height: 1)
                        .padding(.leading, 40)
                }
            }
        }
        .todayCard()
    }

    private func dotColor(_ color: CalendarSRGB?) -> Color {
        guard let color else { return TodayInk.tertiary }
        return Color(red: color.red, green: color.green, blue: color.blue)
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func prepare() async {
        if !seededSelection {
            selected = Set(session.selectedReminderListIDs)
            seededSelection = true
        }
        switch await session.reminderAuthStatus() {
        case .notDetermined: pickerState = .connect
        case .denied: pickerState = .denied
        case .fullAccess:
            do {
                let lists = try await session.availableReminderLists()
                pickerState = lists.isEmpty ? .empty : .lists(lists)
            } catch { pickerState = .failed }
        }
    }

    private func finish() {
        if case .lists(let lists) = pickerState {
            session.setSelectedReminderListIDs(lists.map(\.id).filter { selected.contains($0) })
            Task {
                await session.reloadExternal(period: period)
                dismissPicker()
            }
        } else {
            dismissPicker()
        }
    }

    private func dismissPicker() {
        if presentation == .sheet { router?.dismissSheet() } else { dismiss() }
    }
}
