import SwiftUI
import DuoPlannerCore

struct TodayRolloverCountLabel: View {
    var count: Int
    var router: PlannerRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button {
            router.present(.rolloverReview)
        } label: {
            Text(TodayRolloverCopy.header(count))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(count > 0 ? TodayInk.primary : TodayInk.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(
                    horizontal: !dynamicTypeSize.isAccessibilitySize,
                    vertical: true
                )
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    count > 0 ? TodayInk.bannerFill : TodayInk.quietFill,
                    in: Capsule()
                )
                .overlay {
                    Capsule()
                        .stroke(
                            count > 0 ? TodayInk.bannerBorder : Color.clear,
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
        .background {
            Color.clear
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(TodayRolloverCopy.header(count))
        .accessibilityHint(TodayRolloverCopy.pillHint(count))
        .accessibilityIdentifier("today-rollover-count")
        .todayMeasured("today-rollover-count")
    }
}

struct TodayRolloverBanner: View {
    var count: Int
    var router: PlannerRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if count > 0 {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    bannerStack
                } else {
                    bannerRow
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                TodayInk.bannerFill,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(TodayInk.bannerBorder, lineWidth: 1)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("today-rollover-banner")
            .todayMeasured("today-rollover-banner")
        }
    }

    private var bannerRow: some View {
        HStack(alignment: .center, spacing: 8) {
            bannerGlyph
            Text(TodayRolloverCopy.summary(count))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(TodayInk.primary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityLabel(TodayRolloverCopy.summary(count))
                .todayMeasured("today-rollover-banner-text")
            reviewButton
        }
    }

    private var bannerStack: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                bannerGlyph
                bannerText
            }
            reviewButton
        }
    }

    private var bannerGlyph: some View {
        Image(systemName: "clock.arrow.circlepath")
            .foregroundStyle(TodayInk.secondary)
            .todayMeasured("today-rollover-banner-glyph")
            .accessibilityHidden(true)
    }

    private var bannerText: some View {
        Text(TodayRolloverCopy.summary(count))
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(TodayInk.primary)
            .fixedSize(horizontal: false, vertical: true)
            .layoutPriority(1)
            .accessibilityLabel(TodayRolloverCopy.summary(count))
            .todayMeasured("today-rollover-banner-text")
    }

    private var reviewButton: some View {
        Button("Review") {
            router.present(.rolloverReview)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(TodayInk.accent)
        .padding(.horizontal, 10)
        .frame(minWidth: 44, minHeight: 44)
        .background(
            Color.white,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(TodayInk.hairline, lineWidth: 1)
        )
        .fixedSize()
        .accessibilityHint(TodayRolloverCopy.reviewHint)
        .accessibilityIdentifier("today-rollover-review")
        .todayMeasured("today-rollover-review")
    }
}
