import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayHeaderTests {
    @Test func todayCanvasPaintsWindowEdgesAndStripsBesideTabBars() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        let portrait = try await rotateScene(shell, to: .portrait, landscape: false)
        #expect(portrait)
        try assertCanvasEdgesAndBarStrip(shell)

        let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(landscape)
        try assertCanvasEdgesAndBarStrip(shell)
    }

    @Test func todayCopyKeepsTrailingCountWithThePreviousWord() {
        let joined = TodayCopy.unbroken("TODAY'S GOALS (2)")
        #expect(joined.contains("\u{00A0}"))
        #expect(!joined.contains(" ("))
        #expect(TodayCopy.unbroken("Today").contains("\u{2060}"))
    }

    @Test func narrowPaneStaticWordsFitOneHundredFiftyPoints() {
        let cap = TodayTypeCap.narrowCap
        print("cap: \(cap)")
        for row in narrowPaneWordMeasurements(cap) {
            print("\(row.word) \(row.width) limit \(row.limit)")
            #expect(row.width <= row.limit, "\(row.word) width \(row.width) limit \(row.limit) at \(cap)")
        }
    }

    @Test func todayNarrowSideBySideProbeMarginsAre20OnBothPaneEdges() async throws {
        let size = CGSize(width: 444, height: 669)
        let host = try HostedTodaySpread(
            size: size,
            posture: unfoldedLayout(size: size, division: nil)
        )
        defer { host.close() }
        #expect(await host.waitForProbes())
        let layout = DisplayPosture.spreadLayout(contentBounds: host.window.bounds, division: nil)
        let first = try #require(host.probeFrame(identifier: "spread-first"))
        let second = try #require(host.probeFrame(identifier: "spread-second"))
        #expect(abs((first.minX - layout.first.minX) - 20) <= 1)
        #expect(abs((layout.first.maxX - first.maxX) - 20) <= 1)
        #expect(abs((second.minX - layout.second.minX) - 20) <= 1)
        let trailingInset = layout.second.maxX - second.maxX
        #expect(trailingInset + 1 >= 20)
        let trailingSafe = host.window.safeAreaInsets.right
        #expect(second.maxX <= host.window.bounds.maxX - trailingSafe + 1)
    }

    @Test func todaySideBySideProbeMarginsAre24OutsideAnd16AtTheGutter() async throws {
        let host = try HostedTodaySpread(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { host.close() }
        #expect(await host.waitForProbes())
        try assertSideBySideMargins(host, outer: 24, gutter: 16)
    }

    @Test func todayStackedProbeMarginsAre24HorizontalAnd16AtTheGutter() async throws {
        let size = CGSize(width: 669, height: 951)
        let division = CGRect(x: 0, y: 360, width: 669, height: 20)
        let host = try HostedTodaySpread(
            size: size,
            posture: unfoldedLayout(size: size, division: division)
        )
        defer { host.close() }
        #expect(await host.waitForProbes())
        try assertStackedMargins(host, horizontal: 24, gutter: 16)
    }

    @Test func todayOnePaneProbeMarginsAre20pt() async throws {
        let size = CGSize(width: 390, height: 844)
        let expectedMargin: CGFloat = 20
        let marginTolerance: CGFloat = 1

        let firstTracker = PaneProbeTracker()
        let firstHost = try HostedTodaySpread(size: size) {
            PaneProbe(slot: "left", tracker: firstTracker)
                .modifier(TodayPaneMargins(pane: .first))
                .environment(\.displayPosture, .folded)
        }
        defer { firstHost.close() }
        let firstReady = await firstHost.waitForStableProbe(identifier: "spread-first")
        #expect(firstReady)
        let firstFrame = try #require(firstHost.probeFrame(identifier: "spread-first"))
        try assertOnePaneHorizontalMargins(
            host: firstHost,
            frame: firstFrame,
            expectedMargin: expectedMargin,
            marginTolerance: marginTolerance
        )

        let secondTracker = PaneProbeTracker()
        let secondHost = try HostedTodaySpread(size: size) {
            PaneProbe(slot: "right", tracker: secondTracker)
                .modifier(TodayPaneMargins(pane: .second))
                .environment(\.displayPosture, .folded)
        }
        defer { secondHost.close() }
        let secondReady = await secondHost.waitForStableProbe(identifier: "spread-second")
        #expect(secondReady)
        let secondFrame = try #require(secondHost.probeFrame(identifier: "spread-second"))
        try assertOnePaneHorizontalMargins(
            host: secondHost,
            frame: secondFrame,
            expectedMargin: expectedMargin,
            marginTolerance: marginTolerance
        )
    }

    @Test func todayHeaderIsClippedToAShortFirstPane() async throws {
        try await assertShortFirstPaneHeaderClip(typeSize: .xxxLarge)
    }

    @Test func todayAccessibilityHeaderScrollsInsideAShortFirstPane() async throws {
        let size = CGSize(width: 466, height: 678)
        let division = CGRect(x: 0, y: 120, width: 466, height: 20)
        let host = try HostedTodaySpread(
            size: size,
            posture: unfoldedLayout(size: size, division: division),
            dynamicTypeSize: .accessibility5
        )
        defer { host.close() }
        #expect(await host.waitForAccessibilitySpreadProbes())
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(origin: .zero, size: size),
            division: division
        )
        let first = try #require(host.probeFrame(identifier: "spread-first"))
        let snapshot = try host.windowSnapshot()
        let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
        let ink = try #require(inkMatch)
        try assertAccessibilityHeaderInk(ink: ink, pane: layout.first, leftContent: first)
    }

    @Test func todayAccessibilitySideBySideHeaderIsInFirstPaneAndGutterRunsFullHeight() async throws {
        try await assertAccessibilitySideBySideHeader(division: nil)
        let size = CGSize(width: 951, height: 669)
        try await assertAccessibilitySideBySideHeader(
            division: CGRect(x: 360, y: 0, width: 20, height: 669),
            size: size
        )
    }

    @Test func todayAccessibilityHorizontalFoldKeepsHeaderInUpperPane() async throws {
        let size = CGSize(width: 669, height: 951)
        let division = CGRect(x: 0, y: 360, width: 669, height: 20)
        let host = try HostedTodaySpread(
            size: size,
            posture: unfoldedLayout(size: size, division: division),
            dynamicTypeSize: .accessibility3
        )
        defer { host.close() }
        #expect(await host.waitForAccessibilitySpreadProbes())
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(origin: .zero, size: size),
            division: division
        )
        let first = try #require(host.probeFrame(identifier: "spread-first"))
        let second = try #require(host.probeFrame(identifier: "spread-second"))
        let snapshot = try host.windowSnapshot()
        let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
        let ink = try #require(inkMatch)
        try assertAccessibilityHeaderInk(ink: ink, pane: layout.first, leftContent: first)
        #expect(ink.maxY < second.minY)
        let match = try findGutterBand(in: snapshot, safeRect: host.window.bounds, axis: .stacked)
        let band = try #require(match)
        #expect(ink.maxY <= band.start + 1)
        #expect(abs((second.minY - band.end) - 16) <= 1)
    }

    @Test func todayHeaderKeepsHeaderTraitAndLeadsReadingOrder() async throws {
        try await assertHeaderVoiceOver(typeSize: .large)
        try await assertHeaderVoiceOver(typeSize: .accessibility3)
    }

    @Test func todayGutterTopMeetsFirstProbeTopOnFlatAndVerticalFold() async throws {
        try await assertGutterTopMeetsFirstProbe(division: nil)
        let size = CGSize(width: 951, height: 669)
        try await assertGutterTopMeetsFirstProbe(
            division: CGRect(x: 360, y: 0, width: 20, height: 669),
            size: size
        )
    }

    @Test func todaySideBySideGutterReachesWindowBottom() async throws {
        let shell = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .unfolded
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(landscape)
        let snapshot = try shell.windowSnapshot()
        let safe = try #require(shell.tabContentSafeRect())
        let match = try findGutterBand(in: snapshot, safeRect: safe, axis: .sideBySide)
        let band = try #require(match)
        let bottomY = shell.window.bounds.maxY - 1
        let rgb = try pixelRGB(in: snapshot, at: CGPoint(x: band.center, y: bottomY))
        let fill = rgbMatches(rgb, gutterFillRGB, tolerance: gutterPixelTolerance)
        let crease = rgbMatches(rgb, gutterCreaseRGB, tolerance: gutterPixelTolerance)
        #expect(fill || crease)
    }

    @Test func todayHorizontalFoldKeepsHeaderInkAboveGutter() async throws {
        let size = CGSize(width: 669, height: 951)
        let division = CGRect(x: 0, y: 360, width: 669, height: 20)
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(origin: .zero, size: size),
            division: division
        )
        let host = try HostedTodaySpread(
            size: size,
            posture: .unfolded(layout)
        )
        defer { host.close() }
        #expect(await host.waitForProbes())
        let snapshot = try host.windowSnapshot()
        let match = try findGutterBand(
            in: snapshot,
            safeRect: host.window.bounds,
            axis: .stacked
        )
        let band = try #require(match)
        let expectedCenter = division.midY
        let centerDelta = abs(band.center - expectedCenter)
        #expect(centerDelta <= 1)
        let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
        let ink = try #require(inkMatch)
        let gutterTopLimit = band.start + 1
        let inkAboveGutter = ink.maxY <= gutterTopLimit
        #expect(inkAboveGutter)
        let second = try #require(host.probeFrame(identifier: "spread-second"))
        let lowerGap = second.minY - band.end
        let lowerDelta = abs(lowerGap - 16)
        #expect(lowerDelta <= 1)
    }

    @Test func todayHeaderInkStaysInFirstPaneMargins() async throws {
        try await assertHeaderInkInFirstPane(division: nil, typeSize: .large, rtl: false)
        try await assertHeaderInkInFirstPane(division: nil, typeSize: .accessibility3, rtl: false)
        let size = CGSize(width: 951, height: 669)
        let division = CGRect(x: 360, y: 0, width: 20, height: 669)
        try await assertHeaderInkInFirstPane(division: division, typeSize: .large, rtl: false, size: size)
        try await assertHeaderInkInFirstPane(
            division: division,
            typeSize: .accessibility3,
            rtl: false,
            size: size
        )
    }

    @Test func todayHeaderInkSitsInFirstPaneOnTheRightWhenRightToLeft() async throws {
        try await assertHeaderInkInFirstPane(division: nil, typeSize: .large, rtl: true)
    }

    @Test func todayHeaderDateTextUsesLocaleAndFallsBackToNow() throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let locale = Locale(identifier: "en_US")
        let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let dayText = TodayHeaderView.dateText(period: day, locale: locale, timeZone: zone)
        #expect(dayText == "Wednesday, Apr 15")

        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        let now = try #require(ISO8601DateFormatter().date(from: "2026-04-15T19:00:00Z"))
        let weekText = TodayHeaderView.dateText(
            period: week,
            now: now,
            locale: locale,
            timeZone: zone
        )
        #expect(weekText == "Wednesday, Apr 15")
    }
}

