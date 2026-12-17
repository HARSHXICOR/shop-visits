import XCTest

final class RestartUITests: XCTestCase {
    /// The promise of the app, end to end: log with no signal, kill the app,
    /// reopen it, and the visit is there and syncs once signal is back.
    @MainActor
    func testVisitLoggedOfflineSurvivesRestartThenSyncs() {
        continueAfterFailure = false
        let shop = "Shop \(Int.random(in: 10_000...99_999))"
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "No signal", "-demoSignedIn", "NO"]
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
        XCTAssertTrue(app.buttons["Save visit"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        scroll(to: row(shop, status: "Not synced", in: app), in: app)
        attachScreenshot("offline")

        app.terminate()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "No signal", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        scroll(to: row(shop, status: "Not synced", in: app), in: app)

        app.terminate()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        scroll(to: row(shop, status: "", in: app), in: app)
        XCTAssertTrue(row(shop, status: "Synced", in: app).waitForExistence(timeout: 20))
        attachScreenshot("synced")
    }

    /// Log a follow-up, find it on Today, and clear it by visiting again.
    @MainActor
    func testFollowUpIsClearedByTheNextVisit() {
        continueAfterFailure = false
        let shop = "Follow \(Int.random(in: 10_000...99_999))"
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()

        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        app.buttons["Log visit"].tap()
        let name = app.textFields["Shop name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(shop + "\n")
        app.buttons["Follow up"].tap()
        attachScreenshot("followform")
        app.buttons["Save visit"].tap()

        allowIfAsked()
        let followUp = row(shop, status: "Due tomorrow", in: app)
        XCTAssertTrue(followUp.waitForExistence(timeout: 10))
        attachScreenshot("followups")

        app.buttons["Log visit"].tap()
        let suggestion = row(shop, status: "Follow-up", in: app)
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        attachScreenshot("offered")
        suggestion.tap()
        app.buttons["Order placed"].tap()
        attachScreenshot("chosen")
        app.buttons["Save visit"].tap()

        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 5))
        XCTAssertTrue(followUp.waitForNonExistence(timeout: 5))
    }

