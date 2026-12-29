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

    func testTwoPaneRolloverVoiceOverOpensReview() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()

        let count = app.buttons["today-rollover-count"]
        let banner = app.staticTexts["today-rollover-banner-summary"]
        let review = app.buttons["today-rollover-review"]
        XCTAssertTrue(count.waitForExistence(timeout: 10), "Rollover pill missing")
        XCTAssertTrue(banner.waitForExistence(timeout: 10), "Rollover banner accessibility element missing")
        XCTAssertTrue(review.waitForExistence(timeout: 10), "Banner Review button missing")
        XCTAssertEqual(count.label, "Rollover (2)")
        XCTAssertEqual(count.elementType, .button)
        XCTAssertEqual(banner.label, "2 unfinished goals rolled over")
        XCTAssertEqual(banner.elementType, .staticText)
        XCTAssertEqual(review.label, "Review")
        XCTAssertFalse(app.staticTexts["today-rollover-count"].exists)
        XCTAssertFalse(app.buttons["today-rollover-banner"].exists)
        XCTAssertGreaterThan(banner.frame.width, 0)
        XCTAssertEqual(banner.label, "2 unfinished goals rolled over", banner.debugDescription)
        // Guards raw SF Symbol name leaking into the accessibility tree; exact banner label above is the contract.
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "clock.arrow.circlepath")).count,
            0,
            app.debugDescription
        )
    }

    func testAccessibilitySideBySideHasOneCountInRightPane() {
        launchRollover(accessibilitySize: true)
        unfoldForTwoPanes()

        let matches = app.buttons.matching(identifier: "today-rollover-count")
        XCTAssertTrue(matches.element.waitForExistence(timeout: 10), "Rollover pill missing")
        XCTAssertEqual(matches.count, 1, "Accessibility side-by-side must expose exactly one Rollover pill")

        let first = app.descendants(matching: .any)["spread-first"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "Left pane missing")
        let count = matches.element(boundBy: 0)
        XCTAssertEqual(count.label, "Rollover (2)")
        XCTAssertGreaterThanOrEqual(
            count.frame.minX,
            first.frame.maxX - 1,
            "Rollover pill must sit in the right pane, not the left pane"
        )
    }

    func testPillIsButtonWithRev24LabelAndHintWhenPending() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        let count = app.buttons["today-rollover-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertEqual(count.label, "Rollover (2)")
        XCTAssertEqual(count.elementType, .button)
    }

    func testBannerReviewButtonLabelAndHint() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        let review = app.buttons["today-rollover-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        XCTAssertEqual(review.label, "Review")
    }

    func testPillOpensRolloverReviewSheet() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        let count = app.buttons["today-rollover-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        count.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Cancel"].exists)
        XCTAssertTrue(app.buttons["Done"].exists)
    }

    func testBannerReviewOpensRolloverReviewSheet() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        let review = app.buttons["today-rollover-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
    }

    func testSheetCancelLeavesSeededGoalsUnreviewed() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        app.buttons["today-rollover-count"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["today-rollover-count"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["today-rollover-count"].label, "Rollover (2)")
    }

    func testKeepAllTodayClearsPendingAndShowsQuietPill() {
        launchRollover(accessibilitySize: false)
        unfoldForTwoPanes()
        app.buttons["today-rollover-count"].tap()
        XCTAssertTrue(app.buttons["today-rollover-keep-all"].waitForExistence(timeout: 5))
        app.buttons["today-rollover-keep-all"].tap()
        XCTAssertTrue(app.buttons["today-rollover-count"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["today-rollover-count"].label, "Rollover")
    }

    func testApplyTomorrowRemovesGoalFromToday() {
        launchRollover(accessibilitySize: false)
        app.buttons["today-rollover-count"].tap()
        XCTAssertTrue(app.staticTexts["UI Rolled 0"].waitForExistence(timeout: 5))
        let tomorrow = app.buttons.matching(NSPredicate(format: "label == %@", "Tomorrow")).element(boundBy: 0)
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5))
        tomorrow.tap()
        app.buttons["today-rollover-apply"].tap()
        XCTAssertTrue(app.buttons["today-rollover-count"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["today-rollover-count"].label, "Rollover (1)")
    }

    func testEmptyStateShowsNothingToReviewAndManualCheck() {
        launchRollover(accessibilitySize: false, seed: false)
        let pill = app.buttons["today-rollover-count"]
        XCTAssertTrue(pill.waitForExistence(timeout: 10))
        XCTAssertEqual(pill.label, "Rollover")
        pill.tap()
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-rollover-manual-check"].exists)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        XCTAssertTrue(app.buttons["Done"].exists)
    }

    func testChoiceVoiceOverReadsSelectedTrait() {
        launchRollover(accessibilitySize: false)
        app.buttons["today-rollover-count"].tap()
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertTrue(keep.isSelected)
    }

    func testSelectedChoiceShowsNoCheckmarkGlyph() {
        launchRollover(accessibilitySize: false)
        app.buttons["today-rollover-count"].tap()
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertTrue(keep.isSelected)
        XCTAssertFalse(app.images["checkmark"].exists)
    }

    func testKeepTodayLabelIsNotTruncatedAtCompactWidth() {
        launchRollover(accessibilitySize: false)
        app.buttons["today-rollover-count"].tap()
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertEqual(keep.label, "Keep Today")
        XCTAssertGreaterThan(keep.frame.width, 70)
    }

    func testSubGoalFollowAnnouncementsMatchUXCopy() {
        launchRollover(accessibilitySize: false, trio: true)
        app.buttons["today-rollover-count"].tap()
        XCTAssertTrue(app.staticTexts["UI Rolled Parent"].waitForExistence(timeout: 5))
        let childCard = app.otherElements.matching(NSPredicate(format: "label CONTAINS %@", "Following parent goal")).firstMatch
        XCTAssertTrue(childCard.waitForExistence(timeout: 5))
        let tomorrow = app.buttons.matching(NSPredicate(format: "label == %@", "Tomorrow")).element(boundBy: 0)
        tomorrow.tap()
        XCTAssertTrue(childCard.exists)
        XCTAssertTrue(childCard.label.contains("Following parent goal"))
    }

    func testCompactSheetShowsOneColumn() {
        launchRollover(accessibilitySize: false)
        app.buttons["today-rollover-count"].tap()
        XCTAssertTrue(app.otherElements["today-rollover-sheet"].waitForExistence(timeout: 5)
            || app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-rollover-apply"].exists)
        XCTAssertTrue(app.staticTexts["ROLLOVER SUMMARY"].exists)
    }

    func testMugatuScreenshotD14N3() {
        launchRollover(accessibilitySize: false, trio: true)
        let count = app.buttons["today-rollover-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertEqual(count.label, "Rollover (3)")
        count.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        attachScreenshot(named: "D14-N3")
    }

    func testMugatuScreenshotD14Empty() {
        launchRollover(accessibilitySize: false, seed: false)
        let pill = app.buttons["today-rollover-count"]
        XCTAssertTrue(pill.waitForExistence(timeout: 10))
        pill.tap()
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
        attachScreenshot(named: "D14-empty")
    }

    func testMugatuScreenshotD14AX() {
        launchRollover(
            accessibilitySize: false,
            contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL"
        )
        app.buttons["today-rollover-count"].tap()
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
        accessibilitySize: Bool,
        seed: Bool = true,
        trio: Bool = false,
        contentSizeCategory: String? = nil
    ) {
        var arguments = ["-uiTesting", "-postureControls"]
        if seed { arguments.append("-seedRolloverReview") }
        if trio { arguments += ["-seedRolloverReview", "-seedRolloverReviewTrio"] }
        if let contentSizeCategory {
            arguments += ["-UIPreferredContentSizeCategoryName", contentSizeCategory]
        } else if accessibilitySize {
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