@MainActor
final class HeaderProbeFrameBox {
    var values: [String: CGRect] = [:]
}

private struct ProbeTodaySpread: View {
    var period: PeriodKey
    var tracker: PaneProbeTracker
    var frames: HeaderProbeFrameBox
    @State private var router = PlannerRouter()

    var body: some View {
        TodaySpreadView(period: period, router: router) {
            PaneProbe(slot: "left", tracker: tracker)
                .frame(maxWidth: .infinity, minHeight: 20, maxHeight: .infinity)
        } right: {
            PaneProbe(slot: "right", tracker: tracker)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(router)
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
    }
}

@MainActor
final class HostedTodaySpread {
    let window: UIWindow
    private let host: UIHostingController<AnyView>
    private let headerFrames: HeaderProbeFrameBox?

    convenience init(
        size: CGSize,
        posture: DisplayPosture,
        layoutDirection: LayoutDirection = .leftToRight,
        dynamicTypeSize: DynamicTypeSize = .large
    ) throws {
        let probeTracker = PaneProbeTracker()
        let frameBox = HeaderProbeFrameBox()
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        try self.init(size: size, headerFrames: frameBox) {
            ProbeTodaySpread(period: day, tracker: probeTracker, frames: frameBox)
                .environment(\.displayPosture, posture)
                .environment(\.layoutDirection, layoutDirection)
                .environment(\.dynamicTypeSize, dynamicTypeSize)
        }
    }

