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
        if let failureCount = testRun?.failureCount, failureCount > 0 {
            attachDebugArtifacts()
        }
        if XCUIDevice.shared.orientation != .portrait {
            XCUIDevice.shared.orientation = .portrait
        }
        app = nil
    }

    func testNormalLayoutTabTapsPortrait() {
        launchNormalLayout()
        setDeviceOrientation(landscape: false)
        runTabTapSequence()
    }

    func testNormalLayoutTabTapsLandscape() throws {
        try skipLandscapeOrientationTestsIfUnavailable()
        launchNormalLayout()
        setDeviceOrientation(landscape: true)
        runTabTapSequence()
    }

    func testHorizontalFoldTabTapsPortrait() {
        launchHorizontalFoldLayout()
        setDeviceOrientation(landscape: false)
        runTabTapSequence()
    }

    func testHorizontalFoldTabTapsLandscape() throws {
        try skipLandscapeOrientationTestsIfUnavailable()
        launchHorizontalFoldLayout()
        setDeviceOrientation(landscape: true)
        runTabTapSequence()
    }

    // MARK: - Shared flow

    private func skipLandscapeOrientationTestsIfUnavailable() throws {
        guard #available(iOS 27.3, *) else {
            throw XCTSkip("The iPhone Duo simulator ignores XCUIDevice orientation on iOS 27.1, see appium/appium#22857")
        }
    }

    private func launchNormalLayout() {
        app.launch()
        waitForActiveTabScreen(.today)
        assertTodayHeaderAccessibilityReadingOrder()
    }

    private func launchHorizontalFoldLayout() {
        app.launchArguments = ["-postureControls"]
        app.launch()
        waitForActiveTabScreen(.today)
        selectHorizontalPosture()
    }

    private func runTabTapSequence() {
        let tapOrder: [Tab] = [.goals, .tasks, .vision, .today]
        var previous: Tab = .today
        for tab in tapOrder {
            tapTab(tab, leaving: previous)
            previous = tab
        }
    }

    private func selectHorizontalPosture() {
        let postureButton = app.buttons["Posture"]
        XCTAssertTrue(postureButton.waitForExistence(timeout: 10), "Posture control missing")
        XCTAssertTrue(postureButton.isHittable, "Posture control must be hittable")
        postureButton.tap()

        let horizontal = app.buttons["Horizontal"]
        XCTAssertTrue(horizontal.waitForExistence(timeout: 5), "Horizontal posture action missing")
        XCTAssertTrue(horizontal.isHittable, "Horizontal posture action must be hittable")
        horizontal.tap()

        let first = app.descendants(matching: .any)["spread-first"]
        let second = app.descendants(matching: .any)["spread-second"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "Spread panes missing")
        XCTAssertTrue(second.exists, "Second pane missing")
        XCTAssertLessThan(first.frame.maxY, second.frame.minY, "Horizontal fold did not stack the panes")
    }

    private func tapTab(_ tab: Tab, leaving previous: Tab) {
        let button = app.buttons[tab.title]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Tab button \"\(tab.title)\" missing")
        XCTAssertTrue(button.isHittable, "Tab button \"\(tab.title)\" must be hittable")
        button.tap()
        waitForActiveTabScreen(tab)

        let previousScreen = tabScreen(previous)
        if previousScreen.exists {
            XCTAssertFalse(
                previousScreen.isHittable,
                "Previous tab screen \"\(previous.title)\" should not be hittable after switching to \"\(tab.title)\""
            )
        }
    }

    private func tabScreen(_ tab: Tab) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: tab.screenIdentifier).firstMatch
    }

    private func assertTodayHeaderAccessibilityReadingOrder() {
        let title = app.staticTexts["today-title"]
        let date = app.staticTexts["today-date"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "Today title accessibility element missing")
        XCTAssertTrue(date.waitForExistence(timeout: 10), "Today date accessibility element missing")
        XCTAssertLessThanOrEqual(
            title.frame.maxY,
            date.frame.minY + 1,
            "Title should precede date in VoiceOver reading order"
        )
    }

    private func waitForActiveTabScreen(_ tab: Tab, file: StaticString = #filePath, line: UInt = #line) {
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

    private func setDeviceOrientation(landscape: Bool) {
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