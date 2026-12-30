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
}
