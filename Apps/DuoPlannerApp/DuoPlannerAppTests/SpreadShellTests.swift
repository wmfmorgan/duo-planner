import SwiftUI
import Testing
import UIKit
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct SpreadShellTests {
    @Test func hostedRegularSpreadCentresFlatGutterOnSceneSize() async throws {
        let shell = try HostedShell(size: nil, horizontalSizeClass: .regular)
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let rotated = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(rotated)

        let snapshot = try shell.windowSnapshot()
        savePNG(snapshot, named: "duo-spread-flat.png")
        try assertSpreadSafeContentWidth(shell: shell)
        let safeRect = try #require(shell.tabContentSafeRect(), "tab content safe rect missing")
        let flatMatch = try findGutterBand(in: snapshot, safeRect: safeRect, axis: .sideBySide)
        let band = try #require(flatMatch, "gutter band not found in flat spread picture")
        #expect(abs(band.width - 24) <= 1)
        #expect(abs(band.center - safeRect.midX) <= 1)
    }

    @Test func hostedSimulatedFoldsWriteSpreadPicturesAndKeepPanePositions() async throws {
        let vertical = try HostedShell(
            size: nil,
            horizontalSizeClass: .regular,
            postureOverride: .verticalDivision
        )
        defer { vertical.close() }
        #expect(await vertical.waitForSelectedTab(.today))
        let verticalRotated = try await rotateScene(vertical, to: .landscape, landscape: true)
        #expect(verticalRotated)

        let verticalSnapshot = try vertical.windowSnapshot()
        savePNG(verticalSnapshot, named: "duo-spread-vertical-fold.png")
        try assertSpreadSafeContentWidth(shell: vertical)
        let vSafe = try #require(vertical.tabContentSafeRect(), "tab content safe rect missing")
        let verticalMatch = try findGutterBand(in: verticalSnapshot, safeRect: vSafe, axis: .sideBySide)
        let vBand = try #require(verticalMatch, "gutter band not found in vertical-fold picture")
        let verticalExpectedGutter = max(24, vSafe.width * 0.03)
        #expect(abs(vBand.width - verticalExpectedGutter) <= 1)
        #expect(abs(vBand.center - (vSafe.minX + vSafe.width * 0.4)) <= 1)

        let horizontal = try HostedShell(
            size: nil,
            horizontalSizeClass: .regular,
            postureOverride: .horizontalDivision
        )
        defer { horizontal.close() }
        #expect(await horizontal.waitForSelectedTab(.today))
        let horizontalRotated = try await rotateScene(horizontal, to: .portrait, landscape: false)
        #expect(horizontalRotated)

        let horizontalSnapshot = try horizontal.windowSnapshot()
        savePNG(horizontalSnapshot, named: "duo-spread-horizontal-fold.png")
        try assertSpreadSafeContentWidth(shell: horizontal)
        let hSafe = try #require(horizontal.tabContentSafeRect(), "tab content safe rect missing")
        let horizontalMatch = try findGutterBand(in: horizontalSnapshot, safeRect: hSafe, axis: .stacked)
        let hBand = try #require(horizontalMatch, "gutter band not found in horizontal-fold picture")
        let horizontalExpectedGutter = max(24, hSafe.height * 0.03)
        #expect(abs(hBand.width - horizontalExpectedGutter) <= 1)
        #expect(abs(hBand.center - (hSafe.minY + hSafe.height * 0.4)) <= 1)
    }

    @Test func hostedRightToLeftMirrorsOffCentreDivisionGutterOnScreen() async throws {
        let content = CGRect(x: 0, y: 0, width: 951, height: 669)
        let division = CGRect(x: 360, y: 0, width: 20, height: 669)
        let layout = DisplayPosture.spreadLayout(contentBounds: content, division: division)
        let mirroredGutterMidX = content.maxX - layout.gutter.midX

        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .rightToLeft,
            posture: .unfolded(layout)
        )
        defer { host.close() }
        #expect(await host.waitForSpread())
        let first = try #require(host.paneFrame(identifier: "spread-first"))
        let second = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(first.minX > second.maxX - 1)
        let gutterMidX = (min(first.maxX, second.maxX) + max(first.minX, second.minX)) / 2
        #expect(abs(gutterMidX - mirroredGutterMidX) <= 1)
        #expect(abs(gutterLength(first: first, second: second, axis: .sideBySide) - layout.gutter.width) <= 1)
    }

    @Test func emptyLeftPaneStillPlacesRightPaneAtSecondRect() async throws {
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
            division: nil
        )
        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .leftToRight,
            posture: .unfolded(layout),
            emptyLeft: true
        )
        defer { host.close() }
        #expect(await host.waitForSpread())
        let second = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(second.minX - layout.second.minX) <= 1)
        #expect(abs(second.width - layout.second.width) <= 1)
    }

    @Test func paneProbeIdentitySurvivesFlatVerticalAndHorizontalLayouts() async throws {
        let tracker = PaneProbeTracker()
        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .leftToRight,
            posture: .unfolded(
                DisplayPosture.spreadLayout(
                    contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
                    division: nil
                )
            ),
            tracker: tracker
        )
        defer { host.close() }
        #expect(await host.waitUntilCount(2))
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        let firstView = try #require(tracker.firstView)
        let secondView = try #require(tracker.secondView)

        let flatFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let vertical = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
            division: CGRect(x: 360, y: 0, width: 20, height: 669)
        )
        host.posture = .unfolded(vertical)
        #expect(await waitUntil(timeout: .seconds(5)) {
            host.paneFrame(identifier: "spread-first")?.width != flatFirst.width
        })
        let vFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let vSecond = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(gutterLength(first: vFirst, second: vSecond, axis: .sideBySide) - vertical.gutter.width) <= 1)
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        #expect(tracker.firstView === firstView)
        #expect(tracker.secondView === secondView)

        let horizontal = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 669, height: 951),
            division: CGRect(x: 0, y: 360, width: 669, height: 20)
        )
        host.posture = .unfolded(horizontal)
        host.resize(CGSize(width: 669, height: 951))
        #expect(await waitUntil(timeout: .seconds(5)) {
            host.paneFrame(identifier: "spread-first")?.height != vFirst.height
        })
        let hFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let hSecond = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(gutterLength(first: hFirst, second: hSecond, axis: .stacked) - horizontal.gutter.height) <= 1)
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        #expect(tracker.firstView === firstView)
        #expect(tracker.secondView === secondView)
    }
}

