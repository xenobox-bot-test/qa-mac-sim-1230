import CoreGraphics
import XCTest

final class LanUITests: XCTestCase {
    private var host: String { ProcessInfo.processInfo.environment["LAN_HOST"] ?? "" }
    private var port: String { ProcessInfo.processInfo.environment["LAN_PORT"] ?? "" }

    override func setUp() { continueAfterFailure = false }

    private func dialogs() -> [String] {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.compactMap { $0[kCGWindowOwnerName as String] as? String }
            .filter { ["UserNotificationCenter", "CoreServicesUIAgent", "SecurityAgent", "universalAccessAuthWarn"].contains($0) }
    }

    private func screenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testRunnerReachesTheLocalNetwork() throws {
        let app = XCUIApplication()
        app.launch()
        let ready = expectation(description: "connected")
        var states: [String] = []
        let probe = LanProbe()
        probe.connect(host: host, port: try XCTUnwrap(UInt16(port))) { text, finished in
            states.append(text)
            print("LAN_RUNNER \(text)")
            if finished { ready.fulfill() }
        }
        let result = XCTWaiter.wait(for: [ready], timeout: 60)
        let shown = dialogs()
        print("LAN_RUNNER_RESULT states=\(states) dialogs=\(shown)")
        screenshot("runner")
        XCTAssertEqual(result, .completed, "\(states)")
        XCTAssertEqual(states.last, "ready")
        XCTAssertEqual(shown, [])
    }

    func testAppReachesTheLocalNetwork() {
        let app = XCUIApplication()
        app.launchEnvironment = ["LAN_HOST": host, "LAN_PORT": port]
        app.launch()
        let status = app.staticTexts["status"]
        let ready = expectation(for: NSPredicate(format: "value == 'ready' OR label == 'ready'"), evaluatedWith: status)
        let result = XCTWaiter.wait(for: [ready], timeout: 60)
        let shown = dialogs()
        print("LAN_APP_RESULT status=\(status.exists ? "\(status.value ?? "") \(status.label)" : "missing") dialogs=\(shown)")
        screenshot("app")
        XCTAssertEqual(result, .completed)
        XCTAssertEqual(shown, [])
    }
}
