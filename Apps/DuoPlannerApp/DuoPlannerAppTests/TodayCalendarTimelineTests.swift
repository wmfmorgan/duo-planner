import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayCalendarTimelineTests {
    @Test func srgbHelperConvertsRGBAndReturnsNilWhenMissing() {
        let color = CGColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 1)
        let converted = EventKitCalendarProvider.srgb(from: color)
        #expect(converted != nil)
        #expect(abs((converted?.red ?? -1) - 0.2) < 0.02)
        #expect(abs((converted?.green ?? -1) - 0.4) < 0.02)
        #expect(abs((converted?.blue ?? -1) - 0.6) < 0.02)
        #expect(EventKitCalendarProvider.srgb(from: nil) == nil)
    }

    @Test func notDeterminedPaneShowsConnectCalendarAndDoesNotRequestAccessOnLoad() async throws {
        let fixture = try await makeFixture(status: .notDetermined)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-connect-calendar"))
        #expect(fixture.measuredFrame("today-connect-calendar").map { $0.width >= 44 - 0.01 && $0.height >= 44 - 0.01 } == true)
        #expect(fixture.measuredFrame("today-calendar-timeline") == nil)
        #expect(await fixture.provider.requestCount == 0)
        #expect(fixture.session.authStatus == .notDetermined)
    }

    @Test func connectCalendarButtonActionRequestsAccessOnceAndShowsEvents() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let fixture = try await makeFixture(status: .notDetermined, events: sampleEvents(day: day))
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-connect-calendar"))
        #expect(fixture.measuredFrame("today-connect-calendar").map { $0.width >= 44 - 0.01 && $0.height >= 44 - 0.01 } == true)
        #expect(await fixture.provider.requestCount == 0)
        #expect(fixture.session.authStatus == .notDetermined)
        await fixture.session.connectCalendar(period: day)
        #expect(await fixture.provider.requestCount == 1)
        #expect(fixture.session.authStatus == .authorized)
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await fixture.waitUntilIdentifier("today-event-standup"))
        #expect(fixture.session.events.map(\.id).contains("standup"))
    }

    @Test func deniedAndWriteOnlyShowOpenSettingsWithoutConnectCalendar() async throws {
        for status in [CalendarAuthStatus.denied, .writeOnly] {
            let fixture = try await makeFixture(status: status)
            defer { fixture.host.close() }
            #expect(await fixture.waitUntilIdentifier("today-open-settings"))
            #expect(fixture.measuredFrame("today-connect-calendar") == nil)
            #expect(await fixture.provider.requestCount == 0)
        }
    }

    @Test func restrictedShowsExplanationWithoutOpenSettingsOrConnectCalendar() async throws {
        let fixture = try await makeFixture(status: .restricted)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-restricted"))
        #expect(fixture.measuredFrame("today-open-settings") == nil)
        #expect(fixture.measuredFrame("today-connect-calendar") == nil)
        #expect(await fixture.provider.requestCount == 0)
    }

    @Test func authorizedEmptyDayShowsNoEventsTodayAndHidesAllDayStrip() async throws {
        let fixture = try await makeFixture(status: .authorized, events: [])
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-empty"))
        #expect(fixture.measuredFrame("today-all-day-strip") == nil)
        #expect(await fixture.provider.requestCount == 0)
    }

    @Test func authorizedTimelineShowsAllDayStripTimedBlockAndNowLine() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let events = sampleEvents(day: day)
        let now = try #require(day.dateInterval()?.start.addingTimeInterval(10 * 3_600))
        let fixture = try await makeFixture(status: .authorized, events: events, now: now)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-all-day-strip"))
        #expect(await fixture.waitUntilIdentifier("today-event-standup"))
        #expect(await fixture.waitUntilIdentifier("today-now-line"))
        let block = try #require(fixture.measuredFrame("today-event-standup"))
        #expect(block.height >= 50)
        let standup = try #require(events.first { $0.id == "standup" })
        #expect(TodayCalendarTimelinePane.accessibilityLabel(standup, calendar: gmtCalendar).contains("Work"))
        #expect(TodayCalendarTimelinePane.accessibilityLabel(standup, calendar: gmtCalendar).contains("read-only Apple Calendar event"))
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility1])
    func narrowTwoPaneEventBlockPutsTimeAboveTitleInsidePane(typeSize: DynamicTypeSize) async throws {
        let size = CGSize(width: 444, height: 669)
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start.addingTimeInterval(9 * 3_600))
        let title = "Neighborhood planning workshop with the design leads"
        let events = [
            CalendarEventItem(
                id: "workshop",
                title: title,
                start: start,
                end: start.addingTimeInterval(3_600),
                calendarName: "Work",
                calendarColor: CalendarSRGB(red: 0.11, green: 0.31, blue: 0.85)
            )
        ]
        let fixture = try await makeFixture(
            status: .authorized,
            events: events,
            now: start.addingTimeInterval(1_800),
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: typeSize
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-event-workshop"))
        #expect(await fixture.waitUntilIdentifier("today-event-time-workshop"))
        #expect(await fixture.waitUntilIdentifier("today-event-title-workshop"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let pane = layout.first
        let block = try #require(fixture.measuredFrame("today-event-workshop"))
        let time = try #require(fixture.measuredFrame("today-event-time-workshop"))
        let titleFrame = try #require(fixture.measuredFrame("today-event-title-workshop"))
        #expect(time.maxY <= titleFrame.minY + 1)
        #expect(time.height <= 28)
        #expect(titleFrame.height <= 72)
        #expect(time.minX >= block.minX - 1)
        #expect(time.maxX <= block.maxX + 1)
        #expect(time.minY >= block.minY - 1)
        #expect(time.maxY <= block.maxY + 1)
        for hour in 7..<20 {
            guard let label = fixture.measuredFrame("today-hour-label-\(hour)") else { continue }
            #expect(!label.intersects(block), "visible hour label \(hour) intersects the event block")
        }
        #expect(block.height + 1 >= titleFrame.maxY - time.minY)
        let event = try #require(events.first)
        let timeString = TodayCalendarTimelinePane.unbrokenTime(event.start, calendar: gmtCalendar)
        let timeWord = measuredCalendarWordWidth(timeString, style: .caption1, weight: .semibold, typeSize: typeSize)
        let titleWord = measuredCalendarWordWidth("Neighborhood", style: .caption1, weight: .medium, typeSize: typeSize)
        print("narrow event title width \(titleFrame.width) Neighborhood \(titleWord) time \(time.width) \(timeString) \(timeWord) type \(typeSize)")
        if typeSize == .large {
            #expect(titleFrame.width >= titleWord)
        }
        #expect(time.width >= timeWord)
        for (name, frame) in [("block", block), ("time", time), ("title", titleFrame)] {
            #expect(frame.minX >= pane.minX - 1, "\(name) crosses the pane leading edge")
            #expect(frame.maxX <= pane.maxX + 1, "\(name) crosses the pane trailing edge")
        }
        #expect(TodayCalendarTimelinePane.accessibilityLabel(event, calendar: gmtCalendar).contains(title))
    }

    @Test func accessibilityOnePaneEventTimeStaysInsideTheBlock() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start.addingTimeInterval(18 * 3_600 + 6 * 60))
        let events = [
            CalendarEventItem(
                id: "evening",
                title: "Neighborhood planning meeting",
                start: start,
                end: start.addingTimeInterval(2 * 3_600 + 24 * 60),
                calendarName: "Work",
                calendarColor: CalendarSRGB(red: 0.11, green: 0.31, blue: 0.85)
            )
        ]
        let fixture = try await makeFixture(
            status: .authorized,
            events: events,
            now: start.addingTimeInterval(600),
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            paneOnly: true,
            typeSize: .accessibility5
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-event-evening"))
        #expect(await fixture.waitUntilIdentifier("today-event-time-evening"))
        let block = try #require(fixture.measuredFrame("today-event-evening"))
        let time = try #require(fixture.measuredFrame("today-event-time-evening"))
        let timeline = try #require(fixture.measuredFrame("today-calendar-timeline"))
        #expect(time.minX >= block.minX - 1)
        #expect(time.maxX <= block.maxX + 1)
        #expect(time.minY >= block.minY - 1)
        #expect(time.maxY <= block.maxY + 1)
        #expect(time.maxX <= timeline.maxX + 1)
        #expect(time.width > 40)
        #expect(await fixture.waitUntilIdentifier("today-hour-label-7"))
        let hour = try #require(fixture.measuredFrame("today-hour-label-7"))
        #expect(hour.minX >= timeline.minX - 1)
        #expect(hour.maxX <= timeline.maxX + 1)
        #expect(hour.width >= measuredCalendarWordWidth("7 AM", style: .caption2, weight: .regular, typeSize: .accessibility5))
        for hourIndex in 7..<20 {
            guard let label = fixture.measuredFrame("today-hour-label-\(hourIndex)"),
                  let line = fixture.measuredFrame("today-hour-gridline-\(hourIndex)") else { continue }
            #expect(label.maxY <= line.minY + 1)
            #expect(label.maxY >= line.minY - 3)
        }
        #expect(await fixture.waitUntilIdentifier("today-event-title-evening"))
        #expect(time.height <= 120)
        let content = try #require(fixture.measuredFrame("today-calendar-content"))
        #expect(block.maxY <= content.maxY + 1)
        let unbroken = TodayCalendarTimelinePane.unbrokenTime(events[0].end, calendar: gmtCalendar)
        #expect(unbroken.contains("\u{00A0}") || unbroken.contains("\u{202F}"))
        #expect(!unbroken.contains(" "))
    }

    @Test func narrowTwoPaneAdjacentBlocksDoNotOverlapAndLabelsAreFullyHiddenOrClear() async throws {
        let size = CGSize(width: 444, height: 669)
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start.addingTimeInterval(18 * 3_600 + 45 * 60))
        let events = [
            CalendarEventItem(id: "first", title: "Neighborhood planning meeting", start: start, end: start.addingTimeInterval(45 * 60), calendarName: "Work"),
            CalendarEventItem(id: "second", title: "Evening review", start: start.addingTimeInterval(75 * 60), end: start.addingTimeInterval(135 * 60), calendarName: "Work")
        ]
        let fixture = try await makeFixture(
            status: .authorized,
            events: events,
            now: start.addingTimeInterval(600),
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .xxxLarge
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-event-first"))
        #expect(await fixture.waitUntilIdentifier("today-event-second"))
        let first = try #require(fixture.measuredFrame("today-event-first"))
        let second = try #require(fixture.measuredFrame("today-event-second"))
        #expect(!first.intersects(second))
        #expect(second.minY >= first.maxY + 2)
        for hour in 7..<20 {
            guard let label = fixture.measuredFrame("today-hour-label-\(hour)") else { continue }
            #expect(!label.intersects(first) && !label.intersects(second))
        }
    }

    @Test func narrowTwoPaneGrownBlockHidesTheNextHourLabel() async throws {
        let size = CGSize(width: 444, height: 669)
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start.addingTimeInterval(9 * 3_600))
        let events = [
            CalendarEventItem(id: "late", title: "Neighborhood planning meeting", start: start, end: start.addingTimeInterval(50 * 60), calendarName: "Work")
        ]
        let fixture = try await makeFixture(
            status: .authorized,
            events: events,
            now: start.addingTimeInterval(600),
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .xxxLarge
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-event-late"))
        #expect(await fixture.waitUntilIdentifier("today-event-title-late"))
        let block = try #require(fixture.measuredFrame("today-event-late"))
        let line = try #require(fixture.measuredFrame("today-hour-gridline-10"))
        #expect(block.maxY > line.minY)
        #expect(fixture.measuredFrame("today-hour-label-10") == nil)
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func shortEveningBlockShowsATitleLineWhenTheNextEventLeavesRoom(typeSize: DynamicTypeSize) async throws {
        let onePaneAX5 = typeSize == .accessibility5
        let size = onePaneAX5 ? CGSize(width: 390, height: 844) : CGSize(width: 444, height: 669)
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start.addingTimeInterval(18 * 3_600 + 45 * 60))
        let events = [
            CalendarEventItem(id: "plan", title: "Neighborhood planning meeting", start: start, end: start.addingTimeInterval(45 * 60), calendarName: "Work"),
            CalendarEventItem(id: "review", title: "Evening review", start: start.addingTimeInterval(75 * 60), end: start.addingTimeInterval(135 * 60), calendarName: "Work")
        ]
        let fixture = try await makeFixture(
            status: .authorized,
            events: events,
            now: start.addingTimeInterval(600),
            size: size,
            posture: onePaneAX5 ? .folded : unfoldedLayout(size: size, division: nil),
            paneOnly: onePaneAX5,
            typeSize: typeSize
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-event-plan"))
        #expect(await fixture.waitUntilIdentifier("today-event-review"))
        #expect(await fixture.waitUntilIdentifier("today-event-time-plan"))
        let block = try #require(fixture.measuredFrame("today-event-plan"))
        let next = try #require(fixture.measuredFrame("today-event-review"))
        let time = try #require(fixture.measuredFrame("today-event-time-plan"))
        #expect(next.minY >= block.maxY + 2)
        #expect(time.minY >= block.minY - 1)
        #expect(time.maxY <= block.maxY + 1)
        #expect(time.height > 8)
        let available = next.minY - block.minY - 2
        let fit = TodayCalendarTimelinePane.blockFit(
            available: available,
            duration: 45 * 56 / 60,
            typeSize: typeSize,
            narrowTwoPane: !onePaneAX5
        )
        if typeSize == .xxxLarge { #expect(fit.titleLines == 1) }
        if typeSize == .accessibility5 { #expect(fit.titleLines == 0) }
        if typeSize == .large { #expect(fit.titleLines >= 1) }
        let plan = try #require(events.first)
        #expect(TodayCalendarTimelinePane.accessibilityLabel(plan, calendar: gmtCalendar).contains(plan.title))
        if fit.titleLines > 0 {
            #expect(await fixture.waitUntilIdentifier("today-event-title-plan"))
            let title = try #require(fixture.measuredFrame("today-event-title-plan"))
            let line = TodayCalendarTimelinePane.titleLineHeight(for: typeSize)
            #expect(title.height + 1 >= line * CGFloat(fit.titleLines) - 2)
            #expect(title.height <= line * CGFloat(fit.titleLines) + 2)
            #expect(title.minY >= block.minY - 1)
            #expect(title.maxY <= block.maxY + 1)
            let label = try #require(eventTitleLabel(in: fixture.host.window, text: plan.title))
            #expect(label.lineBreakMode == .byTruncatingTail)
            #expect(label.numberOfLines == fit.titleLines)
        } else {
            #expect(fixture.measuredFrame("today-event-title-plan") == nil)
        }
    }

    @Test func compactTimelineKeepsPaneWidthAt390() async throws {
        let fixture = try await makeFixture(
            status: .authorized,
            events: sampleEvents(day: try #require(PeriodKey(rawValue: "2026-04-15"))),
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            paneOnly: true
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        let timeline = try #require(fixture.measuredFrame("today-calendar-timeline"))
        #expect(timeline.width <= 390)
        #expect(timeline.maxX <= 390 + 1)
    }

    @Test func horizontalFoldPlacesCalendarInTheUpperPane() async throws {
        let size = CGSize(width: 669, height: 951)
        let fixture = try await makeFixture(
            status: .authorized,
            events: sampleEvents(day: try #require(PeriodKey(rawValue: "2026-04-15"))),
            size: size,
            posture: unfoldedLayout(size: size, division: CGRect(x: 0, y: 360, width: 669, height: 20))
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        let timeline = try #require(fixture.measuredFrame("today-calendar-timeline"))
        let quickAdd = try #require(fixture.measuredFrame("today-quick-add"))
        #expect(timeline.maxY <= 361)
        #expect(quickAdd.minY >= 379)
        #expect(timeline.maxY < quickAdd.minY)
        #expect(timeline.minY < 360)
    }

    @Test func hostedShellDoesNotRequestCalendarAccessOnTodayOpen() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let now = try #require(day.dateInterval()?.start.addingTimeInterval(3_600))
        let provider = CountingCalendarEventProvider(status: .notDetermined)
        let (_, container) = try makeGoalRepository()
        defer { _ = container }
        let router = PlannerRouter(activeSpread: day)
        let frames = CalendarFrameBox()
        let host = try HostedTodaySpread(size: CGSize(width: 669, height: 951)) {
            RootShellView(
                router: router,
                postureOverride: .unfolded,
                now: now,
                timeZone: TimeZone(secondsFromGMT: 0)!,
                providers: PlannerProviders(calendar: provider, reminders: nil)
            )
            .modelContainer(container)
            .environment(\.horizontalSizeClass, .regular)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        #expect(await waitUntil { frames.values["today-connect-calendar"] != nil })
        #expect(await provider.requestCount == 0)
        #expect(await provider.status == .notDetermined)
    }

    @Test func accessibilityTwoPaneStillOpensScrolledToNow() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let now = try #require(day.dateInterval()?.start.addingTimeInterval(10 * 3_600))
        let fixture = try await makeFixture(
            status: .authorized,
            events: sampleEvents(day: day),
            now: now,
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil),
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await fixture.waitUntilIdentifier("today-now-line"))
        #expect(await waitUntil {
            guard let nowLine = fixture.measuredFrame("today-now-line") else { return false }
            return fixture.host.window.bounds.insetBy(dx: -1, dy: -1).intersects(nowLine)
        })
    }

    @Test func accessibilityHorizontalFoldStillOpensScrolledToNow() async throws {
        let size = CGSize(width: 669, height: 951)
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let now = try #require(day.dateInterval()?.start.addingTimeInterval(10 * 3_600))
        let fixture = try await makeFixture(
            status: .authorized,
            events: sampleEvents(day: day),
            now: now,
            size: size,
            posture: unfoldedLayout(size: size, division: CGRect(x: 0, y: 360, width: 669, height: 20)),
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await fixture.waitUntilIdentifier("today-now-line"))
        #expect(await waitUntil {
            guard let nowLine = fixture.measuredFrame("today-now-line") else { return false }
            return fixture.host.window.bounds.insetBy(dx: -1, dy: -1).intersects(nowLine)
        })
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        let timeline = try #require(fixture.measuredFrame("today-calendar-timeline"))
        let quickAdd = try #require(fixture.measuredFrame("today-quick-add"))
        #expect(timeline.minY < 360)
        #expect(quickAdd.minY >= 379)
    }

    @Test func accessibilityTwoPaneWithoutEventsOpensAtTop() async throws {
        let fixture = try await makeFixture(
            status: .authorized,
            events: [],
            size: CGSize(width: 951, height: 669),
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-empty"))
        #expect(await fixture.waitUntilIdentifier("today-title"))
        let title = try #require(fixture.measuredFrame("today-title"))
        #expect(title.minY < 80)
        #expect(fixture.host.window.bounds.intersects(title))
    }

    @Test(arguments: [DynamicTypeSize.large, .accessibility3])
    func twoPaneCalendarHidesVerticalScrollIndicator(typeSize: DynamicTypeSize) async throws {
        let size = CGSize(width: 951, height: 669)
        let fixture = try await makeFixture(
            status: .authorized,
            events: sampleEvents(day: try #require(PeriodKey(rawValue: "2026-04-15"))),
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: typeSize
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let calendarScrolls = verticalScrollViews(in: fixture.host.window).filter {
            $0.convert($0.bounds, to: fixture.host.window).midX < layout.gutter.minX
        }
        #expect(!calendarScrolls.isEmpty)
        #expect(calendarScrolls.allSatisfy { !$0.showsVerticalScrollIndicator })
    }

    @Test func todayCalendarScreenshotsCoverInnerPortraitLandscapeFoldAndCompact() async throws {
        try await captureCalendarPNG(
            size: CGSize(width: 669, height: 951),
            posture: unfoldedLayout(size: CGSize(width: 669, height: 951), division: nil),
            name: "duo-today-calendar-portrait.png"
        )
        try await captureCalendarPNG(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil),
            name: "duo-today-calendar-landscape.png"
        )
        let fold = CGSize(width: 669, height: 951)
        try await captureCalendarPNG(
            size: fold,
            posture: unfoldedLayout(size: fold, division: CGRect(x: 0, y: 360, width: 669, height: 20)),
            name: "duo-today-calendar-horizontal-fold.png"
        )
        try await captureCalendarPNG(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            name: "duo-today-calendar-compact.png",
            paneOnly: true
        )
    }
}

private let gmtCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}()

private func sampleEvents(day: PeriodKey = PeriodKey(rawValue: "2026-04-15")!) -> [CalendarEventItem] {
    let start = day.dateInterval()?.start ?? Date(timeIntervalSince1970: 1_776_211_200)
    return [
        CalendarEventItem(id: "offsite", title: "Offsite", start: start, end: start.addingTimeInterval(86_400), isAllDay: true, calendarName: "Home", calendarColor: CalendarSRGB(red: 0.1, green: 0.5, blue: 0.3)),
        CalendarEventItem(id: "standup", title: "Standup", start: start.addingTimeInterval(9 * 3_600), end: start.addingTimeInterval(10 * 3_600), calendarName: "Work", calendarColor: CalendarSRGB(red: 0.11, green: 0.31, blue: 0.85)),
    ]
}

@MainActor
private struct CalendarFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var provider: CountingCalendarEventProvider
    var frames: CalendarFrameBox
    var container: ModelContainer
    var router: PlannerRouter

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class CalendarFrameBox {
    var values: [String: CGRect] = [:]
}

private actor CountingCalendarEventProvider: CalendarEventProvider {
    var status: CalendarAuthStatus
    var storedEvents: [CalendarEventItem]
    var requestCount = 0

    init(status: CalendarAuthStatus, events: [CalendarEventItem] = []) {
        self.status = status
        self.storedEvents = events
    }

    var authStatus: CalendarAuthStatus { get async { status } }

    func requestAccess() async -> CalendarAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .authorized }
        return status
    }

    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] {
        CalendarEventItem.displaySorted(storedEvents.filter { $0.start < end && $0.end > start })
    }
}

