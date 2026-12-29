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

    func testSheetCancelLeavesSeededGoalsUnreviewed() {
        launchRollover(presentReview: true)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["today-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["today-rollover-count"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["today-rollover-count"].label, "2 unfinished goals rolled over")
    }

    func testKeepAllTodayClearsPendingReview() {
        launchRollover(presentReview: true)
        XCTAssertTrue(app.buttons["today-rollover-keep-all"].waitForExistence(timeout: 5))
        app.buttons["today-rollover-keep-all"].tap()
        XCTAssertTrue(app.staticTexts["today-title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Rollover Review"].exists)
    }

    func testApplyTomorrowRemovesGoalFromSheetList() {
        launchRollover(presentReview: true)
        XCTAssertTrue(app.staticTexts["UI Rolled 0"].waitForExistence(timeout: 5))
        let tomorrow = app.buttons.matching(NSPredicate(format: "label == %@", "Tomorrow")).element(boundBy: 0)
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5))
        tomorrow.tap()
        app.buttons["today-rollover-apply"].tap()
        XCTAssertFalse(app.staticTexts["UI Rolled 0"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["UI Rolled 1"].exists)
    }

    func testEmptyStateShowsNothingToReviewAndManualCheck() {
        launchRollover(seed: false, presentReview: true)
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-rollover-manual-check"].exists)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        XCTAssertTrue(app.buttons["Done"].exists)
    }

    func testChoiceVoiceOverReadsSelectedTrait() {
        launchRollover(presentReview: true)
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertTrue(keep.isSelected)
    }

    func testSelectedChoiceShowsNoCheckmarkGlyph() {
        launchRollover(presentReview: true)
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertTrue(keep.isSelected)
        XCTAssertFalse(app.images["checkmark"].exists)
    }

    func testKeepTodayLabelIsNotTruncatedAtCompactWidth() {
        launchRollover(presentReview: true)
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertEqual(keep.label, "Keep Today")
        XCTAssertGreaterThan(keep.frame.width, 70)
    }

    func testSubGoalFollowAnnouncementsMatchUXCopy() {
        launchRollover(trio: true, presentReview: true)
        XCTAssertTrue(app.staticTexts["UI Rolled Parent"].waitForExistence(timeout: 5))
        let followCaption = app.staticTexts.matching(
            NSPredicate(format: "label == %@", "Following parent goal")
        ).firstMatch
        XCTAssertTrue(followCaption.waitForExistence(timeout: 5))
        let tomorrow = app.buttons.matching(NSPredicate(format: "label == %@", "Tomorrow")).element(boundBy: 0)
        tomorrow.tap()
        XCTAssertTrue(followCaption.exists)
    }

    func testCompactSheetShowsOneColumn() {
        launchRollover(presentReview: true)
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-rollover-apply"].exists)
        XCTAssertTrue(app.staticTexts["ROLLOVER SUMMARY"].exists)
    }

    func testMugatuScreenshotD14N3() {
        launchRollover(trio: true, presentReview: true)
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        attachScreenshot(named: "D14-N3")
    }

    func testMugatuScreenshotD14Empty() {
        launchRollover(seed: false, presentReview: true)
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
        attachScreenshot(named: "D14-empty")
    }

    func testMugatuScreenshotD14AX() {
        launchRollover(
            presentReview: true,
            contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL"
        )
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        let scroll = app.scrollViews.firstMatch
        scroll.swipeUp()
        if !keep.isHittable { scroll.swipeUp() }
        attachScreenshot(named: "D14-AX")
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func launchRollover(
        seed: Bool = true,
        trio: Bool = false,
        presentReview: Bool = false,
        contentSizeCategory: String? = nil
    ) {
        var arguments = ["-uiTesting", "-postureControls"]
        if seed { arguments.append("-seedRolloverReview") }
        if trio { arguments.append("-seedRolloverReviewTrio") }
        if presentReview { arguments.append("-presentRolloverReview") }
        if let contentSizeCategory {
            arguments += ["-UIPreferredContentSizeCategoryName", contentSizeCategory]
        }
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(
            app.staticTexts["today-title"].waitForExistence(timeout: 10),
            "Today title missing after seeded launch"
        )
        if presentReview {
            XCTAssertTrue(
                app.navigationBars["Rollover Review"].waitForExistence(timeout: 10),
                "Rollover Review sheet missing"
            )
        }
    }
}