    init<Content: View>(
        size: CGSize,
        headerFrames: HeaderProbeFrameBox? = nil,
        @ViewBuilder rootView: () -> Content
    ) throws {
        self.headerFrames = headerFrames
        let scene = try activeScene()
        window = UIWindow(windowScene: scene)
        let controller = UIHostingController(rootView: AnyView(rootView()))
        host = controller
        host.safeAreaRegions = []
        window.rootViewController = host
        window.frame = CGRect(origin: .zero, size: size)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    func waitForProbes() async -> Bool {
        await waitForStableProbe(identifier: "spread-first")
    }

    /// AX two-pane scroll can move `spread-first`; require a stable second pane and a non-empty first probe.
    func waitForAccessibilitySpreadProbes() async -> Bool {
        guard await waitForStableProbe(identifier: "spread-second") else { return false }
        return await waitForNonemptyProbe(identifier: "spread-first")
    }

    func waitForNonemptyProbe(identifier: String) async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            guard let frame = self.probeFrame(identifier: identifier) else { return false }
            return frame.width > 1 && frame.height > 1
        }
    }

    func waitForStableProbe(identifier: String) async -> Bool {
        var lastFrame: CGRect?
        return await waitUntil(timeout: .seconds(5)) {
            guard let frame = self.probeFrame(identifier: identifier) else {
                lastFrame = nil
                return false
            }
            guard !frame.isEmpty else {
                lastFrame = nil
                return false
            }
            if let previous = lastFrame, previous == frame {
                return true
            }
            lastFrame = frame
            return false
        }
    }

