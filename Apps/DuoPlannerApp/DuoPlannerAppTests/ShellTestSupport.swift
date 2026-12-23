import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class HostedShell {
    let router: PlannerRouter
    let scene: UIWindowScene
    let window: UIWindow
    private let container: ModelContainer
    private let host: UIHostingController<AnyView>

    init(
        size: CGSize? = nil,
        horizontalSizeClass: UIUserInterfaceSizeClass? = nil,
        postureOverride: DisplayPostureOverride = .automatic,
        layoutDirection: LayoutDirection = .leftToRight,
        dynamicTypeSize: DynamicTypeSize = .large
    ) throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        router = PlannerRouter(activeSpread: day)
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
        scene = try activeScene()
        window = UIWindow(windowScene: scene)
        host = UIHostingController(
            rootView: AnyView(
                RootShellView(router: router, postureOverride: postureOverride)
                    .modelContainer(container)
                    .environment(\.layoutDirection, layoutDirection)
                    .environment(\.dynamicTypeSize, dynamicTypeSize)
            )
        )
        if size != nil {
            host.safeAreaRegions = []
        }
        window.rootViewController = host
        window.frame = size.map { CGRect(origin: .zero, size: $0) } ?? scene.coordinateSpace.bounds
        if let horizontalSizeClass {
            window.traitOverrides.horizontalSizeClass = horizontalSizeClass
            host.traitOverrides.horizontalSizeClass = horizontalSizeClass
        }
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    var tabBarController: UITabBarController? {
        guard let root = window.rootViewController else { return nil }
        var pending = [root]
        var index = 0
        while index < pending.count {
            let next = pending[index]
            index += 1
            if let found = next as? UITabBarController { return found }
            pending += next.children
        }
        return nil
    }

    func waitForSelectedTab(_ tab: PlannerTab) async -> Bool {
        let expected = PlannerTab.allCases.firstIndex(of: tab)
        return await waitUntil {
            guard let expected, let controller = self.tabBarController else { return false }
            return self.router.selectedTab == tab && controller.selectedIndex == expected
        }
    }

    func tabBarFrame() -> CGRect? {
        guard let bar = tabBarController?.tabBar, !bar.isHidden, bar.window != nil, !bar.frame.isEmpty else {
            return nil
        }
        return bar.convert(bar.bounds, to: window)
    }

    func tabContentSafeRect() -> CGRect? {
        guard let contentView = tabBarController?.selectedViewController?.view else { return nil }
        let insets = contentView.safeAreaInsets
        return contentView.convert(contentView.bounds.inset(by: insets), to: window)
    }

    func windowSnapshot() throws -> UIImage {
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        return renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }
}

final class DecodedWindowBitmap {
    private let context: CGContext
    let width: Int
    let height: Int
    let scale: CGFloat
    private let bytesPerRow: Int

    init(image: UIImage, contextLabel: String) throws {
        let cgImage = try #require(image.cgImage, "\(contextLabel): UIImage has no cgImage")
        let imageScale = image.scale
        let imgW = cgImage.width
        let imgH = cgImage.height
        try #require(imgW > 0 && imgH > 0, "\(contextLabel): image has zero size")

        let colorSpace = try #require(
            CGColorSpace(name: CGColorSpace.sRGB),
            "\(contextLabel): sRGB color space unavailable"
        )
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let decodedContext = try #require(
            CGContext(
                data: nil,
                width: imgW,
                height: imgH,
                bitsPerComponent: 8,
                bytesPerRow: imgW * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ),
            "\(contextLabel): could not create 8-bit sRGB CGContext"
        )
        decodedContext.draw(cgImage, in: CGRect(x: 0, y: 0, width: imgW, height: imgH))
        context = decodedContext
        scale = imageScale
        width = imgW
        height = imgH
        bytesPerRow = decodedContext.bytesPerRow
    }

    func withPixelBuffer<R>(_ body: (UnsafePointer<UInt8>, Int) throws -> R) throws -> R {
        try withExtendedLifetime(context) {
            let data = try #require(context.data, "DecodedWindowBitmap: bitmap has no data")
            return try body(data.assumingMemoryBound(to: UInt8.self), bytesPerRow)
        }
    }
}

