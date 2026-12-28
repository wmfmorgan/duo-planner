import SwiftUI
import DuoPlannerCore

private struct TodayEmbedsInParentScrollKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var todayEmbedsInParentScroll: Bool {
        get { self[TodayEmbedsInParentScrollKey.self] }
        set { self[TodayEmbedsInParentScrollKey.self] = newValue }
    }
}

struct TodaySpreadView<Left: View, Right: View>: View {
    var period: PeriodKey
    @Bindable var router: PlannerRouter
    var session: SpreadSession? = nil
    var now: Date = Date()
    @ViewBuilder var left: () -> Left
    @ViewBuilder var right: () -> Right
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if posture == .folded {
                TodayOnePaneView(period: period, router: router, session: session, now: now) {
                    right()
                } schedule: {
                    left()
                }
            } else if dynamicTypeSize.isAccessibilitySize {
                TwoPageSpreadShell {
                    accessibilityFirstPane
                } right: {
                    right()
                        .modifier(TodayPaneMargins(pane: .second))
                }
            } else {
                TwoPageSpreadShell(header: {
                    TodayHeaderView(period: period, twoPanes: true)
                        .modifier(TodayPaneMargins(pane: .header))
                }, left: {
                    left()
                        .modifier(TodayPaneMargins(pane: .first))
                }, right: {
                    right()
                        .modifier(TodayPaneMargins(pane: .second))
                })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TabPlaceholderView.canvas.ignoresSafeArea())
    }

    private var accessibilityFirstPane: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TodayHeaderView(period: period, twoPanes: true)
                        .modifier(TodayPaneMargins(pane: .header))
                    left()
                        .modifier(TodayPaneMargins(pane: .first))
                }
            }
            .task(id: session?.events.map(\.id) ?? []) { await scrollFirstPaneToNow(proxy) }
        }
        .environment(\.todayEmbedsInParentScroll, true)
    }

    private func scrollFirstPaneToNow(_ proxy: ScrollViewProxy) async {
        guard let session else { return }
        let calendar = Calendar.gregorianLocal
        let day = period.dateInterval(calendar: calendar) ?? DateInterval(start: now, duration: 86_400)
        let range = CalendarTimelineLayout.hourRange(events: session.events, day: day, calendar: calendar)
        guard CalendarTimelineLayout.opensScrolledToNow(
            status: session.authStatus,
            events: session.events,
            now: now,
            range: range
        ) else { return }
        await Task.yield()
        proxy.scrollTo("today-now-line", anchor: .center)
    }
}

struct TodayHeaderView: View {
    var period: PeriodKey
    var twoPanes: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "calendar.day.timeline.left")
                .foregroundStyle(Self.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("Today")
                    .font(twoPanes ? .largeTitle.bold() : .title.bold())
                    .foregroundStyle(Self.titleInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("today-title")
                    .todayMeasured("today-title")
                Text(Self.dateText(period: period))
                    .font(.subheadline)
                    .foregroundStyle(Self.dateInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("today-date")
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }

    static func dateText(
        period: PeriodKey,
        now: Date = Date(),
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let date: Date
        if period.level == .day {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            date = period.dateInterval(calendar: calendar)?.start ?? now
        } else {
            date = now
        }
        var format = Date.FormatStyle()
            .weekday(.wide)
            .month(.abbreviated)
            .day()
        format.locale = locale
        format.timeZone = timeZone
        return date.formatted(format)
    }

    private static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    private static let titleInk = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    private static let dateInk = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
}

struct TodayPaneMargins: ViewModifier {
    enum Pane { case header, first, second }
    var pane: Pane
    @Environment(\.displayPosture) private var posture

    func body(content: Content) -> some View {
        content.padding(insets)
    }

    private var insets: EdgeInsets {
        if posture == .folded {
            return EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
        }
        if case .unfolded(let layout) = posture, layout.axis == .stacked {
            switch pane {
            case .header:
                return EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)
            case .first:
                return EdgeInsets(top: 0, leading: 24, bottom: 16, trailing: 24)
            case .second:
                return EdgeInsets(top: 16, leading: 24, bottom: 0, trailing: 24)
            }
        }
        switch pane {
        case .header, .first:
            return EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 16)
        case .second:
            return EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 24)
        }
    }
}