    func probeFrame(identifier: String) -> CGRect? {
        uiViewFrame(identifier: identifier, in: window)
    }

    func measuredFrame(_ identifier: String) -> CGRect? {
        headerFrames?.values[identifier]
    }

    func waitUntilMeasuredIdentifier(_ identifier: String) async -> Bool {
        guard headerFrames != nil else { return false }
        return await waitUntil(timeout: .seconds(5)) {
            guard let frame = self.measuredFrame(identifier) else { return false }
            return frame.width > 0 && frame.height > 0
        }
    }

    func windowSnapshot() throws -> UIImage {
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        return renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }
}

func unfoldedLayout(size: CGSize, division: CGRect?) -> DisplayPosture {
    .unfolded(
        DisplayPosture.spreadLayout(
            contentBounds: CGRect(origin: .zero, size: size),
            division: division
        )
    )
}

let canvasRGB: (UInt8, UInt8, UInt8) = (247, 245, 240)
let canvasPixelTolerance: UInt8 = 3
let titleInkRGB: (UInt8, UInt8, UInt8) = (28, 25, 23)
let dateInkRGB: (UInt8, UInt8, UInt8) = (87, 83, 78)

func pixelRGB(in image: UIImage, at point: CGPoint) throws -> (UInt8, UInt8, UInt8) {
    let bitmap = try DecodedWindowBitmap(image: image, contextLabel: "pixelRGB")
    let x = min(bitmap.width - 1, max(0, Int((point.x * bitmap.scale).rounded())))
    let y = min(bitmap.height - 1, max(0, Int((point.y * bitmap.scale).rounded())))
    return try bitmap.withPixelBuffer { ptr, bytesPerRow in
        let offset = y * bytesPerRow + x * 4
        return (ptr[offset], ptr[offset + 1], ptr[offset + 2])
    }
}

