import Foundation
import Testing
import XCTest

final class AppInfoPlistTests: XCTestCase {
    func testUIBackgroundModesIncludesRemoteNotification() {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
        XCTAssertEqual(modes, ["remote-notification"])
    }

    func testUIUserInterfaceStyleIsLight() {
        let style = Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String
        XCTAssertEqual(style, "Light")
    }
}

@Test func builtAppDeclaresRemindersFullAccessUsage() {
    let reminder = Bundle.main.object(forInfoDictionaryKey: "NSRemindersFullAccessUsageDescription") as? String
    #expect(reminder == "Duo Planner shows your reminders due today and lets you check them off.")
    let calendar = Bundle.main.object(forInfoDictionaryKey: "NSCalendarsFullAccessUsageDescription") as? String
    #expect(calendar == "Duo Planner reads your calendar events to display them beside your daily and weekly goals. It never modifies your calendars.")
}

@Test func builtAppDeclaresAllFourIPhoneOrientations() {
    let orientations = Bundle.main.object(forInfoDictionaryKey: "UISupportedInterfaceOrientations") as? [String]
    #expect(Set(orientations ?? []) == [
        "UIInterfaceOrientationPortrait",
        "UIInterfaceOrientationPortraitUpsideDown",
        "UIInterfaceOrientationLandscapeLeft",
        "UIInterfaceOrientationLandscapeRight",
    ])
}
