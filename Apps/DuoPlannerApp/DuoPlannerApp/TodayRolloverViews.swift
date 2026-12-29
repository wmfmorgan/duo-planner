import SwiftUI
import DuoPlannerCore

private struct TodayOpenRolloverKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> Void)? = nil
}

extension EnvironmentValues {
    var todayOpenRollover: (@MainActor () -> Void)? {
        get { self[TodayOpenRolloverKey.self] }
        set { self[TodayOpenRolloverKey.self] = newValue }
    }
}

enum TodayRolloverCopy {
    static func header(_ count: Int) -> String { count == 0 ? "Rollover" : "Rollover (\(count))" }
    static func summary(_ count: Int) -> String {
        count == 1 ? "1 unfinished goal rolled over" : "\(count) unfinished goals rolled over"
    }
    static func pillHint(_ count: Int) -> String {
        count == 0 ? "Opens Rollover Review." : "\(summary(count)). Opens Rollover Review."
    }
    static func unfinishedTitle(_ count: Int) -> String {
        count == 1 ? "1 Unfinished Day Goal" : "\(count) Unfinished Day Goals"
    }
    static func itemCount(_ count: Int) -> String { count == 1 ? "1 item" : "\(count) items" }
    static func goalCount(_ count: Int) -> String { count == 1 ? "1 goal" : "\(count) goals" }
    static func applyTitle(_ count: Int) -> String { "Apply Rollover Decisions (\(count))" }
    static func lastChecked(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened)
        format.locale = locale; format.timeZone = timeZone
        return "Last checked: Today at \(date.formatted(format))"
    }
    static func fromDay(_ period: PeriodKey, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var format = Date.FormatStyle().weekday(.wide).month(.abbreviated).day()
        format.locale = locale; format.timeZone = timeZone
        return "From \((period.dateInterval()?.start ?? Date()).formatted(format))"
    }
    static func followAnnouncement(choice: RolloverChoice, count: Int) -> String? {
        guard count > 0 else { return nil }
        switch (choice, count) {
        case (.tomorrow, 1): return "1 sub-goal also moves to Tomorrow."
        case (.tomorrow, _): return "\(count) sub-goals also move to Tomorrow."
        case (.keepToday, 1): return "1 sub-goal also stays on today."
        case (.keepToday, _): return "\(count) sub-goals also stay on today."
        case (.cancel, 1): return "1 sub-goal isn't cancelled and stays on today."
        case (.cancel, _): return "\(count) sub-goals aren't cancelled and stay on today."
        }
    }
}

struct TodayRolloverCountLabel: View {
    var count: Int
    @Environment(\.todayOpenRollover) private var openRollover
    var body: some View {
        Button(action: { openRollover?() }) {
            Text(TodayRolloverCopy.header(count)).font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(count > 0 ? TodayRolloverInk.primary : TodayRolloverInk.secondary)
                .padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44)
                .background(count > 0 ? TodayRolloverInk.bannerFill : TodayRolloverInk.quietFill, in: Capsule())
                .overlay(Capsule().stroke(count > 0 ? TodayRolloverInk.bannerBorder : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TodayRolloverCopy.header(count))
        .accessibilityHint(TodayRolloverCopy.pillHint(count))
        .accessibilityIdentifier("today-rollover-count").todayMeasured("today-rollover-count")
    }
}

struct TodayRolloverBanner: View {
    var count: Int
    var onReview: (() -> Void)?
    var body: some View {
        if count > 0 {
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath").foregroundStyle(TodayRolloverInk.secondary)
                        .todayMeasured("today-rollover-banner-glyph").accessibilityHidden(true)
                    Text(TodayRolloverCopy.summary(count)).font(.subheadline).monospacedDigit()
                        .foregroundStyle(TodayRolloverInk.primary).fixedSize(horizontal: false, vertical: true)
                        .todayMeasured("today-rollover-banner-text")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore).accessibilityLabel(TodayRolloverCopy.summary(count))
                .accessibilityAddTraits(.isStaticText).accessibilityIdentifier("today-rollover-banner")
                Button("Review") { onReview?() }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(TodayRolloverInk.accent)
                    .padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(TodayRolloverInk.hairline, lineWidth: 1))
                    .accessibilityHint("Opens Rollover Review.").accessibilityIdentifier("today-rollover-review")
                    .todayMeasured("today-rollover-review")
            }
            .padding(16)
            .background(TodayRolloverInk.bannerFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(TodayRolloverInk.bannerBorder, lineWidth: 1))
            .todayMeasured("today-rollover-banner")
        }
    }
}

enum TodayRolloverInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    static let quietFill = Color(red: 0xEF / 255, green: 0xEC / 255, blue: 0xE5 / 255)
    static let hairline = Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255)
    static let bannerFill = Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255)
    static let bannerBorder = Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255)
}
