import XCTest

@MainActor
final class TodayRolloverUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app = nil
    }

    func testTwoPaneRolloverVoiceOverIsStaticSummary() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()

        let count = app.staticTexts["today-rollover-count"]
        let banner = app.staticTexts["today-rollover-banner"]
        XCTAssertTrue(count.waitForExistence(timeout: 10), "Rollover count accessibility element missing")
        XCTAssertTrue(banner.waitForExistence(timeout: 10), "Rollover banner accessibility element missing")
        XCTAssertEqual(count.label, "2 unfinished goals rolled over")
        XCTAssertEqual(banner.label, "2 unfinished goals rolled over")
        XCTAssertEqual(count.elementType, .staticText)
        XCTAssertEqual(banner.elementType, .staticText)
        XCTAssertFalse(app.buttons["today-rollover-count"].exists)
        XCTAssertFalse(app.buttons["today-rollover-banner"].exists)
        XCTAssertFalse(app.buttons["Review"].exists)
        XCTAssertGreaterThan(banner.frame.width, 0)
        let images = banner.descendants(matching: .image)
        let tree = "banner images: \(images.count)\n\(banner.debugDescription)\n\(app.debugDescription)"
        XCTAssertEqual(banner.elementType, .staticText, tree)
        XCTAssertEqual(banner.label, "2 unfinished goals rolled over", tree)
        XCTAssertFalse(banner.label.contains("clock.arrow.circlepath"), tree)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "clock.arrow.circlepath")).count,
            0,
            tree
        )
    }

    func testAccessibilitySideBySideHasOneCountInRightPane() {
        launchRollover(accessibilitySize: true)
        unfoldForTwoPanes()

        let matches = app.staticTexts.matching(identifier: "today-rollover-count")
        XCTAssertTrue(matches.element.waitForExistence(timeout: 10), "Rollover count accessibility element missing")
        XCTAssertEqual(matches.count, 1, "Accessibility side-by-side must expose exactly one Rollover count")

        let first = app.descendants(matching: .any)["spread-first"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "Left pane missing")
        let count = matches.element(boundBy: 0)
        XCTAssertEqual(count.label, "2 unfinished goals rolled over")
        XCTAssertGreaterThanOrEqual(
            count.frame.minX,
            first.frame.maxX - 1,
            "Rollover count must sit in the right pane, not the left pane"
        )
        XCTAssertFalse(app.buttons["today-rollover-count"].exists)
    }

    private func launchRollover(accessibilitySize: Bool) {
        var arguments = ["-uiTesting", "-seedRolloverReview", "-postureControls"]
        if accessibilitySize {
            arguments += [
                "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityExtraLarge",
            ]
        }
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(
            app.staticTexts["today-title"].waitForExistence(timeout: 10),
            "Today title missing after seeded launch"
        )
    }

    private func unfoldForTwoPanes() {
        let posture = app.buttons["Posture"]
        XCTAssertTrue(posture.waitForExistence(timeout: 10), "Posture control missing")
        posture.tap()
        let unfold = app.buttons["Unfold"]
        XCTAssertTrue(unfold.waitForExistence(timeout: 5), "Unfold posture action missing")
        unfold.tap()
    }
}
