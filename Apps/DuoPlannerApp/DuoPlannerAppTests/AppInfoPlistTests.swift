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

@Test func builtAppDeclaresAllFourIPhoneOrientations() {
    let orientations = Bundle.main.object(forInfoDictionaryKey: "UISupportedInterfaceOrientations") as? [String]
    #expect(Set(orientations ?? []) == [
        "UIInterfaceOrientationPortrait",
        "UIInterfaceOrientationPortraitUpsideDown",
        "UIInterfaceOrientationLandscapeLeft",
        "UIInterfaceOrientationLandscapeRight",
    ])
}
