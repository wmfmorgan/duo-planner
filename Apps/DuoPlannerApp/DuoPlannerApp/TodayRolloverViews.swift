import SwiftUI
import DuoPlannerCore

extension EnvironmentValues {
    @Entry var todayOpenRollover: (@MainActor @Sendable () -> Void)? = nil
}

struct TodayRolloverCountLabel: View {
    var count: Int
    @Environment(\.todayOpenRollover) private var openRollover

    var body: some View {
        Button {
            openRollover?()
        } label: {
            Text(TodayRolloverCopy.header(count))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(count > 0 ? TodayInk.primary : TodayInk.secondary)
                .padding(.horizontal, 10)
                .frame(minWidth: 44, minHeight: 44)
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
        .contentShape(Rectangle())
        .accessibilityLabel(TodayRolloverCopy.header(count))
        .accessibilityHint(TodayRolloverCopy.pillHint(count))
        .accessibilityIdentifier("today-rollover-count")
        .todayMeasured("today-rollover-count")
    }
}

struct TodayRolloverBanner: View {
    var count: Int
    @Environment(\.todayOpenRollover) private var openRollover

    var body: some View {
        if count > 0 {
            ViewThatFits(in: .horizontal) {
                bannerRow
                bannerStack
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
            bannerText
            Spacer(minLength: 8)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            .accessibilityLabel(TodayRolloverCopy.summary(count))
            .todayMeasured("today-rollover-banner-text")
    }

    private var reviewButton: some View {
        Button("Review") {
            openRollover?()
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
        .accessibilityHint(TodayRolloverCopy.reviewHint)
        .accessibilityIdentifier("today-rollover-review")
        .todayMeasured("today-rollover-review")
    }
}