@MainActor
private func makeFixture(
    status: CalendarAuthStatus,
    events: [CalendarEventItem] = [],
    now: Date? = nil,
    size: CGSize = CGSize(width: 669, height: 951),
    posture: DisplayPosture? = nil,
    paneOnly: Bool = false,
    typeSize: DynamicTypeSize = .large
) async throws -> CalendarFixture {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let resolvedNow = now ?? day.dateInterval()?.start.addingTimeInterval(10 * 3_600) ?? Date()
    let (goalRepo, container) = try makeGoalRepository()
    let taskRepo = SwiftDataTaskRepository(context: container.mainContext)
    let provider = CountingCalendarEventProvider(status: status, events: events)
    let session = SpreadSession(repository: goalRepo, calendar: provider)
    await session.load(period: day)
    let frames = CalendarFrameBox()
    let router = PlannerRouter(activeSpread: day)
    let resolved = posture ?? unfoldedLayout(size: size, division: nil)
    let host = try HostedTodaySpread(size: size) {
        Group {
            if paneOnly {
                TodayCalendarTimelinePane(period: day, session: session, now: resolvedNow)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TabPlaceholderView.canvas)
            } else {
                TodaySpreadView(period: day, router: router, session: session, now: resolvedNow) {
                    TodayCalendarTimelinePane(period: day, session: session, now: resolvedNow)
                } right: {
                    TodayGoalsTasksPane(
                        period: day,
                        session: session,
                        taskRepository: taskRepo
                    )
                }
            }
        }
        .environment(router)
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        .environment(\.displayPosture, resolved)
        .environment(\.dynamicTypeSize, typeSize)
    }
    return CalendarFixture(host: host, session: session, provider: provider, frames: frames, container: container, router: router)
}