func rgbMatches(
    _ rgb: (UInt8, UInt8, UInt8),
    _ target: (UInt8, UInt8, UInt8),
    tolerance: UInt8
) -> Bool {
    abs(Int(rgb.0) - Int(target.0)) <= Int(tolerance)
        && abs(Int(rgb.1) - Int(target.1)) <= Int(tolerance)
        && abs(Int(rgb.2) - Int(target.2)) <= Int(tolerance)
}

func findSideBySideGutterTop(
    in image: UIImage,
    gutterX: CGFloat,
    searchRect: CGRect
) throws -> CGFloat? {
    let bitmap = try DecodedWindowBitmap(image: image, contextLabel: "findSideBySideGutterTop")
    let scale = bitmap.scale
    let x = min(bitmap.width - 1, max(0, Int((gutterX * scale).rounded())))
    let yStart = min(bitmap.height, max(0, Int(ceil(searchRect.minY * scale))))
    let yEnd = min(bitmap.height, max(yStart, Int(floor(searchRect.maxY * scale))))
    return try bitmap.withPixelBuffer { ptr, bytesPerRow in
        for y in yStart..<yEnd {
            let offset = y * bytesPerRow + x * 4
            let rgb = (ptr[offset], ptr[offset + 1], ptr[offset + 2])
            if rgbMatches(rgb, gutterFillRGB, tolerance: gutterPixelTolerance)
                || rgbMatches(rgb, gutterCreaseRGB, tolerance: gutterPixelTolerance) {
                return CGFloat(y) / scale
            }
        }
        return nil
    }
}

func inkBoundingBox(in image: UIImage, searchRect: CGRect) throws -> CGRect? {
    let bitmap = try DecodedWindowBitmap(image: image, contextLabel: "inkBoundingBox")
    let scale = bitmap.scale
    let x0 = max(0, Int(floor(searchRect.minX * scale)))
    let y0 = max(0, Int(floor(searchRect.minY * scale)))
    let x1 = min(bitmap.width, Int(ceil(searchRect.maxX * scale)))
    let y1 = min(bitmap.height, Int(ceil(searchRect.maxY * scale)))
    return try bitmap.withPixelBuffer { ptr, bytesPerRow in
        var minX = x1
        var minY = y1
        var maxX = x0
        var maxY = y0
        var found = false
        for y in y0..<y1 {
            for x in x0..<x1 {
                let offset = y * bytesPerRow + x * 4
                let rgb = (ptr[offset], ptr[offset + 1], ptr[offset + 2])
                let title = rgbMatches(rgb, titleInkRGB, tolerance: canvasPixelTolerance)
                let date = rgbMatches(rgb, dateInkRGB, tolerance: canvasPixelTolerance)
                if title || date {
                    found = true
                    minX = min(minX, x)
                    minY = min(minY, y)
                    maxX = max(maxX, x)
                    maxY = max(maxY, y)
                }
            }
        }
        guard found else { return nil }
        return CGRect(
            x: CGFloat(minX) / scale,
            y: CGFloat(minY) / scale,
            width: CGFloat(maxX - minX + 1) / scale,
            height: CGFloat(maxY - minY + 1) / scale
        )
    }
}

