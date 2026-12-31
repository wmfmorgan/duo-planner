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
        launchRollover()
        unfoldForTwoPanes()

        let bannerText = app.staticTexts["2 unfinished goals rolled over"]
        let review = app.buttons["today-rollover-review"]
        XCTAssertFalse(app.buttons["today-rollover-count"].waitForExistence(timeout: 2), "Narrow two-pane hides the Rollover pill when N>0")
        XCTAssertTrue(bannerText.waitForExistence(timeout: 10), "Rollover banner text missing")
        XCTAssertTrue(review.waitForExistence(timeout: 10), "Review button missing")
        XCTAssertEqual(review.label, "Review")
        XCTAssertEqual(review.elementType, .button)
        XCTAssertGreaterThan(bannerText.frame.width, 0)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "clock.arrow.circlepath")).count,
            0,
            app.debugDescription
        )
    }

    func testPillAndReviewOpenRolloverReview() {
        launchRollover()
        unfoldForTwoPanes()
        XCTAssertFalse(app.buttons["today-rollover-count"].waitForExistence(timeout: 2))
        let review = app.buttons["today-rollover-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        review.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
    }

    func testQuietPillOpensNothingToReview() {
        launchRollover(seed: false)
        unfoldForTwoPanes()
        let count = app.buttons["today-rollover-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertEqual(count.label, "Rollover")
        XCTAssertFalse(app.buttons["today-rollover-review"].exists)
        count.tap()
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
    }

    func testOnePanePillOpensRolloverReview() {
        launchRollover()
        let count = app.buttons["today-rollover-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["today-rollover-review"].exists)
        count.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
    }

    func testAccessibilitySideBySideHasOneCountInRightPane() {
        launchRollover(contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL")
        unfoldForTwoPanes()

        XCTAssertFalse(
            app.buttons["today-rollover-count"].waitForExistence(timeout: 2),
            "N>0 accessibility narrow two-pane must hide the header Rollover pill"
        )
        let bannerText = app.staticTexts["2 unfinished goals rolled over"]
        let review = app.buttons["today-rollover-review"]
        XCTAssertTrue(bannerText.waitForExistence(timeout: 10), "Rollover banner text missing")
        XCTAssertTrue(review.waitForExistence(timeout: 10), "Review button missing")
        XCTAssertEqual(review.label, "Review")
        review.tap()
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()

        launchRollover(seed: false, contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL")
        unfoldForTwoPanes()
        let quiet = app.buttons["today-rollover-count"]
        let second = app.descendants(matching: .any)["spread-second"]
        XCTAssertTrue(second.waitForExistence(timeout: 10), "Right pane missing")
        let goalsScroll = app.scrollViews.containing(.button, identifier: "today-rollover-count").firstMatch
        for _ in 0..<12 where !(quiet.exists && quiet.isHittable && quiet.frame.minY >= second.frame.minY - 1 && quiet.frame.maxY <= second.frame.maxY + 1) {
            if goalsScroll.exists {
                goalsScroll.swipeUp(velocity: .slow)
            } else {
                app.swipeUp()
            }
        }
        XCTAssertTrue(quiet.waitForExistence(timeout: 10), "Quiet Rollover button missing")
        XCTAssertEqual(app.buttons.matching(identifier: "today-rollover-count").count, 1)
        XCTAssertEqual(quiet.label, "Rollover")
        XCTAssertGreaterThanOrEqual(quiet.frame.height, 44 - 0.01)
        XCTAssertGreaterThanOrEqual(quiet.frame.minX, second.frame.minX - 1)
        XCTAssertLessThanOrEqual(quiet.frame.maxX, second.frame.maxX + 1)
        XCTAssertGreaterThanOrEqual(quiet.frame.minY, second.frame.minY - 1)
        XCTAssertLessThanOrEqual(quiet.frame.maxY, second.frame.maxY + 1)
        quiet.tap()
        XCTAssertTrue(app.staticTexts["Nothing to review"].waitForExistence(timeout: 5))
    }

    func testStatusTapTogglesGoalInNarrowTwoPaneAndOnePane() {
        assertStatusTapChangesGoal(twoPane: true)
        assertStatusTapChangesGoal(twoPane: false)
    }

    func testNarrowTwoPaneTitleTapDoesNotToggleStatus() {
        launchRollover()
        unfoldForTwoPanes()
        let goal = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "today-goal-row-", "UI Rolled 0")
        ).firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 10))
        let before = goal.label
        let title = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-goal-title-")
        ).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10), "Goal title missing")
        title.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5), "Title tap must open the Goals inspector")
        app.buttons["Today"].tap()
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        XCTAssertEqual(goal.label, before)
    }

    func testNarrowTwoPaneStatusTapEighteenPointsLeftOfCenterRegisters() {
        launchRollover()
        unfoldForTwoPanes()
        let status = firstGoalStatus()
        let goal = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "UI Rolled 0")).firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 10))
        let before = goal.label
        let origin = status.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        origin.withOffset(CGVector(dx: -18, dy: 0)).tap()
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        XCTAssertNotEqual(goal.label, before)
    }

    private func assertStatusTapChangesGoal(twoPane: Bool) {
        launchRollover()
        if twoPane { unfoldForTwoPanes() }
        let status = firstGoalStatus()
        let goal = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "UI Rolled 0")).firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 10))
        let before = goal.label
        status.tap()
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        XCTAssertNotEqual(goal.label, before)
    }

    private func firstGoalStatus() -> XCUIElement {
        let status = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-goal-status-")
        ).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 10), "Goal status control missing")
        XCTAssertTrue(status.label.hasPrefix("Status: "), "Today status circle should read Status: <name>, got \(status.label)")
        return status
    }

    func testNarrowTwoPaneVoiceOverReadsTitleStatusDomainThenProgress() {
        assertVoiceOverOrder(contentSizeCategory: nil)
        assertVoiceOverOrder(contentSizeCategory: "UICTContentSizeCategoryExtraExtraExtraLarge")
    }

    private func assertVoiceOverOrder(contentSizeCategory: String?) {
        launchRollover(contentSizeCategory: contentSizeCategory)
        unfoldForTwoPanes()
        let titleElement = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-goal-title-")
        ).firstMatch
        XCTAssertTrue(titleElement.waitForExistence(timeout: 10), "Goal title missing")
        let suffix = String(titleElement.identifier.dropFirst("today-goal-title-".count))
        let wanted = [
            "today-goal-title-\(suffix)",
            "today-goal-status-\(suffix)",
            "today-goal-domain-\(suffix)",
            "today-goal-progress-\(suffix)"
        ]
        let card = app.otherElements["today-goals-card"]
        let pool = card.exists ? card.descendants(matching: .any) : app.descendants(matching: .any)
        var order: [String] = []
        for index in 0..<pool.count {
            let identifier = pool.element(boundBy: index).identifier
            if wanted.contains(identifier) { order.append(identifier) }
        }
        XCTAssertEqual(order, wanted)
    }

    func testNarrowTwoPaneSliceATextStaysInsidePaneBounds() {
        assertSliceATextInsidePanes(contentSizeCategory: nil)
        assertSliceATextInsidePanes(contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL")
    }

    func testNarrowTwoPaneGoalAndEventTextStaysInsidePaneBounds() {
        assertSliceBTextInsidePanes(contentSizeCategory: nil)
        assertSliceBTextInsidePanes(contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL")
    }

    func testNarrowTwoPaneGoalAndEventVoiceOverKeepsFullCopy() {
        launchRollover(contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL")
        unfoldForTwoPanes()
        let title = app.staticTexts["UI Rolled 0"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "Goal title missing")
        XCTAssertFalse(title.label.contains("\u{2060}"))
        let health = app.staticTexts["Health"]
        if health.waitForExistence(timeout: 5) {
            XCTAssertEqual(health.label, "Health")
            XCTAssertFalse(health.label.contains("-"))
        }
        let row = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "UI Rolled 0")
        ).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("UI Rolled 0"))
        let percent = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", ".*%")).firstMatch
        if percent.waitForExistence(timeout: 5) {
            XCTAssertFalse(percent.label.contains("\n"))
            XCTAssertTrue(percent.label.contains("%"))
        }
        let events = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-event-")
        )
        if events.count > 0 {
            let event = events.element(boundBy: 0)
            XCTAssertTrue(event.label.contains("read-only Apple Calendar event"))
        }
    }

    func testAccessibilitySummaryRowsStackLabelThenCount() {
        launchRollover(
            presentReview: true,
            contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL"
        )
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        let card = app.descendants(matching: .any)["today-rollover-summary-card"]
        let keepingLabel = app.staticTexts["today-rollover-summary-keeping-label"]
        let movingLabel = app.staticTexts["today-rollover-summary-moving-label"]
        let cancelledLabel = app.staticTexts["today-rollover-summary-cancelled-label"]
        let keepingCount = app.staticTexts["today-rollover-summary-keeping-count"]
        let movingCount = app.staticTexts["today-rollover-summary-moving-count"]
        let cancelledCount = app.staticTexts["today-rollover-summary-cancelled-count"]
        let keepingDot = app.descendants(matching: .any)["today-rollover-summary-keeping-dot"]
        let movingDot = app.descendants(matching: .any)["today-rollover-summary-moving-dot"]
        let cancelledDot = app.descendants(matching: .any)["today-rollover-summary-cancelled-dot"]
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<12 where !(cancelledLabel.exists && cancelledCount.exists && cancelledLabel.isHittable) {
            scroll.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(keepingLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(movingLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(cancelledLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(keepingCount.waitForExistence(timeout: 5))
        XCTAssertTrue(movingCount.waitForExistence(timeout: 5))
        XCTAssertTrue(cancelledCount.waitForExistence(timeout: 5))
        XCTAssertTrue(keepingDot.waitForExistence(timeout: 5))
        XCTAssertTrue(movingDot.waitForExistence(timeout: 5))
        XCTAssertTrue(cancelledDot.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(keepingCount.frame.minY, keepingLabel.frame.maxY - 1)
        XCTAssertGreaterThan(movingCount.frame.minY, movingLabel.frame.maxY - 1)
        XCTAssertGreaterThan(cancelledCount.frame.minY, cancelledLabel.frame.maxY - 1)
        XCTAssertEqual(keepingCount.frame.minX, keepingLabel.frame.minX, accuracy: 1)
        XCTAssertEqual(movingCount.frame.minX, movingLabel.frame.minX, accuracy: 1)
        XCTAssertEqual(cancelledCount.frame.minX, cancelledLabel.frame.minX, accuracy: 1)
        let leading = card.frame.minX + 16
        XCTAssertEqual(keepingDot.frame.minX, leading, accuracy: 2)
        XCTAssertEqual(movingDot.frame.minX, leading, accuracy: 2)
        XCTAssertEqual(cancelledDot.frame.minX, leading, accuracy: 2)
        XCTAssertEqual(keepingLabel.frame.minX, movingLabel.frame.minX, accuracy: 1)
        XCTAssertEqual(keepingLabel.frame.minX, cancelledLabel.frame.minX, accuracy: 1)
        assertDotSitsOnFirstLine(dot: keepingDot, label: keepingLabel, count: keepingCount)
        assertDotSitsOnFirstLine(dot: movingDot, label: movingLabel, count: movingCount)
        assertDotSitsOnFirstLine(dot: cancelledDot, label: cancelledLabel, count: cancelledCount)
    }

    private func assertDotSitsOnFirstLine(dot: XCUIElement, label: XCUIElement, count: XCUIElement) {
        let firstLineBottom = label.frame.minY + min(label.frame.height, count.frame.height)
        XCTAssertGreaterThanOrEqual(dot.frame.midY, label.frame.minY - 1)
        XCTAssertLessThanOrEqual(dot.frame.midY, firstLineBottom + 1)
    }

    func testStaticCopyAccessibilityLabelsHaveNoWordJoiners() {
        launchRollover(seed: false)
        unfoldForTwoPanes()
        assertPlainLabel(app.descendants(matching: .any)["today-title"], "Today")
        let date = app.descendants(matching: .any)["today-date"]
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        XCTAssertFalse(date.label.contains("\u{2060}"))
        assertPlainLabel(app.descendants(matching: .any)["today-goals-header"], "TODAY'S GOALS (0)")
        assertPlainLabel(app.descendants(matching: .any)["today-tasks-header"], "TODAY'S TASKS")
        assertPlainLabel(app.staticTexts["No goals for today yet."], "No goals for today yet.")
        assertPlainLabel(app.staticTexts["Milk"], "Milk")
        assertPlainLabel(app.buttons["today-quick-add-button"], "Add goal")
        assertPlainLabel(app.buttons["today-connect-calendar"], "Connect Calendar")

        launchRollover()
        unfoldForTwoPanes()
        assertPlainLabel(app.descendants(matching: .any)["today-rollover-banner-text"], "2 unfinished goals rolled over")
        assertPlainLabel(app.buttons["today-rollover-review"], "Review")
    }

    private func assertPlainLabel(_ element: XCUIElement, _ expected: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(expected) missing")
        XCTAssertEqual(element.label, expected)
        XCTAssertFalse(element.label.contains("\u{2060}"))
    }

    func testSheetCancelLeavesSeededGoalsUnreviewed() {
        launchRollover(presentReview: true)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["today-title"].waitForExistence(timeout: 5))
        let second = app.descendants(matching: .any)["spread-second"]
        if second.waitForExistence(timeout: 2) {
            XCTAssertFalse(app.buttons["today-rollover-count"].exists)
            XCTAssertTrue(app.buttons["today-rollover-review"].waitForExistence(timeout: 5))
        } else {
            XCTAssertTrue(app.buttons["today-rollover-count"].waitForExistence(timeout: 5))
        }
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

    func testSheetHeaderVoiceOverReadsTitleWithoutClockSymbolName() {
        launchRollover(presentReview: true)
        let title = app.staticTexts["2 Unfinished Day Goals"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "clock.arrow.circlepath")).count,
            0
        )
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
        XCTAssertTrue(app.staticTexts["UNFINISHED PAST-DUE GOALS"].exists)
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
        let section = app.staticTexts["UNFINISHED PAST-DUE GOALS"]
        let keep = app.buttons.matching(NSPredicate(format: "label == %@", "Keep Today")).element(boundBy: 0)
        let tomorrow = app.buttons.matching(NSPredicate(format: "label == %@", "Tomorrow")).element(boundBy: 0)
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5))
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<4 where !section.waitForExistence(timeout: 1) {
            scroll.swipeUp()
        }
        XCTAssertTrue(section.waitForExistence(timeout: 5), "UNFINISHED section must be visible at accessibility size")
        XCTAssertGreaterThan(tomorrow.frame.minY, keep.frame.maxY, "Accessibility size must stack choice buttons vertically")
        attachScreenshot(named: "D14-AX")
    }

    func testMugatuScreenshotD14AXSummary() {
        launchRollover(
            presentReview: true,
            contentSizeCategory: "UICTContentSizeCategoryAccessibilityXL"
        )
        XCTAssertTrue(app.navigationBars["Rollover Review"].waitForExistence(timeout: 5))
        let summary = app.staticTexts["today-rollover-summary"]
        let scroll = app.scrollViews.firstMatch
        let window = app.windows.firstMatch.frame
        for _ in 0..<12 where !summaryIsOnScreen(summary, window: window) {
            scroll.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(summary.waitForExistence(timeout: 5), "today-rollover-summary must exist")
        XCTAssertTrue(
            summaryIsOnScreen(summary, window: window),
            "today-rollover-summary must sit inside the window"
        )
        attachScreenshot(named: "D14-AX-summary")
    }

    private func summaryIsOnScreen(_ summary: XCUIElement, window: CGRect) -> Bool {
        guard summary.exists else { return false }
        let frame = summary.frame
        return frame.height > 0 && frame.intersects(window)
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
        var arguments = ["-uiTesting", "-postureControls", "-stubTodayReminders"]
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

    private func assertSliceATextInsidePanes(contentSizeCategory: String?) {
        launchRollover(contentSizeCategory: contentSizeCategory)
        unfoldForTwoPanes()
        let first = app.descendants(matching: .any)["spread-first"]
        let second = app.descendants(matching: .any)["spread-second"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "Left pane missing")
        XCTAssertTrue(second.waitForExistence(timeout: 10), "Right pane missing")

        let title = app.descendants(matching: .any)["today-title"]
        assertFrameInsidePane(title, pane: first, name: "today-title")
        if contentSizeCategory != nil {
            XCTAssertLessThanOrEqual(title.frame.height, 64, "Today must stay on one line at AX XL narrow")
        }
        assertFrameInsidePane(app.descendants(matching: .any)["today-date"], pane: first, name: "today-date")

        let banner = app.staticTexts["2 unfinished goals rolled over"]
        if banner.waitForExistence(timeout: 5) {
            assertFrameInsidePane(banner, pane: second, name: "banner text")
        }
        let review = app.buttons["today-rollover-review"]
        if review.exists {
            assertFrameInsidePane(review, pane: second, name: "Review")
        }
        let field = app.descendants(matching: .any)["today-quick-add-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Quick-Add field missing")
        assertFrameInsidePane(field, pane: second, name: "Quick-Add field")
        let add = app.buttons["today-quick-add-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "Add button missing")
        assertFrameInsidePane(add, pane: second, name: "Add")

        if contentSizeCategory == nil {
            XCTAssertFalse(app.buttons["today-rollover-count"].exists, "Narrow two-pane hides the Rollover pill when N>0")
            assertFrameInsidePane(app.buttons["today-rollover-review"], pane: second, name: "Review")
        } else {
            XCTAssertFalse(app.buttons["today-rollover-count"].exists)
        }
    }

    private func assertSliceBTextInsidePanes(contentSizeCategory: String?) {
        launchRollover(contentSizeCategory: contentSizeCategory)
        unfoldForTwoPanes()
        let first = app.descendants(matching: .any)["spread-first"]
        let second = app.descendants(matching: .any)["spread-second"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "Left pane missing")
        XCTAssertTrue(second.waitForExistence(timeout: 10), "Right pane missing")

        let goalsScroll = app.scrollViews.containing(.staticText, identifier: "today-goals-header").firstMatch
        for title in ["UI Rolled 0", "UI Rolled 1"] {
            let label = app.staticTexts[title]
            for _ in 0..<12 where !(label.exists && label.isHittable) {
                if goalsScroll.exists { goalsScroll.swipeUp(velocity: .slow) } else { app.swipeUp() }
            }
            assertFrameInsidePane(label, pane: second, name: title)
        }
        let health = app.staticTexts["Health"]
        if health.waitForExistence(timeout: 5) {
            assertFrameInsidePane(health, pane: second, name: "Health")
            XCTAssertLessThanOrEqual(health.frame.height, 40, "Health pill must stay on one line")
        }
        let percents = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+%"))
        for index in 0..<percents.count {
            let percent = percents.element(boundBy: index)
            if percent.exists {
                assertFrameInsidePane(percent, pane: second, name: percent.label)
                XCTAssertLessThanOrEqual(percent.frame.height, 36, "\(percent.label) must stay on one line")
                XCTAssertFalse(percent.label.contains("\n"))
            }
        }
        let calendarScroll = app.scrollViews.containing(.any, identifier: "today-calendar-timeline").firstMatch
        let events = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-event-")
        )
        for index in 0..<events.count {
            let event = events.element(boundBy: index)
            for _ in 0..<8 where !(event.exists && event.isHittable) {
                if calendarScroll.exists { calendarScroll.swipeUp(velocity: .slow) } else { app.swipeUp() }
            }
            if event.exists {
                assertFrameInsidePane(event, pane: first, name: event.identifier)
            }
        }
        let field = app.descendants(matching: .any)["today-quick-add-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(field.frame.height, 44 - 0.01)
    }

    private func assertFrameInsidePane(_ element: XCUIElement, pane: XCUIElement, name: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(name) missing")
        let frame = element.frame
        let bounds = pane.frame
        XCTAssertGreaterThan(frame.width, 0, "\(name) has empty width")
        XCTAssertGreaterThanOrEqual(frame.minX, bounds.minX - 1, "\(name) crosses the pane leading edge")
        XCTAssertLessThanOrEqual(frame.maxX, bounds.maxX + 1, "\(name) crosses the pane trailing edge")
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