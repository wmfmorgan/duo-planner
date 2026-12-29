import SwiftUI
import DuoPlannerCore

struct TodayRolloverCountLabel: View {
    var count: Int

    var body: some View {
        if count > 0 {
            Text(TodayRolloverCopy.header(count))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(TodayInk.secondary)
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
                    .foregroundStyle(TodayInk.secondary)
                    .todayMeasured("today-rollover-banner-glyph")
                    .accessibilityHidden(true)
                Text(TodayRolloverCopy.summary(count))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(TodayInk.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .todayMeasured("today-rollover-banner-text")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(TodayInk.bannerFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(TodayInk.bannerBorder, lineWidth: 1)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TodayRolloverCopy.summary(count))
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("today-rollover-banner")
            .todayMeasured("today-rollover-banner")
        }
    }
}