@MainActor
private func assertCanvasEdgesAndBarStrip(_ shell: HostedShell) throws {
    let snapshot = try shell.windowSnapshot()
    let bounds = shell.window.bounds
    let corners = [
        CGPoint(x: bounds.minX + 1, y: bounds.minY + 1),
        CGPoint(x: bounds.maxX - 2, y: bounds.minY + 1),
        CGPoint(x: bounds.minX + 1, y: bounds.maxY - 2),
        CGPoint(x: bounds.maxX - 2, y: bounds.maxY - 2),
    ]
    for point in corners {
        let rgb = try pixelRGB(in: snapshot, at: point)
        #expect(rgbMatches(rgb, canvasRGB, tolerance: canvasPixelTolerance))
    }
    let status = CGPoint(x: bounds.midX, y: bounds.minY + 1)
    let statusRGB = try pixelRGB(in: snapshot, at: status)
    #expect(rgbMatches(statusRGB, canvasRGB, tolerance: canvasPixelTolerance))

    let safe = try #require(shell.tabContentSafeRect())
    let bar = try #require(shell.tabBarFrame())
    let vertical = bar.height > bar.width
    if vertical {
        let barOnLeft = bar.midX < bounds.midX
        let x = barOnLeft ? bounds.minX + 1 : bounds.maxX - 2
        let stripPoint = CGPoint(x: x, y: safe.midY)
        let stripRGB = try pixelRGB(in: snapshot, at: stripPoint)
        #expect(rgbMatches(stripRGB, canvasRGB, tolerance: canvasPixelTolerance))
    }
}

@MainActor
private func assertOnePaneHorizontalMargins(
    host: HostedTodaySpread,
    frame: CGRect,
    expectedMargin: CGFloat,
    marginTolerance: CGFloat
) throws {
    let leadingDelta = abs(frame.minX - expectedMargin)
    let trailingInset = host.window.bounds.maxX - frame.maxX
    let trailingDelta = abs(trailingInset - expectedMargin)
    let leadingWithinTolerance = leadingDelta <= marginTolerance
    let trailingWithinTolerance = trailingDelta <= marginTolerance
    #expect(leadingWithinTolerance)
    #expect(trailingWithinTolerance)
}

@MainActor
private func assertSideBySideMargins(
    _ host: HostedTodaySpread,
    outer: CGFloat,
    gutter: CGFloat
) throws {
    let layout = DisplayPosture.spreadLayout(
        contentBounds: host.window.bounds,
        division: nil
    )
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    let second = try #require(host.probeFrame(identifier: "spread-second"))
    let firstLeading = abs((first.minX - layout.first.minX) - outer)
    let firstTrailing = abs((layout.first.maxX - first.maxX) - gutter)
    let secondLeading = abs((second.minX - layout.second.minX) - gutter)
    let secondTrailing = abs((layout.second.maxX - second.maxX) - outer)
    #expect(firstLeading <= 1)
    #expect(firstTrailing <= 1)
    #expect(secondLeading <= 1)
    #expect(secondTrailing <= 1)
}

@MainActor
private func assertStackedMargins(
    _ host: HostedTodaySpread,
    horizontal: CGFloat,
    gutter: CGFloat
) throws {
    let division = CGRect(x: 0, y: 360, width: host.window.bounds.width, height: 20)
    let layout = DisplayPosture.spreadLayout(
        contentBounds: host.window.bounds,
        division: division
    )
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    let second = try #require(host.probeFrame(identifier: "spread-second"))
    let firstLeading = abs((first.minX - layout.first.minX) - horizontal)
    let firstTrailing = abs((layout.first.maxX - first.maxX) - horizontal)
    let secondLeading = abs((second.minX - layout.second.minX) - horizontal)
    let secondTrailing = abs((layout.second.maxX - second.maxX) - horizontal)
    let firstBottom = abs((layout.first.maxY - first.maxY) - gutter)
    let secondTop = abs((second.minY - layout.second.minY) - gutter)
    #expect(firstLeading <= 1)
    #expect(firstTrailing <= 1)
    #expect(secondLeading <= 1)
    #expect(secondTrailing <= 1)
    #expect(firstBottom <= 1)
    #expect(secondTop <= 1)
}

@MainActor
private func assertGutterTopMeetsFirstProbe(
    division: CGRect?,
    size: CGSize = CGSize(width: 951, height: 669)
) async throws {
    let host = try HostedTodaySpread(
        size: size,
        posture: unfoldedLayout(size: size, division: division)
    )
    defer { host.close() }
    #expect(await host.waitForProbes())
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    let snapshot = try host.windowSnapshot()
    let match = try findGutterBand(
        in: snapshot,
        safeRect: host.window.bounds,
        axis: .sideBySide
    )
    let band = try #require(match)
    let gutterTopMatch = try findSideBySideGutterTop(
        in: snapshot,
        gutterX: band.center,
        searchRect: host.window.bounds
    )
    let gutterTop = try #require(gutterTopMatch)
    let delta = abs(gutterTop - first.minY)
    #expect(delta <= 1)
}

