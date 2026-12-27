import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayCalendarTimelinePane: View {
    var period: PeriodKey
    var session: SpreadSession
    var now: Date = Date()
    var calendar: Calendar = .gregorianLocal
    @State private var didScroll = false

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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottom) {
            if let message = session.lastErrorMessage {
                Text(message).font(.caption).foregroundStyle(CalendarInk.secondary).accessibilityIdentifier("today-calendar-error")
            }
        }
    }

    private var timeline: some View {
        let day = period.dateInterval(calendar: calendar) ?? DateInterval(start: now, duration: 86_400)
        let range = CalendarTimelineLayout.hourRange(events: session.events, day: day, calendar: calendar)
        let placed = CalendarTimelineLayout.placements(events: session.events, day: day, range: range)
        let allDay = session.events.filter(\.isAllDay)
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if session.events.isEmpty {
                        Text("No events today").font(.footnote).foregroundStyle(CalendarInk.secondary)
                            .accessibilityIdentifier("today-calendar-empty").calendarMeasured("today-calendar-empty")
                    } else if !allDay.isEmpty { allDayStrip(allDay) }
                    hourGrid(range: range, placed: placed)
                }
            }
            .onAppear { scrollIfNeeded(proxy, range) }
        }
        .accessibilityIdentifier("today-calendar-timeline").calendarMeasured("today-calendar-timeline")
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
                    .accessibilityIdentifier("today-all-day-\(event.id)").calendarMeasured("today-all-day-\(event.id)")
                }
            }
        }
        .accessibilityIdentifier("today-all-day-strip").calendarMeasured("today-all-day-strip")
    }

    private func hourGrid(range: CalendarTimelineLayout.HourRange, placed: [CalendarTimelineLayout.TimedPlacement]) -> some View {
        let height = CGFloat(range.hourCount) * 56
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(range.startHour..<range.endHour, id: \.self) { hour in
                    Text(Self.hourLabel(hour)).font(.caption2).monospacedDigit().foregroundStyle(CalendarInk.secondary)
                        .frame(height: 56, alignment: .top)
                }
            }.frame(width: 44)
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(range.startHour..<range.endHour, id: \.self) { _ in
                            CalendarInk.hairline.frame(height: 1).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        }
                    }
                    if let y = CalendarTimelineLayout.nowOffset(now: now, range: range) {
                        CalendarInk.accent.frame(height: 2).offset(y: y).id("today-now-line")
                            .accessibilityIdentifier("today-now-line").calendarMeasured("today-now-line")
                    }
                    ForEach(placed, id: \.id) { item in
                        if let event = session.events.first(where: { $0.id == item.id }) {
                            eventBlock(event, item, width: proxy.size.width)
                        }
                    }
                }
            }.frame(height: height)
        }.frame(height: height)
    }

    private func eventBlock(_ event: CalendarEventItem, _ item: CalendarTimelineLayout.TimedPlacement, width: CGFloat) -> some View {
        let columnWidth = width / CGFloat(max(item.columnCount, 1))
        return HStack(alignment: .top, spacing: 6) {
            event.bar.frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).font(.caption.weight(.medium)).foregroundStyle(CalendarInk.primary).lineLimit(2)
                Text(Self.timeText(event, calendar: calendar)).font(.caption2).monospacedDigit().foregroundStyle(CalendarInk.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(6)
        .frame(width: max(columnWidth - 4, 0), height: max(CGFloat(item.height) - 2, 18), alignment: .topLeading)
        .background(event.fill)
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CalendarInk.hairline, lineWidth: 1))
        .offset(x: CGFloat(item.column) * columnWidth, y: CGFloat(item.y))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityLabel(event, calendar: calendar))
        .accessibilityIdentifier("today-event-\(event.id)").calendarMeasured("today-event-\(event.id)")
    }

    private func card(_ title: String, _ message: String, _ button: String?, _ id: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(CalendarInk.primary)
            Text(message).font(.body).foregroundStyle(CalendarInk.secondary).fixedSize(horizontal: false, vertical: true)
            if let button {
                Button(button, action: action).font(.body.weight(.semibold)).foregroundStyle(.white)
                    .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 12)
                    .background(CalendarInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityIdentifier(id).calendarMeasured(id)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CalendarInk.hairline, lineWidth: 1))
        .accessibilityIdentifier("today-calendar-card").calendarMeasured("today-calendar-card")
    }

    private func scrollIfNeeded(_ proxy: ScrollViewProxy, _ range: CalendarTimelineLayout.HourRange) {
        guard !didScroll else { return }
        didScroll = true
        if CalendarTimelineLayout.opensScrolledToNow(status: session.authStatus, events: session.events, now: now, range: range) {
            proxy.scrollTo("today-now-line", anchor: .center)
        }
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

    static func hourLabel(_ hour: Int) -> String {
        let h = ((hour % 24) + 24) % 24
        if h == 0 { return "12 AM" }; if h < 12 { return "\(h) AM" }; if h == 12 { return "12 PM" }
        return "\(h - 12) PM"
    }
}

private enum CalendarInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    static let hairline = Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255)
}

private extension CalendarEventItem {
    var srgb: CalendarSRGB { calendarColor ?? CalendarSRGB(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255) }
    var bar: Color { Color(red: srgb.red, green: srgb.green, blue: srgb.blue) }
    var fill: Color { Color(red: srgb.red * 0.12 + 0.88, green: srgb.green * 0.12 + 0.88, blue: srgb.blue * 0.12 + 0.88) }
}

private extension View {
    @ViewBuilder func calendarMeasured(_ id: String) -> some View {
        #if DEBUG
        background(GeometryReader { proxy in
            Color.clear.preference(key: TodayFramePreferenceKey.self, value: [id: proxy.frame(in: .global)])
        })
        #else
        self
        #endif
    }
}