@MainActor
private func eventTitleLabel(in view: UIView, text: String) -> UILabel? {
    if let label = view as? UILabel, label.attributedText?.string == text || label.text == text { return label }
    for subview in view.subviews {
        if let found = eventTitleLabel(in: subview, text: text) { return found }
    }
    return nil
}

@MainActor
private func verticalScrollViews(in root: UIView) -> [UIScrollView] {
    scrollViews(in: root).filter { $0.bounds.height >= $0.bounds.width && $0.bounds.height > 1 }
}

@MainActor
private func scrollViews(in view: UIView) -> [UIScrollView] {
    var found: [UIScrollView] = []
    if let scroll = view as? UIScrollView { found.append(scroll) }
    for subview in view.subviews {
        found.append(contentsOf: scrollViews(in: subview))
    }
    return found
}

@MainActor
private func captureCalendarPNG(size: CGSize, posture: DisplayPosture, name: String, paneOnly: Bool = false) async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let now = try #require(day.dateInterval()?.start.addingTimeInterval(10 * 3_600))
    let fixture = try await makeFixture(status: .authorized, events: sampleEvents(day: day), now: now, size: size, posture: posture, paneOnly: paneOnly)
    defer { fixture.host.close() }
    #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
    #expect(await fixture.waitUntilIdentifier("today-event-standup"))
    #expect(await fixture.waitUntilIdentifier("today-now-line"))
    #expect(await waitUntil {
        guard let standup = fixture.measuredFrame("today-event-standup"),
              let nowLine = fixture.measuredFrame("today-now-line")
        else { return false }
        let bounds = fixture.host.window.bounds.insetBy(dx: -1, dy: -1)
        return bounds.intersects(standup) && bounds.intersects(nowLine)
    })
    savePNG(try fixture.host.windowSnapshot(), named: name)
}

private func measuredCalendarWordWidth(
    _ word: String,
    style: UIFont.TextStyle,
    weight: UIFont.Weight,
    typeSize: DynamicTypeSize
) -> CGFloat {
    let category: UIContentSizeCategory = {
        switch typeSize {
        case .xxxLarge, .accessibility1: return .extraExtraExtraLarge
        case .accessibility5: return .accessibilityExtraExtraExtraLarge
        default: return .large
        }
    }()
    let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
    return (word as NSString).size(withAttributes: [.font: font]).width
}

@MainActor
private func makeGoalRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    return (SwiftDataGoalRepository(context: container.mainContext), container)
}