@MainActor
final class PaneProbeTracker {
    var firstMakeCount = 0
    var secondMakeCount = 0
    var firstView: UIView?
    var secondView: UIView?

    func recordMake(slot: String, view: UIView) {
        if slot == "left" {
            firstMakeCount += 1
            firstView = view
        } else {
            secondMakeCount += 1
            secondView = view
        }
    }
}

struct PaneProbe: UIViewRepresentable {
    var slot: String
    var tracker: PaneProbeTracker

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.accessibilityIdentifier = slot == "left" ? "spread-first" : "spread-second"
        view.backgroundColor = .clear
        tracker.recordMake(slot: slot, view: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

@MainActor
@Observable
final class SpreadHostModel {
    var posture: DisplayPosture
    var layoutDirection: LayoutDirection

    init(posture: DisplayPosture, layoutDirection: LayoutDirection) {
        self.posture = posture
        self.layoutDirection = layoutDirection
    }
}

struct SpreadHostRoot: View {
    @Bindable var model: SpreadHostModel
    var tracker: PaneProbeTracker
    var emptyLeft: Bool

    var body: some View {
        TwoPageSpreadShell {
            if emptyLeft {
                EmptyView()
            } else {
                PaneProbe(slot: "left", tracker: tracker)
            }
        } right: {
            PaneProbe(slot: "right", tracker: tracker)
        }
        .environment(\.displayPosture, model.posture)
        .environment(\.layoutDirection, model.layoutDirection)
    }
}

@MainActor
final class HostedSpread {
    let window: UIWindow
    private let host: UIHostingController<SpreadHostRoot>
    private let tracker: PaneProbeTracker
    private let model: SpreadHostModel
    var posture: DisplayPosture {
        get { model.posture }
        set { model.posture = newValue }
    }

    init(
        size: CGSize,
        layoutDirection: LayoutDirection,
        posture: DisplayPosture,
        tracker: PaneProbeTracker = PaneProbeTracker(),
        emptyLeft: Bool = false
    ) throws {
        self.tracker = tracker
        model = SpreadHostModel(posture: posture, layoutDirection: layoutDirection)
        let scene = try activeScene()
        window = UIWindow(windowScene: scene)
        host = UIHostingController(
            rootView: SpreadHostRoot(model: model, tracker: tracker, emptyLeft: emptyLeft)
        )
        window.rootViewController = host
        window.frame = CGRect(origin: .zero, size: size)
        window.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.horizontalSizeClass = .regular
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    func resize(_ size: CGSize) {
        window.frame = CGRect(origin: .zero, size: size)
        window.layoutIfNeeded()
        host.view.layoutIfNeeded()
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    func waitForSpread() async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            if self.host.rootView.emptyLeft {
                return self.paneFrame(identifier: "spread-second") != nil
            }
            return self.paneFrame(identifier: "spread-first") != nil
                && self.paneFrame(identifier: "spread-second") != nil
        }
    }

    func waitUntilCount(_ count: Int) async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            self.tracker.firstMakeCount + self.tracker.secondMakeCount >= count
        }
    }

    func paneFrame(identifier: String) -> CGRect? {
        uiViewFrame(identifier: identifier, in: window)
    }
}

@MainActor
func uiViewFrame(identifier: String, in root: UIView) -> CGRect? {
    if root.accessibilityIdentifier == identifier {
        return root.convert(root.bounds, to: root.window)
    }
    for subview in root.subviews {
        if let frame = uiViewFrame(identifier: identifier, in: subview) {
            return frame
        }
    }
    return nil
}

