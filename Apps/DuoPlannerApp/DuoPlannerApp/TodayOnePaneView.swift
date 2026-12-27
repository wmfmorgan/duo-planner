import SwiftUI
import DuoPlannerCore

struct TodayOnePaneView<Goals: View, Schedule: View>: View {
    var period: PeriodKey
    @Bindable var router: PlannerRouter
    var session: SpreadSession?
    var now: Date
    var calendar: Calendar = .current
    @ViewBuilder var goals: () -> Goals
    @ViewBuilder var schedule: () -> Schedule

    var body: some View {
        VStack(spacing: 0) {
            TodayHeaderView(period: period, twoPanes: false)
                .modifier(TodayPaneMargins(pane: .header))
            Picker("Today", selection: $router.todaySegment) {
                ForEach(TodaySegment.allCases, id: \.self) { segment in
                    Text(segment.title).tag(segment)
                }
            }
            .pickerStyle(.segmented)
            .todayMeasured("today-segment-picker")
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .accessibilityIdentifier("today-segment-picker")
            Group {
                if router.todaySegment == .goalsAndTasks {
                    VStack(alignment: .leading, spacing: 12) {
                        if let event = nextEvent { nextEventStrip(event) }
                        goals()
                    }
                    .modifier(TodayPaneMargins(pane: .first))
                } else {
                    schedule()
                        .modifier(TodayPaneMargins(pane: .second))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TabPlaceholderView.canvas.ignoresSafeArea())
    }

    private var nextEvent: CalendarEventItem? {
        guard let session, let day = period.dateInterval(calendar: calendar) else { return nil }
        return TodayNextEvent.upcoming(
            events: session.events,
            authStatus: session.authStatus,
            now: now,
            day: day
        )
    }

    private func nextEventStrip(_ event: CalendarEventItem) -> some View {
        Button {
            Self.openSchedule(on: router)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(event.bar)
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Next on Apple Calendar (Read-only)")
                        .font(.caption)
                        .foregroundStyle(CalendarInk.secondary)
                    Text(event.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CalendarInk.primary)
                    Text(TodayCalendarTimelinePane.timeText(event, calendar: calendar))
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(CalendarInk.secondary)
                }
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .todayCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.stripAccessibilityLabel(event, calendar: calendar))
        .accessibilityHint("Switches to Schedule")
        .accessibilityIdentifier("today-next-event-strip")
        .todayMeasured("today-next-event-strip")
    }

    static func stripAccessibilityLabel(_ event: CalendarEventItem, calendar: Calendar) -> String {
        "Next on Apple Calendar (Read-only), \(event.title), \(TodayCalendarTimelinePane.timeText(event, calendar: calendar))"
    }

    static func openSchedule(on router: PlannerRouter) {
        router.todaySegment = .schedule
    }
}
