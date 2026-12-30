import SwiftUI
import UIKit
import DuoPlannerCore

enum ReminderListPickerPresentation { case sheet, pushed }

enum PickerState {
    case connect, denied, failed, empty
    case lists([ReminderList])
}

struct ReminderListPickerView: View {
    var presentation: ReminderListPickerPresentation
    var router: PlannerRouter?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayPosture) private var posture
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: ReminderListPickerModel

    init(
        session: SpreadSession,
        period: PeriodKey,
        presentation: ReminderListPickerPresentation,
        router: PlannerRouter? = nil
    ) {
        self.presentation = presentation
        self.router = router
        _model = State(initialValue: ReminderListPickerModel(session: session, period: period))
    }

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
        .task { await model.prepare() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.prepare() } }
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
                if showsHelper {
                    TodayCopy.styled("Choose which lists show in Today's Tasks.", font: .body, ink: TodayInk.secondary, id: "reminder-lists-helper")
                }
                stateBody
                TodayCopy.styled(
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
            if presentation == .sheet {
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
        .onDisappear {
            if presentation == .pushed { Task { await model.finish() } }
        }
    }

    private var showsHelper: Bool {
        switch model.pickerState {
        case .denied, .failed: false
        default: true
        }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch model.pickerState {
        case nil:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 44)
        case .connect:
            TodayStateCard(
                title: "See today's reminders here",
                message: "Show reminders from the lists you choose, and check them off here.",
                buttonTitle: "Connect Reminders",
                id: "reminder-lists-connect",
                cardID: "reminder-lists-card",
                posture: posture
            ) {
                Task { await model.connect() }
            }
        case .denied:
            TodayStateCard(
                title: "Reminders access is off",
                message: "To see today's reminders, allow access to Reminders in Settings.",
                buttonTitle: "Open Settings",
                id: "reminder-lists-open-settings",
                cardID: "reminder-lists-card",
                posture: posture
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        case .failed:
            TodayStateCard(
                title: "Couldn't load your lists",
                message: "Reminders didn't respond. Try again in a moment.",
                buttonTitle: "Try Again",
                id: "reminder-lists-try-again",
                cardID: "reminder-lists-card",
                posture: posture
            ) {
                Task { await model.prepare() }
            }
        case .empty:
            VStack(alignment: .leading, spacing: 8) {
                TodayCopy.styled("No lists in Reminders", font: .headline, ink: TodayInk.primary, id: "reminder-lists-empty-title")
                TodayCopy.styled(
                    "Create a list in the Reminders app, then come back here.",
                    font: .body,
                    ink: TodayInk.secondary,
                    id: "reminder-lists-empty-body"
                )
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .todayCard()
            .accessibilityIdentifier("reminder-lists-empty-card")
            .todayMeasured("reminder-lists-empty-card")
        case .lists(let lists):
            listRows(lists)
        }
    }

    private func listRows(_ lists: [ReminderList]) -> some View {
        VStack(spacing: 0) {
            ForEach(lists) { list in
                Button { model.toggle(list.id) } label: {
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
                        if model.selected.contains(list.id) {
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
                .accessibilityAddTraits(model.selected.contains(list.id) ? .isSelected : [])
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

    private func finish() {
        Task {
            await model.finish()
            if presentation == .sheet { router?.dismissSheet() } else { dismiss() }
        }
    }
}
