import SwiftUI
import DuoPlannerCore

struct TodaySpreadView<Left: View, Right: View>: View {
    var period: PeriodKey
    @ViewBuilder var left: () -> Left
    @ViewBuilder var right: () -> Right
    @Environment(\.displayPosture) private var posture

    var body: some View {
        TwoPageSpreadShell(header: {
            TodayHeaderView(period: period, twoPanes: posture != .folded)
                .modifier(TodayPaneMargins(pane: .first, header: true))
                .accessibilityIdentifier("today-header")
        }, left: {
            left()
                .accessibilityIdentifier("today-first-pane-content")
                .modifier(TodayPaneMargins(pane: .first, header: false))
        }, right: {
            right()
                .accessibilityIdentifier("today-second-pane-content")
                .modifier(TodayPaneMargins(pane: .second, header: false))
        })
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TabPlaceholderView.canvas.ignoresSafeArea())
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
        if period.level == .day, let start = period.dateInterval()?.start {
            date = start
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

private struct TodayPaneMargins: ViewModifier {
    enum Pane { case first, second }
    var pane: Pane
    var header: Bool
    @Environment(\.displayPosture) private var posture

    func body(content: Content) -> some View {
        content
            .padding(.leading, leading)
            .padding(.trailing, trailing)
            .padding(.top, top)
            .padding(.bottom, bottom)
    }

    private var folded: Bool { posture == .folded }

    private var stacked: Bool {
        if case .unfolded(let layout) = posture { return layout.axis == .stacked }
        return false
    }

    private var leading: CGFloat {
        if folded { return 20 }
        if stacked { return 24 }
        return pane == .first ? 24 : 16
    }

    private var trailing: CGFloat {
        if folded { return 20 }
        if stacked { return 24 }
        return pane == .first ? 16 : 24
    }

    private var top: CGFloat {
        if header || folded { return 0 }
        return stacked && pane == .second ? 16 : 0
    }

    private var bottom: CGFloat {
        if header || folded { return 0 }
        return stacked && pane == .first ? 16 : 0
    }
}
