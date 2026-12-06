#if os(visionOS)
import UIKit
import XCTest

@MainActor
final class StillwaterUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testStoreScreenshots() async throws {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "store"
        app.launch()

        let home = app.staticTexts["stillwater-focus"]
        assertText("Be present", on: home)
        try await holdForCapture("01-stillwater-home")

        app.buttons["stillwater-enter"].tap()
        let begin = app.buttons["stillwater-begin"]
        XCTAssertTrue(begin.waitForExistence(timeout: 30), app.debugDescription)
        assertText("Be present", on: app.staticTexts["stillwater-garden-focus"])
        begin.tap()
        let pause = app.buttons["stillwater-pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10), app.debugDescription)
        try await holdForCapture("02-stillwater-garden")

        app.buttons["stillwater-garden-reminder"].tap()
        assertText("Be present", on: app.staticTexts["stillwater-reminder-focus"])
        assertGone(pause)
        try await holdForCapture("03-stillwater-reminder")
    }

    private func holdForCapture(_ name: String) async throws {
        // XCTest's screen attachment can be 1×1 on visionOS. The host captures
        // the composited scene with simctl io when this marker appears.
        NSLog("ATTUNETION_STORE_CAPTURE %@", name)
        try await Task.sleep(for: .seconds(10))
    }

    func testReflectionUsesChosenIntentionAndCanReturnAtAnyTime() {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1"
        app.launch()

        let homeFocus = app.staticTexts["stillwater-focus"]
        XCTAssertTrue(homeFocus.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertEqual(homeFocus.label, "Practice mindful listening")

        app.buttons["stillwater-choose"].tap()
        let alternate = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "stillwater-choice-", "Make time for movement")).firstMatch
        XCTAssertTrue(alternate.waitForExistence(timeout: 10), app.debugDescription)
        alternate.tap()
        XCTAssertEqual(homeFocus.label, "Make time for movement")