struct GutterBand {
    var start: CGFloat
    var end: CGFloat
    var width: CGFloat { end - start }
    var center: CGFloat { (start + end) / 2 }
}

let gutterFillRGB: (UInt8, UInt8, UInt8) = (239, 236, 229)
let gutterCreaseRGB: (UInt8, UInt8, UInt8) = (221, 215, 204)
let gutterPixelTolerance: UInt8 = 3

@MainActor
func assertSpreadSafeContentWidth(shell: HostedShell) throws {
    let safeRect = try #require(shell.tabContentSafeRect(), "tab content safe rect missing")
    let windowInsets = shell.window.safeAreaInsets
    let expectedWidth = shell.window.bounds.width - windowInsets.left - windowInsets.right
    #expect(
        abs(safeRect.width - expectedWidth) <= 1,
        "safe content width \(safeRect.width) != window minus window horizontal insets (\(expectedWidth))"
    )
}

func findGutterBand(
    in image: UIImage,
    safeRect: CGRect,
    axis: SplitAxis
) throws -> GutterBand? {
    let bitmap = try DecodedWindowBitmap(image: image, contextLabel: "findGutterBand")
    let scale = bitmap.scale
    let imgW = bitmap.width
    let imgH = bitmap.height

    return try bitmap.withPixelBuffer { ptr, bytesPerRow in
        func rgb(at x: Int, y: Int) -> (UInt8, UInt8, UInt8)? {
            guard x >= 0, y >= 0, x < imgW, y < imgH else { return nil }
            let offset = y * bytesPerRow + x * 4
            return (ptr[offset], ptr[offset + 1], ptr[offset + 2])
        }

        func matchesTarget(_ rgb: (UInt8, UInt8, UInt8), _ target: (UInt8, UInt8, UInt8)) -> Bool {
            abs(Int(rgb.0) - Int(target.0)) <= Int(gutterPixelTolerance)
                && abs(Int(rgb.1) - Int(target.1)) <= Int(gutterPixelTolerance)
                && abs(Int(rgb.2) - Int(target.2)) <= Int(gutterPixelTolerance)
        }

        func pixelMatchesBand(x: Int, y: Int) -> Bool {
            guard let rgb = rgb(at: x, y: y) else { return false }
            return matchesTarget(rgb, gutterFillRGB) || matchesTarget(rgb, gutterCreaseRGB)
        }

        func pixelMatchesCrease(x: Int, y: Int) -> Bool {
            guard let rgb = rgb(at: x, y: y) else { return false }
            return matchesTarget(rgb, gutterCreaseRGB)
        }

        let scanStart: Int
        let scanEnd: Int
        let bandMatches: (Int) -> Bool
        let creaseAt: (Int) -> Bool

        switch axis {
        case .sideBySide:
            let yPx = min(imgH - 1, max(0, Int((safeRect.midY * scale).rounded())))
            scanStart = min(imgW, max(0, Int(ceil(safeRect.minX * scale))))
            scanEnd = min(imgW, max(scanStart, Int(floor(safeRect.maxX * scale))))
            bandMatches = { pixelMatchesBand(x: $0, y: yPx) }
            creaseAt = { pixelMatchesCrease(x: $0, y: yPx) }
        case .stacked:
            let xPx = min(imgW - 1, max(0, Int((safeRect.midX * scale).rounded())))
            scanStart = min(imgH, max(0, Int(ceil(safeRect.minY * scale))))
            scanEnd = min(imgH, max(scanStart, Int(floor(safeRect.maxY * scale))))
            bandMatches = { pixelMatchesBand(x: xPx, y: $0) }
            creaseAt = { pixelMatchesCrease(x: xPx, y: $0) }
        }

        var runs: [(start: Int, end: Int, hasCrease: Bool)] = []
        var inRun = false
        var runStart = scanStart
        var runHasCrease = false
        for position in scanStart..<scanEnd {
            if bandMatches(position) {
                if !inRun {
                    runStart = position
                    inRun = true
                    runHasCrease = false
                }
                if creaseAt(position) { runHasCrease = true }
            } else if inRun {
                runs.append((runStart, position, runHasCrease))
                inRun = false
            }
        }
        if inRun {
            runs.append((runStart, scanEnd, runHasCrease))
        }

        let minimumPx = Int(ceil(22 * scale))
        guard let best = runs
            .filter({ $0.hasCrease && ($0.end - $0.start) >= minimumPx })
            .max(by: { ($0.end - $0.start) < ($1.end - $1.start) })
        else { return nil }

        return GutterBand(start: CGFloat(best.start) / scale, end: CGFloat(best.end) / scale)
    }
}

func gutterLength(first: CGRect, second: CGRect, axis: SplitAxis) -> CGFloat {
    switch axis {
    case .sideBySide:
        return max(second.minX, first.minX) - min(first.maxX, second.maxX)
    case .stacked:
        return max(second.minY, first.minY) - min(first.maxY, second.maxY)
    }
}