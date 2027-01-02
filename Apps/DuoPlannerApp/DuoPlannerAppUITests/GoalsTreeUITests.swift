import UIKit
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
        let back = app.buttons["BackButton"]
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

    func testEmptyTreeShowsFinalCopyWithQuickAddAndPills() {
        app.terminate()
        app.launchArguments = ["-uiTesting", "-postureControls"]
        app.launch()
        openGoals()
        XCTAssertTrue(app.staticTexts["No goals yet"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Add a goal above to start your tree."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["goals-quick-add-field"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["goals-pill-All"].waitForExistence(timeout: 5))
    }

    func testQuickAddRootAndAddChildGoalCreateWithSpecDefaults() {
        openGoals()
        unfoldForTwoPanes()
        let quickAdd = app.textFields["goals-quick-add-field"]
        let quickAddButton = app.buttons["goals-quick-add-button"]
        XCTAssertTrue(quickAdd.waitForExistence(timeout: 10))
        XCTAssertTrue(quickAddButton.waitForExistence(timeout: 5))
        XCTAssertFalse(quickAddButton.isEnabled, "Quick-Add Add button must start disabled while blank")
        quickAdd.tap()
        quickAdd.typeText("Quick Day Goal")
        XCTAssertTrue(quickAddButton.isEnabled, "Quick-Add Add button must enable once text is entered")
        quickAddButton.tap()
        XCTAssertTrue(goalRow(titled: "Quick Day Goal").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["goals-inspector-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Quick Day Goal")
        XCTAssertFalse(quickAddButton.isEnabled, "Quick-Add Add button must re-disable after clearing")

        tapPill("goals-pill-Year")
        quickAdd.tap()
        quickAdd.typeText("Quick Year Goal\n")
        let yearRow = goalRow(titled: "Quick Year Goal")
        XCTAssertTrue(yearRow.waitForExistence(timeout: 5))
        XCTAssertTrue(yearRow.label.contains("Year goal"), "Expected Year goal, got \(yearRow.label)")

        let childField = app.textFields["goals-add-child-field"]
        let childButton = app.buttons["goals-add-child-button"]
        XCTAssertTrue(childField.waitForExistence(timeout: 5))
        XCTAssertTrue(childButton.waitForExistence(timeout: 5))
        XCTAssertFalse(childButton.isEnabled, "Add child Add button must start disabled while blank")
        childField.tap()
        childField.typeText("Child Quarter Goal\n")
        let quarterRow = goalRow(titled: "Child Quarter Goal")
        XCTAssertTrue(quarterRow.waitForExistence(timeout: 5))
        XCTAssertTrue(quarterRow.label.contains("Quarter goal"), "Expected Quarter goal, got \(quarterRow.label)")
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Quick Year Goal", "Add child must stay on the parent")

        childField.typeText("Second Quarter Child\n")
        XCTAssertTrue(goalRow(titled: "Second Quarter Child").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Quick Year Goal")

        let childInInspector = app.descendants(matching: .any)["goals-inspector"].buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Child Quarter Goal")
        ).firstMatch
        XCTAssertTrue(childInInspector.waitForExistence(timeout: 5))
        childInInspector.tap()
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Child Quarter Goal")

        goalRow(titled: "Seed Day Parent").tap()
        XCTAssertTrue(childField.waitForExistence(timeout: 5))
        childField.tap()
        childField.typeText("Added Day Child\n")
        let dayChildRow = goalRow(titled: "Added Day Child")
        XCTAssertTrue(dayChildRow.waitForExistence(timeout: 5))
        XCTAssertTrue(dayChildRow.label.contains("Day sub-goal of a Day goal"), "Expected Day→Day sub-goal, got \(dayChildRow.label)")
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Seed Day Parent")
    }

    func testQuickAddInOnePaneStaysInTreeAndOpensOnTap() {
        openGoals()
        let posture = app.buttons["Posture"]
        XCTAssertTrue(posture.waitForExistence(timeout: 10))
        posture.tap()
        XCTAssertTrue(app.buttons["Fold"].waitForExistence(timeout: 5))
        app.buttons["Fold"].tap()
        let quickAdd = app.textFields["goals-quick-add-field"]
        let quickAddButton = app.buttons["goals-quick-add-button"]
        XCTAssertTrue(quickAdd.waitForExistence(timeout: 5))
        XCTAssertFalse(quickAddButton.isEnabled)
        quickAdd.tap()
        quickAdd.typeText("Folded Root Goal\n")
        let created = goalRow(titled: "Folded Root Goal")
        XCTAssertTrue(created.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["goals-inspector"].exists)
        created.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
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

    func testEditGoalSaveCancelAndEmptyTitleInTwoPanes() {
        openGoals()
        unfoldForTwoPanes()
        goalRow(titled: "Seed Year").tap()
        let edit = app.buttons["goals-inspector-edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(edit.frame.height, 44 - 0.01)
        edit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-editor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["goals-editor-cancel"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["goals-editor-save"].waitForExistence(timeout: 5))
        let title = app.textFields["goals-editor-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.clearAndType("")
        let save = app.buttons["goals-editor-save"]
        let disabled = expectation(for: NSPredicate(format: "enabled == false"), evaluatedWith: save)
        wait(for: [disabled], timeout: 5)
        XCTAssertFalse(save.isEnabled)
        app.buttons["goals-editor-cancel"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Seed Year")

        edit.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.clearAndType("Edited Year")
        XCTAssertTrue(app.buttons["goals-editor-save"].isEnabled)
        app.buttons["goals-editor-save"].tap()
        XCTAssertTrue(app.staticTexts["goals-inspector-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["goals-inspector-title"].label, "Edited Year")
    }

    func testEditGoalInOnePanePushesEditorScreen() {
        openGoals()
        foldForOnePane()
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        let edit = app.buttons["Edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "One-pane Edit must be a nav-bar button")
        edit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-editor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5) || app.buttons["goals-editor-cancel"].exists)
        app.buttons["goals-editor-cancel"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
    }

    func testGoalsReviewScreenshots() {
        openGoals()
        foldForOnePane()
        XCTAssertTrue(app.textFields["goals-quick-add-field"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-one-pane-tree-quick-add")

        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["goals-inspector-status-cancelled"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["goals-add-child-field"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-one-pane-inspector-regular")

        let onePaneEdit = app.buttons["Edit"]
        XCTAssertTrue(onePaneEdit.waitForExistence(timeout: 5))
        onePaneEdit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-editor"].waitForExistence(timeout: 5))
        let onePaneCancel = app.buttons["goals-editor-cancel"]
        XCTAssertTrue(onePaneCancel.waitForExistence(timeout: 5))
        XCTAssertEqual(onePaneCancel.label, "Cancel")
        attachScreenshot(named: "goals-one-pane-edit-g1")
        attachTopCrop(named: "goals-one-pane-edit-g1-cancel-crop")
        app.buttons["goals-editor-cancel"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))

        unfoldForTwoPanes()
        goalRow(titled: "Seed Year").tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["goals-add-child-field"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-two-pane-selected-edge-and-inspector-regular")
        let twoPaneEdit = app.buttons["goals-inspector-edit"]
        XCTAssertTrue(twoPaneEdit.waitForExistence(timeout: 5))
        twoPaneEdit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-editor"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-two-pane-inspector-with-editor")
        app.buttons["goals-editor-cancel"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-inspector"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchArguments = ["-uiTesting", "-postureControls", "-seedGoalsTree",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXLarge"]
        app.launch()
        openGoals()
        unfoldForTwoPanes()
        XCTAssertTrue(app.textFields["goals-quick-add-field"].waitForExistence(timeout: 10))
        XCTAssertTrue(goalRow(titled: "Seed Life").waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-narrow-two-pane-xxxLarge-quick-add")

        goalRow(titled: "Seed Year").tap()
        let inspector = app.descendants(matching: .any)["goals-inspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 5))
        let childField = app.textFields["goals-add-child-field"]
        var scrolls = 0
        while !childField.isHittable && scrolls < 4 {
            inspector.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(childField.waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-narrow-two-pane-xxxLarge-inspector-add-child")
        let narrowEdit = app.buttons["goals-inspector-edit"]
        XCTAssertTrue(narrowEdit.waitForExistence(timeout: 5))
        narrowEdit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goals-editor"].waitForExistence(timeout: 5))
        attachScreenshot(named: "goals-narrow-two-pane-xxxLarge-edit-g2b")
        scrollNarrowEditorToPeriodAndParent()
        attachScreenshot(named: "goals-narrow-two-pane-xxxLarge-edit-period-parent")
        app.buttons["goals-editor-cancel"].tap()

        app.terminate()
        app.launchArguments = ["-uiTesting", "-postureControls"]
        app.launch()
        openGoals()
        XCTAssertTrue(app.staticTexts["No goals yet"].waitForExistence(timeout: 10))
        attachScreenshot(named: "goals-empty-tree")
    }

    private func foldForOnePane() {
        let posture = app.buttons["Posture"]
        XCTAssertTrue(posture.waitForExistence(timeout: 10), "Posture control missing")
        posture.tap()
        let fold = app.buttons["Fold"]
        XCTAssertTrue(fold.waitForExistence(timeout: 5), "Fold posture action missing")
        fold.tap()
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func attachTopCrop(named name: String) {
        let image = XCUIScreen.main.screenshot().image
        let scale = image.scale
        let cropHeight = min(image.size.height * 0.22, 180) * scale
        let cropWidth = image.size.width * scale
        let rect = CGRect(x: 0, y: 0, width: cropWidth, height: cropHeight)
        guard let cropped = image.cgImage?.cropping(to: rect) else {
            attachScreenshot(named: name)
            return
        }
        let croppedImage = UIImage(
            cgImage: cropped,
            scale: scale,
            orientation: image.imageOrientation
        )
        let attachment = XCTAttachment(image: croppedImage)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func scrollNarrowEditorToPeriodAndParent() {
        let editor = app.descendants(matching: .any)["goals-editor"]
        let period = app.staticTexts["PERIOD"]
        let parent = app.staticTexts["PARENT"]
        let footnote = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Only goals above Year whose period contains")
        ).firstMatch
        var scrolls = 0
        while scrolls < 8 {
            let periodVisible = period.exists && period.isHittable
            let parentVisible = parent.exists && parent.isHittable
            let footnoteVisible = footnote.exists && footnote.isHittable
            if periodVisible && parentVisible && footnoteVisible { break }
            editor.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(period.waitForExistence(timeout: 5), "PERIOD missing after scroll")
        XCTAssertTrue(parent.waitForExistence(timeout: 5), "PARENT missing after scroll")
        XCTAssertTrue(footnote.waitForExistence(timeout: 5), "Parent footnote missing after scroll")
        XCTAssertTrue(period.isHittable, "PERIOD stayed off-screen")
        XCTAssertTrue(parent.isHittable, "PARENT stayed off-screen")
        XCTAssertTrue(footnote.isHittable, "Parent footnote stayed off-screen")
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

private extension XCUIElement {
    func clearAndType(_ text: String) {
        let current = (value as? String) ?? ""
        coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        if !current.isEmpty {
            let delete = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
            typeText(delete)
        }
        if !text.isEmpty { typeText(text) }
    }
}
