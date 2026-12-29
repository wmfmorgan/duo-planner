import SwiftUI
import DuoPlannerCore

enum TodayRolloverCopy {
    static func header(_ count: Int) -> String { "Rollover (\(count))" }

    static func summary(_ count: Int) -> String {
        count == 1 ? "1 unfinished goal rolled over" : "\(count) unfinished goals rolled over"
    }
}

struct TodayRolloverCountLabel: View {
    var count: Int

    var body: some View {
        if count > 0 {
            Text(TodayRolloverCopy.header(count))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(TodayRolloverInk.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TodayRolloverCopy.summary(count))
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier("today-rollover-count")
                .todayMeasured("today-rollover-count")
        }
    }
}

struct TodayRolloverBanner: View {
    var count: Int

    var body: some View {
        if count > 0 {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(TodayRolloverInk.secondary)
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("today-rollover-banner-glyph")
                    .todayMeasured("today-rollover-banner-glyph")
                Text(TodayRolloverCopy.summary(count))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(TodayRolloverInk.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .todayMeasured("today-rollover-banner-text")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(TodayRolloverInk.bannerFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(TodayRolloverInk.bannerBorder, lineWidth: 1)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TodayRolloverCopy.summary(count))
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("today-rollover-banner")
            .todayMeasured("today-rollover-banner")
        }
    }
}

enum TodayRolloverInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let bannerFill = Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255)
    static let bannerBorder = Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255)
}