        let enter = app.buttons["stillwater-enter"]
        let begin = app.buttons["stillwater-begin"]
        enter.tap()
        XCTAssertTrue(begin.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertEqual(app.staticTexts["stillwater-garden-focus"].label, "Make time for movement")
        app.buttons["stillwater-hide"].tap()
        let show = app.buttons["stillwater-show"]
        XCTAssertTrue(show.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(begin.exists)
        show.tap()
        XCTAssertTrue(begin.waitForExistence(timeout: 10), app.debugDescription)
        let sound = app.buttons["stillwater-sound"]
        XCTAssertEqual(sound.label, "Sound off")
        sound.tap()
        XCTAssertEqual(sound.label, "Sound on")
        sound.tap()
        XCTAssertEqual(sound.label, "Sound off")

        let pause = app.buttons["stillwater-pause"]
        begin.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 10), app.debugDescription)
        pause.tap()
        let resume = app.buttons["stillwater-resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10), app.debugDescription)
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        app.buttons["stillwater-finish"].tap()
        let again = app.buttons["stillwater-again"]
        XCTAssertTrue(again.waitForExistence(timeout: 10), app.debugDescription)
        again.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 10), app.debugDescription)

        let home = app.buttons["stillwater-return"].firstMatch
        home.tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(enter.isEnabled)
        XCTAssertEqual(homeFocus.label, "Make time for movement")

        enter.tap()
        XCTAssertTrue(begin.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 20))
    }

    func testFrenchEmptyHomeAndGarden() {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()

        let enter = app.buttons["stillwater-enter"]
        XCTAssertTrue(enter.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertEqual(enter.label, "Entrer dans le jardin")
        XCTAssertEqual(app.staticTexts["stillwater-focus"].label, "Un instant de calme")

        enter.tap()
        let begin = app.buttons["stillwater-begin"]
        XCTAssertTrue(begin.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertEqual(begin.label, "Commencer")
        begin.tap()
        // Observe completion at the real duration, including the final cue.
        XCTAssertTrue(app.buttons["stillwater-again"].waitForExistence(timeout: 80), app.debugDescription)
        XCTAssertEqual(app.staticTexts["stillwater-cue"].label, "Reposez-vous ici")
        app.buttons["stillwater-return"].tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 20))
    }

    func testChosenIntentionReturnsToItsOriginAndPersistsUntilReset() {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1"
        app.launch()

        let current = "Practice mindful listening"
        let chosen = "Make time for movement"
        let homeFocus = app.staticTexts["stillwater-focus"]
        let reminderFocus = app.staticTexts["stillwater-reminder-focus"]
        let gardenFocus = app.staticTexts["stillwater-garden-focus"]
        assertText(current, on: homeFocus)

        app.buttons["stillwater-choose"].tap()
        let choice = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "stillwater-choice-", chosen
        )).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        choice.tap()
        assertText(chosen, on: homeFocus)

        app.buttons["stillwater-open-reminder"].tap()
        assertText(chosen, on: reminderFocus)
        assertGone(homeFocus)

        app.buttons["stillwater-reminder-enter"].tap()
        assertText(chosen, on: gardenFocus)
        assertGone(reminderFocus)
        app.buttons["stillwater-return"].tap()
        assertText(chosen, on: reminderFocus)
        assertGone(gardenFocus)
        XCTAssertFalse(homeFocus.exists)

        app.buttons["stillwater-reminder-home"].tap()
        assertText(chosen, on: homeFocus)
        assertGone(reminderFocus)
        // A new garden visit from home must reset the remembered return destination.
        app.buttons["stillwater-enter"].tap()
        assertText(chosen, on: gardenFocus)
        app.buttons["stillwater-return"].tap()
        assertText(chosen, on: homeFocus)
        assertGone(gardenFocus)
        XCTAssertFalse(reminderFocus.exists)

        app.terminate()
        app.launch()
        assertText(chosen, on: homeFocus)
        app.buttons["stillwater-choose"].tap()
        app.buttons["stillwater-follow-current"].tap()
        assertText(current, on: homeFocus)
        app.buttons["stillwater-open-reminder"].tap()
        assertText(current, on: reminderFocus)
    }

    func testFrenchEmptyGardenOpensTheRoomReminderDirectly() {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()

        let homeFocus = app.staticTexts["stillwater-focus"]
        let gardenFocus = app.staticTexts["stillwater-garden-focus"]
        let reminderFocus = app.staticTexts["stillwater-reminder-focus"]
        assertText("Un instant de calme", on: homeFocus)
        XCTAssertEqual(app.buttons["stillwater-open-reminder"].label, "Ouvrir le rappel")
        app.buttons["stillwater-enter"].tap()
        assertText("Un instant de calme", on: gardenFocus)

        let showReminder = app.buttons["stillwater-garden-reminder"]
        XCTAssertEqual(showReminder.label, "Afficher le rappel")
        showReminder.tap()
        assertText("Définissez votre première intention", on: reminderFocus)
        assertGone(gardenFocus)
        XCTAssertFalse(homeFocus.exists)
        XCTAssertEqual(app.buttons["stillwater-reminder-enter"].label, "Entrer dans le jardin")

        let openApp = app.buttons["stillwater-reminder-home"]
        XCTAssertEqual(openApp.label, "Ouvrir Attunetion")
        openApp.tap()
        assertText("Un instant de calme", on: homeFocus)
        assertGone(reminderFocus)
    }

    func testWidgetLinkOpensTheChosenReminderWhileRunningAndAfterTermination() async throws {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1"
        app.launch()

        let chosen = "Make time for movement"
        let homeFocus = app.staticTexts["stillwater-focus"]
        let reminderFocus = app.staticTexts["stillwater-reminder-focus"]
        assertText("Practice mindful listening", on: homeFocus)
        app.buttons["stillwater-choose"].tap()
        let week = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "stillwater-choice-", chosen
        )).firstMatch
        XCTAssertTrue(week.waitForExistence(timeout: 10))
        week.tap()
        assertText(chosen, on: homeFocus)

        let widgetURL = try XCTUnwrap(URL(string: "dailyintentions://reminder"))
        // XCUIApplication.open relaunches the target. Deliver the warm link from
        // the runner through Launch Services so the original app handles it.
        let delivery = expectation(description: "Launch Services delivered the widget link")
        UIApplication.shared.open(widgetURL, options: [:]) { accepted in
            XCTAssertTrue(accepted)
            delivery.fulfill()
        }
        if !reminderFocus.waitForExistence(timeout: 2) {
            let alerts = XCUIApplication(bundleIdentifier: "com.apple.RealityNotifications")
            let open = alerts.buttons["Open"].firstMatch
            XCTAssertTrue(open.waitForExistence(timeout: 8), alerts.debugDescription)
            open.tap()
        }
        await fulfillment(of: [delivery], timeout: 10)
        assertText(chosen, on: reminderFocus)
        assertGone(homeFocus)
        app.buttons["stillwater-reminder-home"].tap()
        assertText(chosen, on: homeFocus)

        app.terminate()
        app.open(widgetURL)
        assertText(chosen, on: reminderFocus)
        assertGone(homeFocus)
    }

    private func assertText(_ expected: String, on element: XCUIElement,
                            file: StaticString = #filePath, line: UInt = #line) {
        let matches = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND label == %@", expected),
            object: element
        )
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 30), .completed,
                       "Expected \(element) to display '\(expected)'.", file: file, line: line)
    }

    private func assertGone(_ element: XCUIElement,
                            file: StaticString = #filePath, line: UInt = #line) {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 10), .completed,
                       "The previous scene still exposes \(element).", file: file, line: line)
    }
}
#endif
