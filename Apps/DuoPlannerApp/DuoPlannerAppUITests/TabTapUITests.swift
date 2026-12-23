import UIKit
import XCTest

@MainActor
final class TabTapUITests: XCTestCase {
    private var app: XCUIApplication!

    private enum Tab: String, CaseIterable {
        case today, goals, tasks, vision

        var title: String {
            switch self {
            case .today: "Today"
            case .goals: "Goals"
            case .tasks: "Tasks"
            case .vision: "Vision"
            }
        }

        var screenIdentifier: String { "tab-\(rawValue)" }
    }

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        if testRun?.hasBeenSkipped == false, let failureCount = testRun?.failureCount, failureCount > 0 {
            attachDebugArtifacts()
        }
        XCUIDevice.shared.orientation = .portrait
        app = nil
    }

    func testNormalLayoutTabTaps() throws {
        app.launch()
        try waitForActiveTabScreen(.today)
        try exerciseTabTapsInPortraitAndLandscape()
    }

    func testHorizontalFoldTabTaps() throws {
        app.launchArguments = ["-postureControls"]
        app.launch()
        try waitForActiveTabScreen(.today)
        try selectHorizontalPosture()
        try exerciseTabTapsInPortraitAndLandscape()
    }

    // MARK: - Shared flow

    private func exerciseTabTapsInPortraitAndLandscape() throws {
        try setDeviceOrientation(landscape: false)
        try runTabTapSequence()
        try setDeviceOrientation(landscape: true)
        try runTabTapSequence()
    }

    private func runTabTapSequence() throws {
        let tapOrder: [Tab] = [.goals, .tasks, .vision, .today]
        var previous: Tab = .today
        for tab in tapOrder {
            try tapTab(tab, leaving: previous)
            previous = tab
        }
    }

    private func selectHorizontalPosture() throws {
        let postureButton = app.buttons["Posture"]
        XCTAssertTrue(postureButton.waitForExistence(timeout: 10), "Posture control missing")
        XCTAssertTrue(postureButton.isHittable, "Posture control must be hittable")
        postureButton.tap()

        let horizontal = app.buttons["Horizontal"]
        XCTAssertTrue(horizontal.waitForExistence(timeout: 5), "Horizontal posture action missing")
        XCTAssertTrue(horizontal.isHittable, "Horizontal posture action must be hittable")
        horizontal.tap()

        try waitForActiveTabScreen(.today)
    }

    private func tapTab(_ tab: Tab, leaving previous: Tab) throws {
        let button = tabBarButton(for: tab)
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Tab button \"\(tab.title)\" missing")
        XCTAssertTrue(button.isHittable, "Tab button \"\(tab.title)\" must be hittable")
        button.tap()
        try waitForActiveTabScreen(tab)

        let previousScreen = tabScreen(previous)
        if previousScreen.exists {
            XCTAssertFalse(
                previousScreen.isHittable,
                "Previous tab screen \"\(previous.title)\" should not be hittable after switching to \"\(tab.title)\""
            )
        }
    }

    private func tabBarButton(for tab: Tab) -> XCUIElement {
        let title = tab.title
        let buttons = app.buttons.matching(NSPredicate(format: "label == %@", title))
        let count = buttons.count
        if count <= 1 {
            return buttons.firstMatch
        }
        for index in 0..<count {
            let candidate = buttons.element(boundBy: index)
            if !isTabBarButton(candidate) {
                continue
            }
            return candidate
        }
        return buttons.firstMatch
    }

    /// Tab labels also appear in tab content (e.g. placeholder titles). Prefer the bar button.
    private func isTabBarButton(_ button: XCUIElement) -> Bool {
        guard button.exists else { return false }
        let frame = button.frame
        for tab in Tab.allCases {
            let screen = tabScreen(tab)
            guard screen.exists else { continue }
            let content = screen.frame
            if content.width > 1, content.height > 1, content.contains(frame) {
                return false
            }
        }
        return true
    }

    private func tabScreen(_ tab: Tab) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: tab.screenIdentifier).firstMatch
    }

    private func waitForActiveTabScreen(_ tab: Tab, file: StaticString = #filePath, line: UInt = #line) throws {
        let screen = tabScreen(tab)
        XCTAssertTrue(
            screen.waitForExistence(timeout: 10),
            "Expected \"\(tab.screenIdentifier)\" to appear",
            file: file,
            line: line
        )
        XCTAssertTrue(
            screen.isHittable,
            "Expected \"\(tab.screenIdentifier)\" to be hittable",
            file: file,
            line: line
        )
    }

    private func setDeviceOrientation(landscape: Bool) throws {
        let targetOrientation: UIDeviceOrientation = landscape ? .landscapeLeft : .portrait
        if XCUIDevice.shared.orientation == targetOrientation, windowMatchesOrientation(landscape: landscape) {
            return
        }

        XCUIDevice.shared.orientation = targetOrientation

        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if windowMatchesOrientation(landscape: landscape) {
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertTrue(
            windowMatchesOrientation(landscape: landscape),
            landscape ? "Landscape orientation not reached" : "Portrait orientation not reached"
        )
    }

    private func windowMatchesOrientation(landscape: Bool) -> Bool {
        let frame = app.windows.firstMatch.frame
        let width = frame.width
        let height = frame.height
        return landscape ? width > height : height >= width
    }

    private func attachDebugArtifacts() {
        let screenshot = XCUIScreen.main.screenshot()
        let imageAttachment = XCTAttachment(screenshot: screenshot)
        imageAttachment.lifetime = .keepAlways
        add(imageAttachment)

        let tree = app.debugDescription
        print("=== TabTapUITests accessibility tree ===\n\(tree)")
        let treeAttachment = XCTAttachment(string: tree)
        treeAttachment.name = "Accessibility Tree"
        treeAttachment.lifetime = .keepAlways
        add(treeAttachment)
    }
}