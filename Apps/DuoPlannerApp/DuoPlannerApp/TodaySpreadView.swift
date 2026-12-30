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

private struct TodayRequestedTypeSizeKey: EnvironmentKey {
    static let defaultValue: DynamicTypeSize? = nil
}

extension EnvironmentValues {
    var todayRequestedTypeSize: DynamicTypeSize? {
        get { self[TodayRequestedTypeSizeKey.self] }
        set { self[TodayRequestedTypeSizeKey.self] = newValue }
    }
}

private struct TodayNarrowTwoPaneKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var todayNarrowTwoPane: Bool {
        get { self[TodayNarrowTwoPaneKey.self] }
        set { self[TodayNarrowTwoPaneKey.self] = newValue }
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
            } else if posture.isNarrowTwoPane {
                TwoPageSpreadShell {
                    regularNarrowFirstPane
                } right: {
                    regularNarrowRightPane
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
        .environment(\.todayRequestedTypeSize, dynamicTypeSize)
        .environment(\.todayNarrowTwoPane, posture.isNarrowTwoPane)
        .dynamicTypeSize(...(posture.isNarrowTwoPane ? TodayTypeCap.narrowCap : .accessibility5))
    }

    private var pendingReviewCount: Int { session?.pendingReviewCount ?? 0 }

    private var showsRolloverChrome: Bool { session != nil }

    private var stacked: Bool {
        if case .unfolded(let layout) = posture { return layout.axis == .stacked }
        return false
    }

    @ViewBuilder private var standardHeader: some View {
        let header = TodayHeaderView(
            period: period,
            twoPanes: true,
            pendingReviewCount: pendingReviewCount,
            spansBothPanes: !stacked,
            showsRollover: showsRolloverChrome
        )
        if stacked {
            header.modifier(TodayPaneMargins(pane: .header))
        } else {
            header
        }
    }

    @ViewBuilder private var accessibilityRightPane: some View {
        if stacked || !showsRolloverChrome || posture.isNarrowTwoPane {
            right()
                .modifier(TodayPaneMargins(pane: .second))
                .narrowTrailingSystemPadding(posture.isNarrowTwoPane)
        } else {
            ScrollView {
                VStack(alignment: .trailing, spacing: 12) {
                    TodayRolloverCountLabel(count: pendingReviewCount)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    right()
                }
            }
            .environment(\.todayEmbedsInParentScroll, true)
            .modifier(TodayPaneMargins(pane: .second))
            .safeAreaPadding(.top)
        }
    }

    private var regularNarrowFirstPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            TodayHeaderView(
                period: period,
                twoPanes: true,
                pendingReviewCount: 0,
                showsRollover: false
            )
            .modifier(TodayPaneMargins(pane: .header))
            left()
                .modifier(TodayPaneMargins(pane: .first))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var regularNarrowRightPane: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if showsRolloverChrome && pendingReviewCount == 0 {
                TodayRolloverCountLabel(count: pendingReviewCount)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            right()
        }
        .modifier(TodayPaneMargins(pane: .second))
        .narrowTrailingSystemPadding(true)
    }

    private var accessibilityFirstPane: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TodayHeaderView(
                        period: period,
                        twoPanes: true,
                        pendingReviewCount: stacked ? pendingReviewCount : 0,
                        rolloverBelowDate: stacked,
                        showsRollover: stacked && showsRolloverChrome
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
    var twoPanes: Bool
    var pendingReviewCount: Int = 0
    var spansBothPanes: Bool = false
    var rolloverBelowDate: Bool = false
    var showsRollover: Bool = true
    @Environment(\.displayPosture) private var posture
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Group {
            if spansBothPanes, case .unfolded(let layout) = posture, layout.axis == .sideBySide {
                spanningHeader(layout)
            } else if rolloverBelowDate {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow(showsRollover: false)
                    if showsRollover {
                        TodayRolloverCountLabel(count: pendingReviewCount)
                    }
                }
            } else {
                titleRow(showsRollover: showsRollover)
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
            Group {
                if showsRollover {
                    TodayRolloverCountLabel(count: pendingReviewCount)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, rtl ? 24 : 16)
            .padding(.trailing, rtl ? 16 : 24)
            .frame(width: layout.second.width)
        }
    }

    private func titleRow(showsRollover: Bool) -> some View {
        let titles = VStack(alignment: .leading, spacing: 0) {
            TodayCopy.text("Today")
                .font(twoPanes ? .largeTitle.bold() : .title.bold())
                .foregroundStyle(Self.titleInk)
                .fixedSize(horizontal: true, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("today-title")
                .todayMeasured("today-title")
            TodayCopy.text(Self.dateText(period: period))
                .font(.subheadline)
                .foregroundStyle(Self.dateInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("today-date")
                .todayMeasured("today-date")
        }
        let inline = HStack(alignment: .center, spacing: 12) {
            headerGlyph
            titles
            Spacer(minLength: 0)
            if showsRollover { TodayRolloverCountLabel(count: pendingReviewCount) }
        }
        let stacked = VStack(alignment: .leading, spacing: 0) {
            headerGlyph
            titles
        }
        return Group {
            if posture.isNarrowTwoPane {
                ViewThatFits(in: .horizontal) {
                    inline
                    stacked
                }
            } else {
                inline
            }
        }
    }

    private var headerGlyph: some View {
        Image(systemName: "calendar.day.timeline.left")
            .foregroundStyle(Self.accent)
            .frame(minWidth: posture.isNarrowTwoPane ? 44 : nil, minHeight: posture.isNarrowTwoPane ? 44 : nil, alignment: .leading)
            .accessibilityHidden(true)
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

enum TodayTypeCap {
    /// Fit at this cap is asserted by TodayHeaderTests.narrowPaneStaticWordsFitOneHundredFiftyPoints.
    static let narrowCap: DynamicTypeSize = .xxxLarge
}

extension View {
    func narrowTrailingSystemPadding(_ narrow: Bool) -> some View {
        safeAreaPadding(.trailing, narrow ? nil : 0)
    }
}

enum TodayCopy {
    static func text(_ string: String) -> some View {
        Text(unbroken(string)).accessibilityLabel(string)
    }

    static func userText(_ string: String) -> Text {
        Text(string)
    }

    @MainActor
    @ViewBuilder
    static func styled(_ string: String, font: Font, ink: Color, id: String? = nil) -> some View {
        let label = text(string).font(font).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
        if let id { label.accessibilityIdentifier(id).todayMeasured(id) } else { label }
    }

    static func unbroken(_ string: String) -> String {
        var words = string.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        // Keep a trailing "(N)" on the previous word so the count does not wrap alone.
        if words.count >= 2, let last = words.last, last.first == "(", last.last == ")" {
            let count = words.removeLast()
            let stem = words.removeLast()
            words.append(stem + "\u{00A0}" + count)
        }
        return words.map { word in
            word.map(String.init).joined(separator: "\u{2060}")
        }.joined(separator: " ")
    }
}

struct TodayPaneMargins: ViewModifier {
    typealias Pane = TodayPaneSlot
    var pane: Pane
    @Environment(\.displayPosture) private var posture

    func body(content: Content) -> some View {
        content.padding(insets)
    }

    private var insets: EdgeInsets {
        if posture == .folded {
            return EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
        }
        let narrow = (posture.paneWidth(pane) ?? DisplayPosture.narrowPaneWidth) < DisplayPosture.narrowPaneWidth
        let outer: CGFloat = narrow ? 20 : 24
        let gutter: CGFloat = narrow ? 20 : 16
        if case .unfolded(let layout) = posture, layout.axis == .stacked {
            switch pane {
            case .header:
                return EdgeInsets(top: 0, leading: outer, bottom: 0, trailing: outer)
            case .first:
                return EdgeInsets(top: 0, leading: outer, bottom: gutter, trailing: outer)
            case .second:
                return EdgeInsets(top: gutter, leading: outer, bottom: 0, trailing: outer)
            }
        }
        switch pane {
        case .header, .first:
            return EdgeInsets(top: 0, leading: outer, bottom: 0, trailing: gutter)
        case .second:
            return EdgeInsets(top: 0, leading: gutter, bottom: 0, trailing: outer)
        }
    }
}