    /// An order with a price and a payment leaves a balance on the shop's page.
    @MainActor
    func testOrderAndPaymentLeaveABalance() {
        continueAfterFailure = false
        let shop = "Order \(Int.random(in: 10_000...99_999))"
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        app.buttons["Log visit"].tap()
        let name = app.textFields["Shop name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(shop + "\n")
        app.buttons["Order placed"].tap()

        let add = app.buttons["Add item"]
        scroll(to: add, in: app)
        add.tap()
        if app.buttons["New item"].waitForExistence(timeout: 2) { app.buttons["New item"].tap() }
        let item = app.textFields["Item"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
        item.typeText("Tea\n")
        let price = app.textFields["Price each, in rupees"]
        scroll(to: price, in: app)
        price.tap()
        price.typeText("120")
        let collected = app.textFields["Amount collected, in rupees"]
        scroll(to: collected, in: app)
        collected.tap()
        collected.typeText("50")
        attachScreenshot("order")
        app.buttons["Save visit"].tap()
        XCTAssertTrue(app.buttons["Save visit"].waitForNonExistence(timeout: 5))

        let saved = row(shop, status: "Collected", in: app)
        scroll(to: saved, in: app)
        attachScreenshot("today")
        saved.tap()
        XCTAssertTrue(app.staticTexts["₹70 owed"].waitForExistence(timeout: 5))
        attachScreenshot("shop")
    }

    /// The camera opens over the form, and closing it leaves the form as it was.
    @MainActor
    func testCameraReturnsToTheForm() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        app.buttons["Log visit"].tap()
        let name = app.textFields["Shop name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Camera shop\n")
        app.buttons["No order"].tap()
        scroll(to: app.buttons["Choose photo"], in: app)
        let take = app.buttons["Take photo"]
        try XCTSkipUnless(take.exists, "This device has no camera")
        take.tap()
        allowIfAsked()

        let shutter = app.descendants(matching: .any)["PhotoCapture"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 10))
        sleep(2) // long enough for the form to have closed, as it once did
        XCTAssertTrue(shutter.exists)
        attachScreenshot("camera")
        // The camera's own close button, at the bottom left.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.145, dy: 0.933)).tap()
        XCTAssertTrue(shutter.waitForNonExistence(timeout: 5))
        XCTAssertTrue(take.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Save visit"].isEnabled) // the name and outcome are still there
        attachScreenshot("aftercamera")
        discard(in: app)
    }

    /// A half-typed visit survives the app being killed.
    @MainActor
    func testHalfTypedVisitSurvivesRestart() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "YES", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        app.buttons["Log visit"].tap()
        let name = app.textFields["Shop name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Half typed\n")
        app.buttons["No order"].tap()
        sleep(2) // it is kept once typing pauses
        app.terminate()

        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 10))
        app.buttons["Log visit"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Half typed")
        XCTAssertTrue(app.buttons["Save visit"].isEnabled)
        attachScreenshot("draft")
        discard(in: app)

        app.buttons["Log visit"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertNotEqual(name.value as? String, "Half typed")
    }

    /// The first-run screen's choices shape the form, and Settings changes them.
    @MainActor
    func testFeaturesCanBeSwitchedOffAndOn() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-forceDemo", "YES", "-setUp-demo", "NO", "-signalMode", "Online", "-demoSignedIn", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Choose what you need"].waitForExistence(timeout: 10))
        attachScreenshot("firstrun")
        setPhotos(on: false, in: app)
        attachScreenshot("firstrunoff")
        app.buttons["Start"].tap()
        XCTAssertFalse(formOffersPhotos(in: app))

        app.buttons["Account"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        setPhotos(on: true, in: app)
        attachScreenshot("settings")
        app.buttons["Done"].tap()
        XCTAssertTrue(formOffersPhotos(in: app))

        // Deleting the demo account clears the phone and returns to sign-in.
        app.buttons["Account"].tap()
        app.buttons["Settings"].tap()
        let delete = app.buttons["Delete account"]
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        if !delete.exists || !delete.isHittable { app.swipeUp() }
        attachScreenshot("account")
        delete.tap()
        let alert = app.alerts["Delete your account?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        attachScreenshot("deleteconfirm")
        alert.buttons["Delete account"].tap()
        XCTAssertTrue(app.buttons["Try the demo"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func discard(in app: XCUIApplication) {
        app.buttons["Cancel"].tap()
        app.buttons["Discard"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Save visit"].waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func setPhotos(on isOn: Bool, in app: XCUIApplication) {
        let photos = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Photos'")).firstMatch
        XCTAssertTrue(photos.waitForExistence(timeout: 5))
        let value = isOn ? "1" : "0"
        // The row is one wide element; the switch itself is at its right edge.
        if photos.value as? String != value {
            photos.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        XCTAssertEqual(photos.value as? String, value)
    }

    @MainActor
    private func formOffersPhotos(in app: XCUIApplication) -> Bool {
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 5))
        app.buttons["Log visit"].tap()
        XCTAssertTrue(app.textFields["Shop name"].waitForExistence(timeout: 5))
        // The note comes after the photos, so reaching it means they were passed.
        let note = app.descendants(matching: .any)["Note, optional"].firstMatch
        var found = false
        for _ in 0..<8 where !found && !(note.exists && note.isHittable) {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            found = app.buttons["Choose photo"].exists
        }
        XCTAssertTrue(found || note.exists)
        found = found || app.buttons["Choose photo"].exists
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Save visit"].waitForNonExistence(timeout: 5))
        return found
    }

    /// Until the element is clear of the button pinned to the bottom, which
    /// would otherwise take the tap.
    @MainActor
    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        let save = app.buttons["Save visit"]
        let bar = save.exists ? save : app.buttons["Log visit"]
        func isClear() -> Bool {
            element.exists && element.isHittable && element.frame.maxY < bar.frame.minY
        }
        for _ in 0..<12 where !isClear() {
            // A short drag: a full swipe can carry the element past the screen.
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)))
        }
        XCTAssertTrue(isClear())
    }

    @MainActor
    private func allowIfAsked() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    @MainActor
    private func row(_ shop: String, status: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(
            status.isEmpty ? NSPredicate(format: "label CONTAINS %@", shop)
                : NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", shop, status)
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
