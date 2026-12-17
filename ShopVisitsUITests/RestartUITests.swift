import XCTest

final class RestartUITests: XCTestCase {
    /// The promise of the app, end to end: log with no signal, kill the app,
    /// reopen it, and the visit is there and syncs once signal is back.
    @MainActor
    func testVisitLoggedOfflineSurvivesRestartThenSyncs() {
        continueAfterFailure = false
        let shop = "Shop \(Int.random(in: 10_000...99_999))"
        let app = XCUIApplication()
        app.launchArguments = ["-signalMode", "No signal", "-demoSignedIn", "NO"]
        app.launch()

        let demo = app.buttons["Try the demo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 10))
        attachScreenshot("signin")
        demo.tap()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 5))

        app.buttons["Log visit"].tap()
        let name = app.textFields["Shop name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(shop + "\n") // Done closes the keyboard
        app.buttons["Order placed"].tap()
        attachScreenshot("form")
        app.buttons["Save visit"].tap()
        XCTAssertTrue(row(shop, status: "Not synced", in: app).waitForExistence(timeout: 10))
        attachScreenshot("offline")

        app.terminate()
        app.launchArguments = ["-signalMode", "No signal", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(row(shop, status: "Not synced", in: app).waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments = ["-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(row(shop, status: "Synced", in: app).waitForExistence(timeout: 20))
        attachScreenshot("synced")
    }

    @MainActor
    private func row(_ shop: String, status: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", shop, status)
        ).firstMatch
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