@MainActor
private func assertShortFirstPaneHeaderClip(typeSize: DynamicTypeSize) async throws {
    let size = CGSize(width: 466, height: 678)
    let division = CGRect(x: 0, y: 120, width: 466, height: 20)
    let host = try HostedTodaySpread(
        size: size,
        posture: unfoldedLayout(size: size, division: division),
        dynamicTypeSize: typeSize
    )
    defer { host.close() }
    let secondReady = await host.waitForStableProbe(identifier: "spread-second")
    #expect(secondReady)
    let snapshot = try host.windowSnapshot()
    let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
    let ink = try #require(inkMatch)
    let layout = DisplayPosture.spreadLayout(
        contentBounds: CGRect(origin: .zero, size: size),
        division: division
    )
    #expect(ink.maxY <= layout.first.maxY + 1)
}

@MainActor
private func assertAccessibilitySideBySideHeader(
    division: CGRect?,
    size: CGSize = CGSize(width: 951, height: 669)
) async throws {
    let host = try HostedTodaySpread(
        size: size,
        posture: unfoldedLayout(size: size, division: division),
        dynamicTypeSize: .accessibility3
    )
    defer { host.close() }
    #expect(await host.waitForAccessibilitySpreadProbes())
    let layout = DisplayPosture.spreadLayout(
        contentBounds: CGRect(origin: .zero, size: size),
        division: division
    )
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    let second = try #require(host.probeFrame(identifier: "spread-second"))
    #expect(second.minY <= layout.second.minY + 1)
    let snapshot = try host.windowSnapshot()
    let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
    let ink = try #require(inkMatch)
    try assertAccessibilityHeaderInk(ink: ink, pane: layout.first, leftContent: first)
    let match = try findGutterBand(in: snapshot, safeRect: host.window.bounds, axis: .sideBySide)
    let band = try #require(match)
    let gutterTopMatch = try findSideBySideGutterTop(
        in: snapshot,
        gutterX: band.center,
        searchRect: host.window.bounds
    )
    let gutterTop = try #require(gutterTopMatch)
    #expect(gutterTop <= 2)
}

@MainActor
private func assertHeaderVoiceOver(typeSize: DynamicTypeSize) async throws {
    let size = CGSize(width: 951, height: 669)
    let host = try HostedTodaySpread(
        size: size,
        posture: unfoldedLayout(size: size, division: nil),
        dynamicTypeSize: typeSize
    )
    defer { host.close() }
    let probesReady = typeSize.isAccessibilitySize
        ? await host.waitForAccessibilitySpreadProbes()
        : await host.waitForProbes()
    #expect(probesReady)
    #expect(await host.waitUntilMeasuredIdentifier("today-title"))
    let title = try #require(host.measuredFrame("today-title"))
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    #expect(title.width > 0)
    #expect(title.height > 0)
    #expect(title.maxY <= first.minY + 1)
}

@MainActor
private func assertAccessibilityHeaderInk(ink: CGRect, pane: CGRect, leftContent: CGRect) throws {
    #expect(ink.minY >= pane.minY - 1)
    #expect(ink.maxY <= pane.maxY + 1)
    #expect(ink.maxY <= leftContent.minY + 1)
    #expect(ink.minY < leftContent.minY - 1)
}

