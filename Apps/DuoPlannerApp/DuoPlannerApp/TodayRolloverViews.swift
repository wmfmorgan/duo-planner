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
        .modifier(TodayNarrowChromeCap(enabled: capsChrome && !goalsPaneQuiet))
    }

    private var capsChrome: Bool {
        dynamicTypeSize.isAccessibilitySize && posture.isNarrowTwoPane
    }

    private var usesPlainAccessibilityLabel: Bool {
        guard dynamicTypeSize.isAccessibilitySize else { return false }
        if case .unfolded(let layout) = posture {
            return layout.axis == .sideBySide && !posture.isNarrowTwoPane
        }
        return false
    }

    private var quietGoalsLabel: some View {
        ViewThatFits(in: .horizontal) {
            quietGoalsText.dynamicTypeSize(...DynamicTypeSize.accessibility3)
            quietGoalsText.dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
    }

    private var quietGoalsText: some View {
        Text("Rollover")
            .font(.body.weight(.semibold))
            .foregroundStyle(TodayInk.accent)
            .fixedSize()
            .lineLimit(1)
    }

    private var plainAccessibilityLabel: some View {
        Text(TodayRolloverCopy.header(count))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(TodayInk.accent)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var capsuleLabel: some View {
        Text(TodayRolloverCopy.header(count))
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
            .modifier(TodayNarrowChromeCap(enabled: dynamicTypeSize.isAccessibilitySize && posture.isNarrowTwoPane))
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
        Group {
            if posture.isNarrowTwoPane {
                TodayWordWrapText(
                    TodayRolloverCopy.summary(count),
                    font: .subheadline,
                    monospacedDigit: true,
                    identifier: "today-rollover-banner-text"
                )
            } else {
                Text(TodayRolloverCopy.summary(count))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(TodayInk.primary)
                    .fixedSize(horizontal: !wraps, vertical: true)
            }
        }
        .layoutPriority(1)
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

struct TodayWordWrapText: View {
    var text: String
    var font: Font
    var monospacedDigit: Bool = false
    var color: Color = TodayInk.primary
    var identifier: String? = nil
    var header: Bool = false

    init(
        _ text: String,
        font: Font,
        monospacedDigit: Bool = false,
        color: Color = TodayInk.primary,
        identifier: String? = nil,
        header: Bool = false
    ) {
        self.text = text
        self.font = font
        self.monospacedDigit = monospacedDigit
        self.color = color
        self.identifier = identifier
        self.header = header
    }

    var body: some View {
        TodayWordFlow(spacing: 4) {
            ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { _, word in
                Text(String(word))
                    .font(font)
                    .foregroundStyle(color)
                    .fixedSize()
                    .modifier(TodayMonospacedDigit(enabled: monospacedDigit))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
        .modifier(TodayHeaderTrait(enabled: header))
        .accessibilityIdentifier(identifier ?? text)
    }
}

private struct TodayHeaderTrait: ViewModifier {
    var enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.accessibilityAddTraits(.isHeader) } else { content }
    }
}

private struct TodayMonospacedDigit: ViewModifier {
    var enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.monospacedDigit() } else { content }
    }
}

struct TodayWordFlow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(in: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let placed = arrange(in: bounds.width, subviews: subviews)
        for (index, origin) in placed.origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(placed.sizes[index])
            )
        }
    }

    private func arrange(in maxWidth: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint], sizes: [CGSize]) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            width = max(width, x - spacing)
        }
        return (CGSize(width: min(width, maxWidth), height: y + rowHeight), origins, sizes)
    }
}
