import XCTest

final class ProbeUITests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = false
    }

    private func record(_ line: String) {
        let url = URL(fileURLWithPath: "/tmp/probe-results.txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (old + line + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    func testTyping() {
        let text = "hello simulator"
        app.launch()
        let field = app.textFields["field"]
        XCTAssertTrue(field.waitForExistence(timeout: 60))
        let start = Date()
        field.tap()
        field.typeText(text)
        let full = NSPredicate(format: "value == %@", text)
        let done = XCTNSPredicateExpectation(predicate: full, object: field)
        let result = XCTWaiter().wait(for: [done], timeout: 60)
        record("typed \(result == .completed) \(Date().timeIntervalSince(start))")
        XCTAssertEqual(result, .completed)
    }

    func testLiveActivity() {
        app.launch()
        app.buttons["Start activity"].tap()
        let label = app.staticTexts["activity"]
        let changed = NSPredicate(format: "label != 'activity idle'")
        _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: label)], timeout: 30)
        record("live-activity \(label.label)")
        XCTAssertEqual(label.label, "activity active")
        XCUIDevice.shared.press(.home)
        let drawn = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Probe' AND NOT (elementType == %d)", XCUIElement.ElementType.icon.rawValue))
            .firstMatch.waitForExistence(timeout: 30)
        record("live-activity-drawn \(drawn)")
        if !drawn { record(springboard.debugDescription) }
        XCTAssertTrue(drawn)
    }

    func testWidgetRead() {
        app.launch()
        app.buttons["Read widgets"].tap()
        let label = app.staticTexts["widgets"]
        let changed = NSPredicate(format: "label != 'widgets idle'")
        _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: label)], timeout: 30)
        record("widget-read \(label.label)")
        XCTAssertTrue(label.label.hasPrefix("widgets ok"))
    }

    func testWidgetOnHomeScreen() {
        app.launch()
        XCUIDevice.shared.press(.home)
        let icon = springboard.icons["Probe"]
        XCTAssertTrue(icon.waitForExistence(timeout: 30))
        icon.press(forDuration: 1.5)
        let edit = springboard.buttons["Edit Home Screen"]
        XCTAssertTrue(edit.waitForExistence(timeout: 15), springboard.debugDescription)
        edit.tap()
        let menu = springboard.buttons["Edit"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15), springboard.debugDescription)
        menu.tap()
        let add = springboard.buttons["Add Widget"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 15), springboard.debugDescription)
        add.tap()
        let search = springboard.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 30), springboard.debugDescription)
        search.tap()
        search.typeText("Probe")
        let row = springboard.cells.matching(NSPredicate(format: "label CONTAINS 'Probe'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30), springboard.debugDescription)
        row.tap()
        let confirm = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 30), springboard.debugDescription)
        confirm.tap()
        let added = Date()
        let drawn = springboard.descendants(matching: .any)["Probe drawn"].waitForExistence(timeout: 180)
        record("widget-drawn \(drawn) \(Date().timeIntervalSince(added))")
        XCTAssertTrue(drawn, springboard.debugDescription)
    }

    func testAppIntent() {
        app.launch()
        let label = app.staticTexts["count"]
        let before = label.label
        app.buttons["Run intent"].tap()
        let changed = NSPredicate(format: "label != %@", before)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: label)], timeout: 30)
        record("app-intent \(result == .completed)")
        XCTAssertEqual(result, .completed)
    }

    func testSiriShortcut() {
        app.launch()
        let label = app.staticTexts["count"]
        let before = label.label
        XCUIDevice.shared.siriService.activate(voiceRecognitionText: "Count once in Probe")
        let changed = NSPredicate(format: "label != %@", before)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: label)], timeout: 45)
        record("siri-shortcut \(result == .completed)")
        if result != .completed {
            for id in ["com.apple.springboard", "com.apple.siri", "com.apple.SiriViewService"] {
                let screen = XCUIApplication(bundleIdentifier: id)
                record("\(id) state \(screen.state.rawValue)")
                if screen.state == .runningForeground { record(screen.debugDescription) }
            }
        }
        XCTAssertEqual(result, .completed)
    }
}
