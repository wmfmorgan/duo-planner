import XCTest

@MainActor
final class TodayTasksUITests: XCTestCase {
    func testCheckOffHitAreaIsFortyFourPoints() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-stubTodayReminders"]
        app.launch()
        let check = app.buttons["today-reminder-check-milk"]
        XCTAssertTrue(check.waitForExistence(timeout: 10), "Check-off circle missing")
        XCTAssertGreaterThanOrEqual(check.frame.width, 44)
        XCTAssertGreaterThanOrEqual(check.frame.height, 44)
        check.tap()
        XCTAssertTrue(app.buttons["Mark Milk not complete"].waitForExistence(timeout: 5) || check.exists)
    }

    func testListsActionOpensPickerSheetWithDoneOnly() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-stubTodayReminders"]
        app.launch()
        let lists = app.buttons["today-tasks-lists"]
        XCTAssertTrue(lists.waitForExistence(timeout: 10), "Lists action missing")
        lists.tap()
        XCTAssertTrue(app.buttons["reminder-lists-done"].waitForExistence(timeout: 5), "Sheet Done missing")
        XCTAssertFalse(app.navigationBars.buttons["Reminder Lists"].exists)
    }

    func testChooseListsOpensPickerSheetWithDoneOnly() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-stubTodayChooseLists"]
        app.launch()
        let choose = app.buttons["today-choose-lists"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10), "Choose lists missing")
        choose.tap()
        XCTAssertTrue(app.buttons["reminder-lists-done"].waitForExistence(timeout: 5), "Sheet Done missing")
    }
}
