import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayCalendarTimelinePane: View {
    var period: PeriodKey
    var session: SpreadSession
    var now: Date = Date()
    var calendar: Calendar = .gregorianLocal
    @Environment(\.todayEmbedsInParentScroll) private var embedsInParentScroll
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane
    @ScaledMetric(relativeTo: .caption) private var hourLabelBand: CGFloat = 16
    @ScaledMetric(relativeTo: .caption2) private var gutterLabelBand: CGFloat = 16


    var body: some View {
        Group {
            switch session.authStatus {
            case .notDetermined:
                card("See today's events here", "Your calendar is read-only here. Nothing in it is changed.", "Connect Calendar", "today-connect-calendar") {
                    Task { await session.connectCalendar(period: period) }
                }
            case .denied, .writeOnly:
                card("Calendar access is off", "To see today's events, allow full access to Calendars in Settings.", "Open Settings", "today-open-settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            case .restricted:
                card("Calendar isn't available", "Calendar access is restricted on this device.", nil, "today-calendar-restricted") {}
            case .authorized:
                timeline
            }
        }
        .frame(maxWidth: .infinity, maxHeight: embedsInParentScroll ? nil : .infinity, alignment: .topLeading)
    }

    private var timeline: some View {
        let day = period.dateInterval(calendar: calendar) ?? DateInterval(start: now, duration: 86_400)
        let range = CalendarTimelineLayout.hourRange(events: session.events, day: day, calendar: calendar)
        let placed = CalendarTimelineLayout.placements(events: session.events, day: day, range: range)
        let allDay = session.events.filter(\.isAllDay)
        let content = VStack(alignment: .leading, spacing: 8) {
            if session.events.isEmpty {
                TodayCopy.text("No events today").font(.footnote).foregroundStyle(CalendarInk.secondary)
                    .accessibilityIdentifier("today-calendar-empty").todayMeasured("today-calendar-empty")
            } else if !allDay.isEmpty { allDayStrip(allDay) }
            hourGrid(range: range, placed: placed)
        }
        .padding(narrowTwoPane ? 8 : 16)
        .todayMeasured("today-calendar-content")
        return Group {
            if embedsInParentScroll {
                content
            } else {
                ScrollViewReader { proxy in
                    ScrollView { content }
                        .scrollIndicators(.hidden)
                        .task(id: session.events.map(\.id)) { await scrollToNow(proxy, range) }
                }
            }
        }
        .todayCard()
        .clipped()
        .accessibilityIdentifier("today-calendar-timeline").todayMeasured("today-calendar-timeline")
    }

    private func allDayStrip(_ events: [CalendarEventItem]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(events) { event in
                    HStack(spacing: 6) {
                        event.bar.frame(width: 4)
                        Text(event.title).font(.caption.weight(.medium)).foregroundStyle(CalendarInk.primary).lineLimit(1)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 6)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CalendarInk.hairline, lineWidth: 1))
                    .accessibilityLabel(Self.accessibilityLabel(event, calendar: calendar))
                    .accessibilityIdentifier("today-all-day-\(event.id)").todayMeasured("today-all-day-\(event.id)")
                }
            }
        }
        .accessibilityIdentifier("today-all-day-strip").todayMeasured("today-all-day-strip")
    }

    private func hourGrid(range: CalendarTimelineLayout.HourRange, placed: [CalendarTimelineLayout.TimedPlacement]) -> some View {
        let hourHeight = CGFloat(CalendarTimelineLayout.hourHeight)
        let labelsAboveLine = narrowTwoPane || dynamicTypeSize.isAccessibilitySize
        let labelBand = narrowTwoPane ? hourLabelBand : gutterLabelBand
        let inset = labelsAboveLine ? labelBand : 0
        let gridHeight = CGFloat(range.hourCount) * hourHeight
        let grown = grownHeights(placed, gridHeight: gridHeight)
        let lastBottom = placed.map { CGFloat($0.y) + (grown[$0.id]?.height ?? CGFloat($0.height)) }.max() ?? 0
        let height = max(gridHeight, lastBottom) + inset
        return HStack(alignment: .top, spacing: narrowTwoPane ? 0 : 8) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(range.startHour..<range.endHour, id: \.self) { hour in
                    Text(Self.hourLabel(hour)).font(.caption2).monospacedDigit().foregroundStyle(CalendarInk.secondary)
                        .lineLimit(1)
                        .todayMeasured(narrowTwoPane ? "today-hour-gutter-\(hour)" : "today-hour-label-\(hour)")
                        .alignmentGuide(.top) { labelsAboveLine ? $0[.bottom] : $0[.top] }
                        .frame(height: hourHeight, alignment: .top)
                }
            }
            .frame(width: narrowTwoPane ? 0 : nil, alignment: .trailing)
            .frame(minWidth: narrowTwoPane ? 0 : 44, alignment: .trailing)
            .padding(.top, narrowTwoPane ? 0 : inset)
            .opacity(narrowTwoPane ? 0 : 1)
            .accessibilityHidden(narrowTwoPane)
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(range.startHour..<range.endHour, id: \.self) { hour in
                            CalendarInk.hairline.frame(height: 1).frame(maxWidth: .infinity, alignment: .top)
                                .todayMeasured("today-hour-gridline-\(hour)")
                                .frame(height: hourHeight, alignment: .top)
                        }
                    }
                    .padding(.top, inset)
                    if narrowTwoPane {
                        ForEach(range.startHour..<range.endHour, id: \.self) { hour in
                            if !labelCovered(hour, range: range, placed: placed, grown: grown, hourHeight: hourHeight, inset: inset) {
                                Text(Self.hourLabel(hour))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(CalendarInk.tertiary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .todayMeasured("today-hour-label-\(hour)")
                                    .padding(.top, CGFloat(hour - range.startHour) * hourHeight + inset - hourLabelBand)
                            }
                        }
                    }
                    if let y = CalendarTimelineLayout.nowOffset(now: now, range: range) {
                        HStack(spacing: 0) {
                            Circle().fill(CalendarInk.accent).frame(width: 6, height: 6)
                            CalendarInk.accent.frame(height: 2)
                        }
                        .id("today-now-line")
                        .accessibilityIdentifier("today-now-line").todayMeasured("today-now-line")
                        .padding(.top, y - 2 + inset)
                        .zIndex(1)
                    }
                    ForEach(placed, id: \.id) { item in
                        if let event = session.events.first(where: { $0.id == item.id }) {
                            eventBlock(event, item, width: proxy.size.width, fit: grown[item.id] ?? BlockFit(height: CGFloat(item.height), titleLines: 2, verticalPadding: 6), inset: inset)
                        }
                    }
                }
            }.frame(height: height)
        }.frame(height: height)
    }

    private func grownHeights(_ placed: [CalendarTimelineLayout.TimedPlacement], gridHeight: CGFloat) -> [String: BlockFit] {
        var result: [String: BlockFit] = [:]
        for item in placed {
            let nextY = placed.filter { $0.column == item.column && $0.y > item.y }.map { CGFloat($0.y) }.min() ?? gridHeight
            let available = max(nextY - CGFloat(item.y) - 2, 0)
            result[item.id] = Self.blockFit(available: available, duration: CGFloat(item.height), typeSize: dynamicTypeSize, narrowTwoPane: narrowTwoPane)
        }
        return result
    }

    private func labelCovered(
        _ hour: Int,
        range: CalendarTimelineLayout.HourRange,
        placed: [CalendarTimelineLayout.TimedPlacement],
        grown: [String: BlockFit],
        hourHeight: CGFloat,
        inset: CGFloat
    ) -> Bool {
        let lineY = CGFloat(hour - range.startHour) * hourHeight + inset
        let bandHeight = narrowTwoPane ? hourLabelBand : gutterLabelBand
        let band = CGRect(x: 0, y: lineY - bandHeight, width: 10_000, height: bandHeight)
        return placed.contains { item in
            let height = grown[item.id]?.height ?? CGFloat(item.height)
            return CGRect(x: 0, y: CGFloat(item.y) + inset, width: 10_000, height: height).intersects(band)
        }
    }

    private func eventBlock(
        _ event: CalendarEventItem,
        _ item: CalendarTimelineLayout.TimedPlacement,
        width: CGFloat,
        fit: BlockFit,
        inset: CGFloat
    ) -> some View {
        let columnWidth = width / CGFloat(max(item.columnCount, 1))
        let showsTitle = fit.titleLines > 0
        let drawnHeight = fit.height
        let maxHeight = fit.height
        return HStack(alignment: .top, spacing: 6) {
            event.bar.frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                eventTime(event)
                    .todayMeasured("today-event-time-\(event.id)")
                if showsTitle {
                    HyphenatingTitle(text: event.title, cancelled: false, textStyle: .caption1, lineLimit: fit.titleLines)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .todayMeasured("today-event-title-\(event.id)")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, fit.verticalPadding)
        .frame(width: max(columnWidth - 4, 0), alignment: .topLeading)
        .frame(minHeight: drawnHeight, maxHeight: maxHeight, alignment: .topLeading)
        .background(event.fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CalendarInk.hairline, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityLabel(event, calendar: calendar))
        .accessibilityIdentifier("today-event-\(event.id)").todayMeasured("today-event-\(event.id)")
        .padding(.leading, CGFloat(item.column) * columnWidth)
        .padding(.top, CGFloat(item.y) + inset)
    }

    static func titleLineHeight(for typeSize: DynamicTypeSize) -> CGFloat {
        UIFont.preferredFont(forTextStyle: .caption1, compatibleWith: traits(typeSize)).lineHeight
    }

    static func blockNeed(lines: Int, typeSize: DynamicTypeSize, narrowTwoPane: Bool, padding: CGFloat = 12) -> CGFloat {
        let timeStyle: UIFont.TextStyle = narrowTwoPane ? .caption1 : .caption2
        let time = UIFont.preferredFont(forTextStyle: timeStyle, compatibleWith: traits(typeSize)).lineHeight
        return padding + time + CGFloat(lines) * titleLineHeight(for: typeSize)
    }

    static func blockFit(available: CGFloat, duration: CGFloat, typeSize: DynamicTypeSize, narrowTwoPane: Bool) -> BlockFit {
        let two = blockNeed(lines: 2, typeSize: typeSize, narrowTwoPane: narrowTwoPane)
        let one = blockNeed(lines: 1, typeSize: typeSize, narrowTwoPane: narrowTwoPane)
        if two <= available { return BlockFit(height: two, titleLines: 2, verticalPadding: 6) }
        if one <= available { return BlockFit(height: one, titleLines: 1, verticalPadding: 6) }
        if one <= available + 4 { return BlockFit(height: available, titleLines: 1, verticalPadding: 4) }
        let timeOnly = blockNeed(lines: 0, typeSize: typeSize, narrowTwoPane: narrowTwoPane)
        return BlockFit(height: min(available, max(duration, timeOnly)), titleLines: 0, verticalPadding: 6)
    }

    private static func traits(_ typeSize: DynamicTypeSize) -> UITraitCollection {
        let category: UIContentSizeCategory = switch typeSize {
        case .xSmall: .extraSmall
        case .small: .small
        case .medium: .medium
        case .large: .large
        case .xLarge: .extraLarge
        case .xxLarge: .extraExtraLarge
        case .xxxLarge: .extraExtraExtraLarge
        case .accessibility1: .accessibilityMedium
        case .accessibility2: .accessibilityLarge
        case .accessibility3: .accessibilityExtraLarge
        case .accessibility4: .accessibilityExtraExtraLarge
        default: .accessibilityExtraExtraExtraLarge
        }
        return UITraitCollection(preferredContentSizeCategory: category)
    }

    @ViewBuilder
    private func eventTime(_ event: CalendarEventItem) -> some View {
        let start = Self.unbrokenTime(event.start, calendar: calendar)
        let end = Self.unbrokenTime(event.end, calendar: calendar)
        let range = Text("\(start) to \(end)")
        Group {
            if narrowTwoPane || dynamicTypeSize.isAccessibilitySize {
                Text(start)
                    .font(narrowTwoPane ? .caption.weight(.semibold) : .caption2)
                    .foregroundStyle(narrowTwoPane ? CalendarInk.primary : CalendarInk.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                ViewThatFits(in: .horizontal) {
                    range.lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(start).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        Text("to")
                        Text(end).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .font(.caption2).monospacedDigit().foregroundStyle(CalendarInk.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(_ title: String, _ message: String, _ button: String?, _ id: String, action: @escaping () -> Void) -> some View {
        Self.card(title, message, button, id, cardID: button == nil ? id : "today-calendar-card", posture: posture, action: action)
    }

    static func card(
        _ title: String, _ message: String, _ button: String?, _ id: String,
        cardID: String, posture: DisplayPosture, action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TodayCopy.styled(title, font: .headline, ink: CalendarInk.primary)
            TodayCopy.styled(message, font: .body, ink: CalendarInk.secondary)
            if let button {
                Button(action: action) {
                    TodayCopy.text(button).font(.body.weight(.semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, posture.isNarrowTwoPane ? 4 : 12)
                        .frame(maxWidth: posture.isNarrowTwoPane ? .infinity : nil, minHeight: 44)
                }
                    .frame(minWidth: 44, minHeight: 44)
                    .background(CalendarInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityIdentifier(id).todayMeasured(id)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CalendarInk.hairline, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(cardID)
        .todayMeasured(cardID)
    }

    private func scrollToNow(_ proxy: ScrollViewProxy, _ range: CalendarTimelineLayout.HourRange) async {
        if posture == .folded && dynamicTypeSize.isAccessibilitySize { return }
        guard CalendarTimelineLayout.opensScrolledToNow(status: session.authStatus, events: session.events, now: now, range: range) else { return }
        await Task.yield()
        proxy.scrollTo("today-now-line", anchor: .center)
    }

    static func accessibilityLabel(_ event: CalendarEventItem, calendar: Calendar) -> String {
        let name = event.calendarName ?? "Calendar"
        if event.isAllDay { return "\(event.title), all day, \(name), read-only Apple Calendar event" }
        return "\(event.title), \(timeText(event, calendar: calendar)), \(name), read-only Apple Calendar event"
    }

    static func timeText(_ event: CalendarEventItem, calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = calendar.locale ?? .current
        style.timeZone = calendar.timeZone
        return "\(event.start.formatted(style)) to \(event.end.formatted(style))"
    }

    static func compactTimeText(_ event: CalendarEventItem, calendar: Calendar) -> String {
        unbrokenTime(event.start, calendar: calendar)
    }

    static func unbrokenTime(_ date: Date, calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = calendar.locale ?? .current
        style.timeZone = calendar.timeZone
        return date.formatted(style)
            .replacingOccurrences(of: " ", with: "\u{00A0}")
            .replacingOccurrences(of: "\u{202F}", with: "\u{00A0}")
    }

    static func hourLabel(_ hour: Int) -> String {
        let h = ((hour % 24) + 24) % 24
        if h == 0 { return "12 AM" }; if h < 12 { return "\(h) AM" }; if h == 12 { return "12 PM" }
        return "\(h - 12) PM"
    }
}

struct BlockFit {
    var height: CGFloat
    var titleLines: Int
    var verticalPadding: CGFloat
}

enum CalendarInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let tertiary = Color(red: 0x6B / 255, green: 0x65 / 255, blue: 0x5F / 255)
    static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    static let hairline = Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255)
}

extension CalendarEventItem {
    var srgb: CalendarSRGB { calendarColor ?? CalendarSRGB(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255) }
    var bar: Color { Color(red: srgb.red, green: srgb.green, blue: srgb.blue) }
    var fill: Color { Color(red: srgb.red * 0.12 + 0.88, green: srgb.green * 0.12 + 0.88, blue: srgb.blue * 0.12 + 0.88) }
}
