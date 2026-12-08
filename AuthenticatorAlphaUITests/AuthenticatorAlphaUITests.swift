import XCTest

final class AuthenticatorAlphaUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor func testCustomAuthAndLocalAccountLifecycle() throws {
        let app = XCUIApplication()
        app.launch()
        if app.buttons["Return to welcome screen"].exists { app.buttons["Return to welcome screen"].tap() }
        if !app.buttons["Continue on this device"].exists && app.tabBars.buttons["Settings"].exists {
            app.tabBars.buttons["Settings"].tap()
            app.buttons["Return to welcome screen"].tap()
        }
        XCTAssertTrue(app.staticTexts["Welcome back."].waitForExistence(timeout: 10))
        app.buttons["Create account"].firstMatch.tap()
        XCTAssertTrue(app.secureTextFields["Re-enter your password"].exists)
        app.buttons["Sign in"].firstMatch.tap()
        app.swipeUp()
        app.buttons["Continue on this device"].tap()
        XCTAssertTrue(app.staticTexts["Your accounts"].waitForExistence(timeout: 5))
        app.buttons["Add account"].tap()
        app.buttons["Enter setup key"].tap()
        let service = app.textFields["e.g. Google, Microsoft, GitHub"]
        service.tap(); service.typeText("Alpha UI Test")
        let name = app.textFields["you@example.com"]
        name.tap(); name.typeText("test@example.com")
        let secret = app.secureTextFields["Enter the key from your account"]
        secret.tap(); secret.typeText("JBSWY3DPEHPK3PXP")
        app.swipeUp()
        app.buttons.matching(identifier: "Add account").allElementsBoundByIndex.last!.tap()
        XCTAssertTrue(app.staticTexts["Alpha UI Test"].waitForExistence(timeout: 5))
        app.buttons["Copy code for Alpha UI Test"].tap()
        XCTAssertTrue(app.staticTexts["Copied to clipboard"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Account dashboard"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["Alpha UI Test"].waitForExistence(timeout: 5))
        app.buttons["Manage Alpha UI Test"].tap()
        app.buttons["Remove account"].tap()
        app.buttons.matching(identifier: "Remove account").allElementsBoundByIndex.last!.tap()
        XCTAssertFalse(app.staticTexts["Alpha UI Test"].exists)
        app.tabBars.buttons["Security"].tap()
        XCTAssertTrue(app.staticTexts["Peace of mind."].exists)
    }
}
