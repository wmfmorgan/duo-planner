import SwiftUI
import DuoPlannerCore

struct TodayRolloverCountLabel: View {
    var count: Int
    var style: Style = .capsule

    enum Style {
        case capsule, plain, quiet
        var minWidth: CGFloat? { self == .capsule ? 44 : nil }
        var alignment: Alignment {
            switch self {
            case .quiet: .leading
            case .plain: .trailing
            case .capsule: .center
            }
        }
    }
    @Environment(PlannerRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayPosture) private var posture
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane

    var body: some View {
        Button {
            router.present(.rolloverReview)
        } label: {
            switch resolvedStyle {
            case .quiet: quietGoalsLabel
            case .plain: plainAccessibilityLabel
            case .capsule: capsuleLabel
            }
        }
        .buttonStyle(.plain)
        .frame(
            minWidth: resolvedStyle.minWidth,
            minHeight: 44,
            alignment: resolvedStyle.alignment
        )
        .contentShape(Rectangle())
        .accessibilityLabel(TodayRolloverCopy.header(count))
        .accessibilityHint(TodayRolloverCopy.pillHint(count))
        .accessibilityIdentifier("today-rollover-count")
        .todayMeasured("today-rollover-count")
    }

    private var resolvedStyle: Style {
        if style == .quiet { return .quiet }
        guard dynamicTypeSize.isAccessibilitySize else { return style }
        if case .unfolded(let layout) = posture, layout.axis == .sideBySide, !narrowTwoPane {
            return .plain
        }
        return style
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
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane

    var body: some View {
        if count > 0 {
            Group {
                if narrowTwoPane || dynamicTypeSize.isAccessibilitySize {
                    bannerAccessibility
                } else {
                    ViewThatFits(in: .horizontal) {
                        bannerRow
                        bannerReviewBelow
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(narrowTwoPane ? 8 : 16)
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
            .fixedSize(horizontal: !wraps && !narrowTwoPane, vertical: true)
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
