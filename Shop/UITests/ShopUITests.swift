import StoreKitTest
import XCTest

final class ShopUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func screenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func waitForStatus(_ app: XCUIApplication, _ wanted: String) {
        let status = app.staticTexts["status"]
        let matched = expectation(for: NSPredicate(format: "label == %@", wanted), evaluatedWith: status)
        let result = XCTWaiter.wait(for: [matched], timeout: 90)
        screenshot(wanted)
        XCTAssertEqual(result, .completed, "status is \(status.exists ? status.label : "missing")")
    }

    func testSchemeConfigurationLoadsTheProduct() {
        let app = XCUIApplication()
        app.launch()
        waitForStatus(app, "Pro 4.99")
    }

    func testSessionBuysOnScreen() throws {
        let session = try SKTestSession(configurationFileNamed: "Shop")
        session.disableDialogs = true
        session.clearTransactions()
        let app = XCUIApplication()
        app.launch()
        waitForStatus(app, "Pro 4.99")
        app.buttons["Buy"].tap()
        waitForStatus(app, "bought")
    }
}
