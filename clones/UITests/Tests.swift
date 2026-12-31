import XCTest

class LaunchCase: XCTestCase {
    func launchAndLook() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["ready"].waitForExistence(timeout: 120))
    }
}

final class FirstTests: LaunchCase { func testLaunch() { launchAndLook() } }
final class SecondTests: LaunchCase { func testLaunch() { launchAndLook() } }
final class ThirdTests: LaunchCase { func testLaunch() { launchAndLook() } }
