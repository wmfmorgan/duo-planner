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
                    accessibilityRightPane
                }
            } else {
                TwoPageSpreadShell(header: {
                    standardHeader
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

    private var pendingReviewCount: Int { session?.pendingReviewCount ?? 0 }

    private var stacked: Bool {
        if case .unfolded(let layout) = posture { return layout.axis == .stacked }
        return false
    }

    @ViewBuilder private var standardHeader: some View {
        let header = TodayHeaderView(
            period: period,
            router: router,
            twoPanes: true,
            pendingReviewCount: pendingReviewCount,
            spansBothPanes: !stacked
        )
        if stacked {
            header.modifier(TodayPaneMargins(pane: .header))
        } else {
            header
        }
    }

    @ViewBuilder private var accessibilityRightPane: some View {
        if stacked {
            right()
                .modifier(TodayPaneMargins(pane: .second))
        } else {
            ScrollView {
                VStack(alignment: .trailing, spacing: 12) {
                    TodayRolloverCountLabel(count: pendingReviewCount, router: router)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    right()
                }
            }
            .environment(\.todayEmbedsInParentScroll, true)
            .modifier(TodayPaneMargins(pane: .second))
        }
    }

    private var accessibilityFirstPane: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TodayHeaderView(
                        period: period,
                        router: router,
                        twoPanes: true,
                        pendingReviewCount: stacked ? pendingReviewCount : 0,
                        rolloverBelowDate: stacked
                    )
                    .modifier(TodayPaneMargins(pane: .header))
                    left()
                        .modifier(TodayPaneMargins(pane: .first))
                }
            }
            .scrollIndicators(.hidden)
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
    var router: PlannerRouter
    var twoPanes: Bool
    var pendingReviewCount: Int = 0
    var spansBothPanes: Bool = false
    var rolloverBelowDate: Bool = false
    @Environment(\.displayPosture) private var posture
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Group {
            if spansBothPanes, case .unfolded(let layout) = posture, layout.axis == .sideBySide {
                spanningHeader(layout)
            } else if rolloverBelowDate {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow(showsRollover: false)
                    TodayRolloverCountLabel(count: pendingReviewCount, router: router)
                }
            } else {
                titleRow(showsRollover: true)
            }
        }
        .padding(.vertical, 12)
    }

    private func spanningHeader(_ layout: SpreadLayout) -> some View {
        let rtl = layoutDirection == .rightToLeft
        return HStack(alignment: .center, spacing: 0) {
            titleRow(showsRollover: false)
                .padding(.leading, rtl ? 16 : 24)
                .padding(.trailing, rtl ? 24 : 16)
                .frame(width: layout.first.width, alignment: .leading)
            Color.clear.frame(width: layout.gutter.width, height: 0)
            TodayRolloverCountLabel(count: pendingReviewCount, router: router)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, rtl ? 24 : 16)
                .padding(.trailing, rtl ? 16 : 24)
                .frame(width: layout.second.width)
        }
    }

    private func titleRow(showsRollover: Bool) -> some View {
        Group {
            if showsRollover {
                ViewThatFits(in: .horizontal) {
                    titleAndPillRow
                    titleThenPillColumn
                }
            } else {
                titleOnlyRow
            }
        }
    }

    private var titleAndPillRow: some View {
        HStack(alignment: .center, spacing: 12) {
            titleGlyph
            titleText
            TodayRolloverCountLabel(count: pendingReviewCount, router: router)
        }
    }

    private var titleThenPillColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            titleOnlyRow
            TodayRolloverCountLabel(count: pendingReviewCount, router: router)
        }
    }

    private var titleOnlyRow: some View {
        HStack(alignment: .center, spacing: 12) {
            titleGlyph
            titleColumn
        }
    }

    private var titleGlyph: some View {
        Image(systemName: "calendar.day.timeline.left")
            .foregroundStyle(Self.accent)
            .accessibilityHidden(true)
    }

    private var titleColumn: some View {
        titleText
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
    }

    private var titleText: some View {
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
                .todayMeasured("today-date")
        }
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
