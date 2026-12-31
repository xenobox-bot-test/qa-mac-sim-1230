import XCTest

class LaunchCase: XCTestCase {
    func launchAndLook() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["ready"].waitForExistence(timeout: 120))
    }
}

final class Launch01Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch02Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch03Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch04Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch05Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch06Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch07Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch08Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch09Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch10Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch11Tests: LaunchCase { func testLaunch() { launchAndLook() } }
final class Launch12Tests: LaunchCase { func testLaunch() { launchAndLook() } }