@MainActor
private func assertHeaderInkInFirstPane(
    division: CGRect?,
    typeSize: DynamicTypeSize,
    rtl: Bool,
    size: CGSize = CGSize(width: 951, height: 669)
) async throws {
    let host = try HostedTodaySpread(
        size: size,
        posture: unfoldedLayout(size: size, division: division),
        layoutDirection: rtl ? .rightToLeft : .leftToRight,
        dynamicTypeSize: typeSize
    )
    defer { host.close() }
    let probesReady = typeSize.isAccessibilitySize
        ? await host.waitForAccessibilitySpreadProbes()
        : await host.waitForProbes()
    #expect(probesReady)
    let first = try #require(host.probeFrame(identifier: "spread-first"))
    let second = try #require(host.probeFrame(identifier: "spread-second"))
    if rtl {
        let firstOnRight = first.minX > second.maxX - 1
        #expect(firstOnRight)
    }
    let snapshot = try host.windowSnapshot()
    let inkMatch = try inkBoundingBox(in: snapshot, searchRect: host.window.bounds)
    let ink = try #require(inkMatch)
    let layout = DisplayPosture.spreadLayout(
        contentBounds: CGRect(origin: .zero, size: size),
        division: division
    )
    if typeSize.isAccessibilitySize {
        try assertAccessibilityHeaderInk(ink: ink, pane: layout.first, leftContent: first)
    } else {
        let firstProbeTopLimit = first.minY + 1
        let inkAboveFirstProbe = ink.maxY <= firstProbeTopLimit
        #expect(inkAboveFirstProbe)
    }
    let pane = rtl
        ? CGRect(
            x: size.width - layout.first.maxX,
            y: layout.first.minY,
            width: layout.first.width,
            height: layout.first.height
        )
        : layout.first
    let outer: CGFloat = 24
    let gutter: CGFloat = 16
    let leadingMargin = rtl ? gutter : outer
    let trailingMargin = rtl ? outer : gutter
    let inkMin = pane.minX + leadingMargin - 1
    let inkMax = pane.maxX - trailingMargin + 1
    let inside = ink.minX >= inkMin && ink.maxX <= inkMax
    #expect(inside)
    #expect(ink.width > 0)
    #expect(ink.height > 0)
}

private func narrowPaneWordMeasurements(_ size: DynamicTypeSize) -> [(word: String, width: CGFloat, limit: CGFloat)] {
    let pane: CGFloat = 150
    let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December", "Jan", "Feb", "Mar", "Apr", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    var rows: [(String, UIFont.TextStyle, UIFont.Weight, CGFloat, CGFloat)] = [
        ("Today", .largeTitle, .bold, 0, pane),
        ("today's", .headline, .semibold, 0, pane),
        ("unfinished", .subheadline, .regular, 0, pane),
        ("calendar", .body, .regular, 0, pane),
        ("today's", .body, .regular, 0, pane),
        ("TODAY'S", .caption1, .semibold, 0.7, pane),
        ("TASKS", .caption1, .semibold, 0.7, pane),
        ("(0)", .caption1, .semibold, 0.7, pane),
        ("GOALS (2)", .caption1, .semibold, 0.7, pane),
        ("Health", .caption1, .semibold, 0, pane - 16 - 16),
        ("0%", .footnote, .regular, 0, pane),
        ("View", .caption1, .semibold, 0, pane),
        ("only", .caption1, .semibold, 0, pane),
        ("Review", .subheadline, .semibold, 0, pane - 16 - 20),
        ("Rollover", .body, .semibold, 0, pane),
        ("Add", .body, .semibold, 0, pane - 32 - 16),
        ("Connect", .body, .semibold, 0, pane - 32 - 8),
        ("Calendar", .body, .semibold, 0, pane - 32 - 8),
        ("goal", .body, .regular, 0, pane),
        ("Add goal", .body, .regular, 0, pane - 16 - 8 - 20)
    ]
    rows += weekdays.map { ($0, .subheadline, .regular, 0, pane) }
    rows += months.map { ($0, .subheadline, .regular, 0, pane) }
    let traits = UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)
    return rows.map { word, style, weight, tracking, limit in
        let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
        let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        let width = (word as NSString).size(withAttributes: [.font: font]).width + tracking * CGFloat(max(word.count - 1, 0))
        return (word, width, limit)
    }
}