func decodedWindowBitmapsMatch(_ lhs: DecodedWindowBitmap, _ rhs: DecodedWindowBitmap) throws -> Bool {
    guard lhs.width == rhs.width, lhs.height == rhs.height else { return false }
    let rowBytes = lhs.width * 4
    return try lhs.withPixelBuffer { left, leftStride in
        try rhs.withPixelBuffer { right, rightStride in
            for row in 0..<lhs.height {
                let leftRow = left.advanced(by: row * leftStride)
                let rightRow = right.advanced(by: row * rightStride)
                if memcmp(leftRow, rightRow, rowBytes) != 0 {
                    return false
                }
            }
            return true
        }
    }
}

@MainActor
func waitForStableWindowSnapshot(
    _ shell: HostedShell,
    minimumWait: Duration = .milliseconds(500),
    pollInterval: Duration = .milliseconds(150),
    stableFramesRequired: Int = 3,
    timeout: Duration = .seconds(10)
) async throws -> Bool {
    try await Task.sleep(for: minimumWait)
    let deadline = ContinuousClock.now + timeout
    var prior: DecodedWindowBitmap?
    var identicalInARow = 0

    while ContinuousClock.now <= deadline {
        shell.window.layoutIfNeeded()
        let image = try shell.windowSnapshot()
        let current = try DecodedWindowBitmap(image: image, contextLabel: "stable window snapshot")
        if let prior {
            let matches = try decodedWindowBitmapsMatch(prior, current)
            if matches {
                identicalInARow += 1
            } else {
                identicalInARow = 1
            }
        } else {
            identicalInARow = 1
        }
        if identicalInARow >= stableFramesRequired {
            return true
        }
        prior = current
        try await Task.sleep(for: pollInterval)
    }
    return false
}

@MainActor
func rotateScene(
    _ shell: HostedShell,
    to mask: UIInterfaceOrientationMask,
    landscape: Bool,
    onGeometryError: ((Error) -> Void)? = nil
) async throws -> Bool {
    shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
    shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
        onGeometryError?(error)
    }
    let rotated = await waitUntil(timeout: .seconds(8)) {
        let size = shell.window.bounds.size
        return landscape ? size.width > size.height : size.height > size.width
    }
    guard rotated else { return false }
    // Window bounds can change before the rotation animation finishes.
    let settled = try await waitForStableWindowSnapshot(shell)
    return settled
}

@MainActor
func hostedPlaceholder(tab: PlannerTab, typeSize: DynamicTypeSize) async throws -> (window: UIWindow, scroll: UIScrollView) {
    let scene = try activeScene()
    let window = UIWindow(windowScene: scene)
    let host = UIHostingController(
        rootView: TabPlaceholderView(tab: tab)
            .environment(\.dynamicTypeSize, typeSize)
            .environment(\.displayPosture, .folded)
    )
    window.rootViewController = host
    window.frame = CGRect(x: 0, y: 0, width: 390, height: scene.coordinateSpace.bounds.height)
    window.makeKeyAndVisible()
    host.view.layoutIfNeeded()
    let found = await waitUntil { findScrollView(in: host.view) != nil }
    let scrollView = found ? findScrollView(in: host.view) : nil
    let scroll = try #require(scrollView, "UIScrollView not found")
    return (window, scroll)
}

@MainActor
func findScrollView(in root: UIView) -> UIScrollView? {
    var match: UIScrollView?
    var pending = [root]
    while let view = pending.popLast() {
        if match == nil, let scroll = view as? UIScrollView { match = scroll }
        pending += view.subviews
    }
    return match
}

@MainActor
func activeScene() throws -> UIWindowScene {
    try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
}

@MainActor
func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
        if ContinuousClock.now > deadline { return false }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return true
}

@MainActor
func sampleContentRect(contentView: UIView, shell: HostedShell) throws -> CGRect {
    let insets = contentView.safeAreaInsets
    let safeInContent = contentView.bounds.inset(by: insets)
    let safeRect = contentView.convert(safeInContent, to: shell.window)
    #expect(!safeRect.isEmpty, "sample rect empty")
    return safeRect
}

let tabBarPixelChannelThreshold: UInt8 = 24
let tabBarContentProbeWidth: CGFloat = 16

