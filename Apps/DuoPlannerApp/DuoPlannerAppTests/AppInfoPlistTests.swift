import XCTest

final class AppInfoPlistTests: XCTestCase {
    func testUIBackgroundModesIncludesRemoteNotification() {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
        XCTAssertEqual(modes, ["remote-notification"])
    }
}
