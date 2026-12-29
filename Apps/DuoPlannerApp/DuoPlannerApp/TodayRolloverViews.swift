import SwiftUI
import DuoPlannerCore

struct TodayRolloverCountLabel: View {
    var count: Int
    var goalsPaneQuiet: Bool = false
    @Environment(PlannerRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayPosture) private var posture

    var body: some View {
        Button {
            router.present(.rolloverReview)
        } label: {
            if goalsPaneQuiet {
                quietGoalsLabel
            } else if usesPlainAccessibilityLabel {
                plainAccessibilityLabel
            } else {
                capsuleLabel
            }
        }
        .buttonStyle(.plain)
        .frame(
            minWidth: usesPlainAccessibilityLabel || goalsPaneQuiet ? nil : 44,
            minHeight: 44,
            alignment: goalsPaneQuiet ? .leading : (usesPlainAccessibilityLabel ? .trailing : .center)
        )
        .contentShape(Rectangle())
        .accessibilityLabel(TodayRolloverCopy.header(count))
        .accessibilityHint(TodayRolloverCopy.pillHint(count))
        .accessibilityIdentifier("today-rollover-count")
        .todayMeasured("today-rollover-count")
    }

    private var usesPlainAccessibilityLabel: Bool {
        guard dynamicTypeSize.isAccessibilitySize else { return false }
        if case .unfolded(let layout) = posture {
            return layout.axis == .sideBySide && !posture.isNarrowTwoPane
        }
        return false
    }

    private var quietGoalsLabel: some View {
        TodayCopy.text("Rollover")
            .font(.body.weight(.semibold))
            .foregroundStyle(TodayInk.accent)
            .fixedSize()
            .lineLimit(1)
    }

    private var plainAccessibilityLabel: some View {
        TodayCopy.text(TodayRolloverCopy.header(count))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(TodayInk.accent)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var capsuleLabel: some View {
        TodayCopy.text(TodayRolloverCopy.header(count))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(count > 0 ? TodayInk.primary : TodayInk.secondary)
            .fixedSize()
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
}

struct TodayRolloverBanner: View {
    var count: Int
    @Environment(PlannerRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayPosture) private var posture

    var body: some View {
        if count > 0 {
            Group {
                if posture.isNarrowTwoPane || dynamicTypeSize.isAccessibilitySize {
                    bannerAccessibility
                } else {
                    ViewThatFits(in: .horizontal) {
                        bannerRow
                        bannerReviewBelow
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(posture.isNarrowTwoPane ? 8 : 16)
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
            bannerText(wraps: false)
            Spacer(minLength: 8)
            reviewButton
        }
    }

    private var bannerReviewBelow: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                bannerGlyph
                bannerText(wraps: true)
            }
            reviewButton
        }
    }

    private var bannerAccessibility: some View {
        VStack(alignment: .leading, spacing: 8) {
            bannerGlyph
            bannerText(wraps: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            reviewButton
        }
    }

    private var bannerGlyph: some View {
        Image(systemName: "clock.arrow.circlepath")
            .foregroundStyle(TodayInk.secondary)
            .todayMeasured("today-rollover-banner-glyph")
            .accessibilityHidden(true)
    }

    private func bannerText(wraps: Bool) -> some View {
        TodayCopy.text(TodayRolloverCopy.summary(count))
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(TodayInk.primary)
            .fixedSize(horizontal: !wraps && !posture.isNarrowTwoPane, vertical: true)
            .layoutPriority(1)
            .accessibilityIdentifier("today-rollover-banner-text")
            .todayMeasured("today-rollover-banner-text")
    }

    private var reviewButton: some View {
        Button {
            router.present(.rolloverReview)
        } label: {
            TodayCopy.text("Review")
        }
        .accessibilityLabel("Review")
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
