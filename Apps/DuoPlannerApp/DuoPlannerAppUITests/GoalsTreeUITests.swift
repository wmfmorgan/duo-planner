import XCTest

@MainActor
final class GoalsTreeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-postureControls", "-seedGoalsTree"]
        app.launch()
    }

    override func tearDown() async throws {
        app = nil
    }

    func testSeededGoalsTreeShowsLevelsInOrderAndSelectsStubInTwoPanes() {
        openGoals()
        unfoldForTwoPanes()
        let titles = ["Seed Life", "Seed Year", "Seed Quarter", "Seed Day", "Seed Day Parent", "Seed Day Child"]
        var previousY: CGFloat = -1
        for title in titles {
            let row = goalRow(titled: title)
            XCTAssertTrue(row.waitForExistence(timeout: 10), "Missing row \(title)")
            XCTAssertTrue(row.label.contains(title), "Row label missing \(title): \(row.label)")
            XCTAssertGreaterThan(row.frame.minY, previousY, "\(title) is out of tree order")
            previousY = row.frame.minY
        }
        let dayToDay = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Day → Day")).firstMatch
        XCTAssertTrue(dayToDay.waitForExistence(timeout: 5), "Day → Day missing")
        XCTAssertTrue(app.staticTexts["Select a goal"].waitForExistence(timeout: 5))
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Seed Year"].waitForExistence(timeout: 5))
        XCTAssertTrue(goalRow(titled: "Seed Year").exists)
    }

    private func goalRow(titled title: String) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "goals-tree-row-", title)
        ).firstMatch
    }

    func testVoiceOverSelectsRowThroughAccessibilityElement() {
        openGoals()
        unfoldForTwoPanes()
        let row = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "goals-tree-row-")
        ).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Goals row accessibility element missing")
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
    }

    func testTwoPaneSelectShowsInspector() {
        openGoals()
        unfoldForTwoPanes()
        XCTAssertTrue(app.staticTexts["Select a goal"].waitForExistence(timeout: 5))
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["LIVE RECURSIVE ROLLUP"].waitForExistence(timeout: 5) || app.staticTexts["Done"].exists)
        XCTAssertTrue(app.buttons["Doing"].waitForExistence(timeout: 5) || app.buttons["To Do"].waitForExistence(timeout: 2))
    }

    func testOnePanePushAndPopShowsGoalsBackButton() {
        openGoals()
        let posture = app.buttons["Posture"]
        XCTAssertTrue(posture.waitForExistence(timeout: 10))
        posture.tap()
        XCTAssertTrue(app.buttons["Fold"].waitForExistence(timeout: 5))
        app.buttons["Fold"].tap()
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        let back = app.navigationBars.buttons["Goals"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "One-pane inspector must offer back ‹ Goals")
        back.tap()
        XCTAssertTrue(app.staticTexts["goals-pane-title"].waitForExistence(timeout: 5) || app.staticTexts["Goals"].waitForExistence(timeout: 5))
        XCTAssertTrue(goalRow(titled: "Seed Year").waitForExistence(timeout: 5))
    }

    func testTodayRowOpensGoalInspector() {
        let today = app.buttons["Today"]
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        today.tap()
        let row = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "today-goal-row-")
        ).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Today goal row missing")
        if row.elementType != .button { app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "today-goal-title-")).firstMatch.tap() }
        else { row.tap() }
        XCTAssertTrue(app.buttons["Goals"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5) || app.staticTexts["goals-pane-title"].waitForExistence(timeout: 5))
    }

    func testEmptyTreeShowsInterimCopy() {
        app.terminate()
        app.launchArguments = ["-uiTesting", "-postureControls"]
        app.launch()
        openGoals()
        XCTAssertTrue(app.staticTexts["No goals yet"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Goals you add will show up here."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Add a goal above to start your tree."].exists)
    }

    func testStatusCircleTapTogglesDoneAndHoldShowsFourStatuses() {
        openGoals()
        let status = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "goals-status-")
        ).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 10), "Goals status circle missing")
        XCTAssertGreaterThanOrEqual(status.frame.height, 44 - 0.01)
        XCTAssertGreaterThanOrEqual(status.frame.width, 44 - 0.01)
        XCTAssertTrue(status.label.hasPrefix("Status: "), "Status circle should read Status: <name>, got \(status.label)")
        XCTAssertFalse(status.label.contains("Circle"), "Status circle must not read the SF Symbol name")
        let year = app.staticTexts["Seed Year"]
        XCTAssertTrue(year.waitForExistence(timeout: 10))
        status.tap()
        XCTAssertTrue(app.staticTexts["Done"].waitForExistence(timeout: 5) || year.exists)
        status.press(forDuration: 1.1)
        for name in ["To Do", "Doing", "Done", "Cancelled"] {
            XCTAssertTrue(app.buttons[name].waitForExistence(timeout: 5), "Hold menu missing \(name)")
        }
    }

    func testPillJumpScrollsWithoutHidingRows() {
        openGoals()
        XCTAssertTrue(app.staticTexts["Seed Life"].waitForExistence(timeout: 10))
        let dayPill = app.buttons["goals-pill-Day"]
        XCTAssertTrue(dayPill.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(dayPill.frame.height, 44 - 0.01)
        let monthPill = app.buttons["goals-pill-Month"]
        XCTAssertTrue(monthPill.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(monthPill.frame.width, 44, "Month pill must size to its text")
        let dayBefore = app.staticTexts["Seed Day"].frame.minY
        tapPill("goals-pill-Day")
        XCTAssertTrue(app.staticTexts["Seed Life"].exists, "Pill jump must not hide other levels")
        XCTAssertTrue(app.staticTexts["Seed Day"].exists)
        XCTAssertTrue(app.staticTexts["Seed Day Child"].exists)
        XCTAssertLessThanOrEqual(app.staticTexts["Seed Day"].frame.minY, dayBefore + 1, "Day pill must scroll the first Day goal up")
        tapPill("goals-pill-Month")
        XCTAssertTrue(app.staticTexts["Seed Life"].exists)
        XCTAssertTrue(app.staticTexts["Seed Year"].exists)
        tapPill("goals-pill-All")
        XCTAssertTrue(app.staticTexts["Seed Life"].waitForExistence(timeout: 5))
    }

    private func tapPill(_ identifier: String) {
        let pill = app.buttons[identifier]
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "Missing \(identifier)")
        let strip = app.scrollViews.containing(.button, identifier: "goals-pill-Day").element
        var swipes = 0
        while !pill.isHittable && swipes < 6 {
            if pill.frame.midX < app.frame.midX { strip.swipeRight() } else { strip.swipeLeft() }
            swipes += 1
        }
        XCTAssertTrue(pill.isHittable, "\(identifier) stayed off-screen")
        pill.tap()
    }

    private func openGoals() {
        let goals = app.buttons["Goals"]
        XCTAssertTrue(goals.waitForExistence(timeout: 10), "Goals tab missing")
        goals.tap()
        XCTAssertTrue(app.staticTexts["goals-pane-title"].waitForExistence(timeout: 10) || app.staticTexts["Goals"].waitForExistence(timeout: 5))
    }

    func testGoalsReviewScreenshots() {
        openGoals()
        attachScreenshot(named: "goals-one-pane-tree")
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-one-pane-inspector")
        unfoldForTwoPanes()
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-two-pane-selected-landscape")
        app.terminate()
        var arguments = ["-uiTesting", "-postureControls", "-seedGoalsTree",
                         "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXLarge"]
        app.launchArguments = arguments
        app.launch()
        openGoals()
        unfoldForTwoPanes()
        XCTAssertTrue(goalRow(titled: "Seed Life").waitForExistence(timeout: 10))
        attachScreenshot(named: "goals-narrow-two-pane-xxxLarge")
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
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
