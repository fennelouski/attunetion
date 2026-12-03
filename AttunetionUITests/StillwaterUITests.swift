#if os(visionOS)
import XCTest

@MainActor
final class StillwaterUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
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
}
#endif
