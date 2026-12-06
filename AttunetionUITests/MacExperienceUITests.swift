#if os(macOS)
import XCTest

@MainActor
final class MacExperienceUITests: XCTestCase {
    func testWindowResizesBetweenTheLibraryAndCompactReminder() {
        let app = launch(populated: true)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        resize(window, width: 940, height: 650)
        let focusButton = app.buttons["mac-intention-focus"]
        XCTAssertTrue(focusButton.waitForExistence(timeout: 5), app.debugDescription)

        resize(window, width: 390, height: 310)
        let current = app.descendants(matching: .any)["mac-focus-intention"].firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(current.label, "Practice mindful listening")
        XCTAssertTrue(app.buttons["personalized-intentions"].exists)

        app.buttons["mac-open-library"].firstMatch.click()
        XCTAssertTrue(focusButton.waitForExistence(timeout: 5))
        resize(window, width: 940, height: 650)
        focusButton.click()
        XCTAssertTrue(app.buttons["mac-focus-sound"].waitForExistence(timeout: 5))

        app.buttons["mac-choose-focus"].firstMatch.click()
        let weekly = app.tableRows
            .matching(NSPredicate(format: "label CONTAINS %@", "Make time for movement"))
            .firstMatch
        XCTAssertTrue(weekly.waitForExistence(timeout: 5), app.debugDescription)
        weekly.click()
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertEqual(current.label, "Make time for movement")
    }

    func testPersonalizedSuggestionsCanBeOpenedFromTheMainWindow() {
        let app = launch(populated: false)
        let generate = app.buttons["personalized-intentions"]
        XCTAssertTrue(generate.waitForExistence(timeout: 10), app.debugDescription)
        generate.click()

        let prompt = app.textViews["ai-intention-prompt"].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 5), app.debugDescription)
        let request = app.buttons["generate-intentions"]
        XCTAssertFalse(request.isEnabled)
        prompt.click()
        prompt.typeText("I want to be present when I share dinner with my family.")
        XCTAssertTrue(request.isEnabled)
        request.click()

        let decline = app.buttons["Not Now"]
        XCTAssertTrue(decline.waitForExistence(timeout: 5), app.debugDescription)
        decline.click()
        XCTAssertTrue(request.waitForExistence(timeout: 5))
        XCTAssertTrue(request.isEnabled)
        XCTAssertTrue((prompt.value as? String)?.contains("share dinner") == true)
    }

    private func launch(populated: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        if populated { app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1" }
        app.launch()
        return app
    }

    private func resize(_ window: XCUIElement, width: CGFloat, height: CGFloat) {
        let frame = window.frame
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let corner = origin.withOffset(CGVector(dx: frame.width - 2, dy: frame.height - 2))
        let newCorner = origin.withOffset(CGVector(dx: width - 2, dy: height - 2))
        corner.click(forDuration: 0.05, thenDragTo: newCorner)
    }
}
#endif