func verticalTabBarPixelStrips(
    safeRect: CGRect,
    windowBounds: CGRect,
    barOnLeft: Bool
) -> (inset: CGRect, content: CGRect) {
    if barOnLeft {
        let inset = CGRect(
            x: windowBounds.minX,
            y: windowBounds.minY,
            width: safeRect.minX - windowBounds.minX,
            height: windowBounds.height
        )
        let content = CGRect(
            x: safeRect.minX,
            y: safeRect.minY,
            width: tabBarContentProbeWidth,
            height: safeRect.height
        )
        return (inset, content)
    }
    let inset = CGRect(
        x: safeRect.maxX,
        y: windowBounds.minY,
        width: windowBounds.maxX - safeRect.maxX,
        height: windowBounds.height
    )
    let content = CGRect(
        x: safeRect.maxX - tabBarContentProbeWidth,
        y: safeRect.minY,
        width: tabBarContentProbeWidth,
        height: safeRect.height
    )
    return (inset, content)
}

@MainActor
func savePNG(_ image: UIImage, named filename: String) {
    let url = SafeAreaLog.directory.appendingPathComponent(filename)
    guard let data = image.pngData() else { return }
    try? data.write(to: url)
}

func contrastingPixelCount(
    in image: UIImage,
    sampleRectInWindow: CGRect,
    channelThreshold: UInt8 = 60,
    sampleStep: Int? = nil
) throws -> Int {
    let bitmap = try DecodedWindowBitmap(image: image, contextLabel: "contrastingPixelCount")
    let scale = bitmap.scale
    let imgW = bitmap.width
    let imgH = bitmap.height
    let bytesPerPixel = 4

    let x0 = max(0, Int(floor(sampleRectInWindow.minX * scale)))
    let y0 = max(0, Int(floor(sampleRectInWindow.minY * scale)))
    let x1 = min(imgW, Int(ceil(sampleRectInWindow.maxX * scale)))
    let y1 = min(imgH, Int(ceil(sampleRectInWindow.maxY * scale)))
    try #require(x1 > x0 && y1 > y0, "contrastingPixelCount: sample rect empty after clamping to \(imgW)x\(imgH)")

    return try bitmap.withPixelBuffer { ptr, bytesPerRow in
        var histogram: [UInt32: Int] = [:]
        var samples: [(UInt8, UInt8, UInt8)] = []
        let step = max(1, sampleStep ?? Int(scale.rounded()))
        for y in stride(from: y0, to: y1, by: step) {
            for x in stride(from: x0, to: x1, by: step) {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let r = ptr[offset]
                let g = ptr[offset + 1]
                let b = ptr[offset + 2]
                let key = UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
                histogram[key, default: 0] += 1
                samples.append((r, g, b))
            }
        }
        let dominantKey = try #require(
            histogram.max(by: { $0.value < $1.value })?.key,
            "contrastingPixelCount: no pixels sampled"
        )
        let dr = UInt8((dominantKey >> 16) & 0xFF)
        let dg = UInt8((dominantKey >> 8) & 0xFF)
        let db = UInt8(dominantKey & 0xFF)

        var count = 0
        for (r, g, b) in samples {
            let diff = max(abs(Int(r) - Int(dr)), abs(Int(g) - Int(dg)), abs(Int(b) - Int(db)))
            if diff > Int(channelThreshold) { count += 1 }
        }
        return count
    }
}

enum SafeAreaLog {
    static var directory: URL { FileManager.default.temporaryDirectory }

    static var url: URL {
        directory.appendingPathComponent("duo-safe-area-measurements.txt")
    }

    static func write(lines: [String]) {
        guard !lines.isEmpty else { return }
        let payload = lines.joined(separator: "\n") + "\n"
        try? payload.write(to: url, atomically: true, encoding: .utf8)
    }
}

func orientationName(_ orientation: UIInterfaceOrientation) -> String {
    switch orientation {
    case .portrait: "portrait"
    case .portraitUpsideDown: "portraitUpsideDown"
    case .landscapeLeft: "landscapeLeft"
    case .landscapeRight: "landscapeRight"
    default: "unknown"
    }
}

let canvasRGB: (UInt8, UInt8, UInt8) = (247, 245, 240)
let canvasPixelTolerance: UInt8 = 3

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