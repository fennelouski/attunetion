//
//  AttunetionUITests.swift
//  AttunetionUITests
//
//  Created by Nathan Fennel on 12/2/25.
//

import XCTest

final class AttunetionUITests: XCTestCase {

    @MainActor
    private func isolatedApp(populateLibrary: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        if populateLibrary { app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1" }
        return app
    }

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testOnboardingAndRelaunch() throws {
        let app = isolatedApp()
        app.launch()
        #if os(watchOS)
        let sample = "Practice gratitude daily"
        let choice = app.buttons[sample]
        XCTAssertTrue(choice.waitForExistence(timeout: 15), app.debugDescription)
        choice.tap()
        XCTAssertTrue(app.staticTexts[sample].waitForExistence(timeout: 15), app.debugDescription)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts[sample].waitForExistence(timeout: 15), app.debugDescription)
        #elseif os(macOS)
        XCTAssertTrue(app.buttons["New Intention"].waitForExistence(timeout: 15))
        #elseif os(visionOS)
        // First launch opens directly into the garden's empty home.
        XCTAssertTrue(app.staticTexts["A moment of stillness"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["stillwater-new"].exists)
        XCTAssertTrue(app.buttons["stillwater-enter"].isEnabled)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["stillwater-enter"].waitForExistence(timeout: 15), app.debugDescription)
        #else
        let idea = "Create something new"
        let choice = app.buttons[idea]
        XCTAssertTrue(choice.waitForExistence(timeout: 20), app.debugDescription)
        choice.tap()
        let save = app.buttons["first-save"]
        if !save.isHittable { app.swipeUp() }
        save.tap()
        XCTAssertTrue(app.buttons["new-intention"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts[idea].exists, app.debugDescription)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts[idea].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(save.exists)
        #endif
    }

    #if os(iOS)
    @MainActor
    func testStillwaterHomeAndTappableIntentionDetail() {
        let app = isolatedApp(populateLibrary: true)
        app.launch()
        let hero = app.buttons["intention-home-feature"]
        XCTAssertTrue(hero.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["intention-home-stillwater"].isHittable)
        captureStillwater("Landscape home", app)
        hero.tap()

        let focus = app.buttons["intention-enter-focus"]
        XCTAssertTrue(focus.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertFalse(app.buttons["send-intention-to-widgets"].exists, "An unwitnessed widget shouldn’t expose a send action")
        captureStillwater("Tappable intention details", app)
        focus.tap()
        let ripple = app.buttons["stillwater-focus-ripple"]
        XCTAssertTrue(ripple.waitForExistence(timeout: 8), app.debugDescription)
        ripple.tap()
        captureStillwater("Stillwater focus", app)
        app.buttons["stillwater-focus-close"].tap()
        XCTAssertTrue(focus.waitForExistence(timeout: 8), app.debugDescription)
    }

    @MainActor
    private func captureStillwater(_ label: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = label
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testSkipPersistsWhileEmpty() {
        let app = isolatedApp()
        app.launch()
        let skip = app.buttons["Skip"].firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 15), app.debugDescription)
        skip.tap()
        let create = app.buttons["new-intention"]
        XCTAssertTrue(create.waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(create.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(skip.exists)
    }

    @MainActor
    func testOwnIntentionAndNextFreeDay() {
        let app = isolatedApp()
        app.launch()
        let field = app.descendants(matching: .any)["first-draft"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15), app.debugDescription)
        if !field.isHittable { app.swipeUp() }
        field.tap()
        field.typeText("Walk in the park")
        let save = app.buttons["first-save"]
        if !save.isHittable { app.swipeUp() }
        save.tap()
        let create = app.buttons["new-intention"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Walk in the park"].exists, app.debugDescription)
        create.tap()
        let editor = app.textViews["intention-draft"]
        XCTAssertTrue(editor.waitForExistence(timeout: 10), app.debugDescription)
        editor.tap()
        editor.typeText("Read a book")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Read a book"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Walk in the park"].exists)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Walk in the park"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Read a book"].exists)
    }
    #endif

    #if os(iOS) || os(visionOS)
    @MainActor
    func testGuideFocusCarriesThroughWeekAndDay() throws {
        let app = isolatedApp()
        app.launch()
        if app.buttons["Skip"].firstMatch.waitForExistence(timeout: 2) {
            app.buttons["Skip"].firstMatch.tap()
        }
        let guide = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "how to create")).firstMatch
        XCTAssertTrue(guide.waitForExistence(timeout: 10))
        guide.tap()
        app.buttons["Get Started"].tap()
        app.buttons["Need Some Ideas?"].tap()
        app.buttons["Connection & Relationships"].tap()
        func containsValue(_ value: String) -> Bool {
            app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", value))
                .firstMatch.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(containsValue("Nurture meaningful relationships"))
        app.buttons["Continue"].tap()
        XCTAssertTrue(containsValue("Connect with friends and family"))
        app.buttons["Continue"].tap()
        XCTAssertTrue(containsValue("Show appreciation to someone I care about"))
        app.buttons["Continue"].tap()
        let seasonalIdeas = app.buttons["Quick ideas"].firstMatch
        #if os(visionOS)
        let guideContent = app.scrollViews.firstMatch
        #else
        let guideContent = app
        #endif
        for _ in 0..<5 where !seasonalIdeas.isHittable { guideContent.swipeUp() }
        seasonalIdeas.tap()
        app.buttons["Build a routine I can sustain"].tap()
        XCTAssertTrue(containsValue("Build a routine I can sustain"))
    }

    @MainActor
    func testManualCreationPersists() throws {
        let app = isolatedApp()
        app.launch()
        if app.buttons["Skip"].firstMatch.waitForExistence(timeout: 3) {
            app.buttons["Skip"].firstMatch.tap()
        }
        let create = app.buttons["New Intention"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 15), app.debugDescription)
        create.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 10), app.debugDescription)
        editor.tap()
        let intention = "Take time to listen"
        editor.typeText(intention)
        app.buttons["Save"].tap()
        app.terminate()
        app.launch()
        let saved = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", intention)
        ).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 15), app.debugDescription)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "Saved intention"
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor
    func testSearchKeepsFocusWithOneOrNoMatches() throws {
        let app = isolatedApp(populateLibrary: true)
        app.launch()
        #if os(visionOS)
        let library = app.buttons["stillwater-library"]
        XCTAssertTrue(library.waitForExistence(timeout: 15), app.debugDescription)
        library.tap()
        #endif
        let search = app.buttons["Search Intentions"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 15), app.debugDescription)
        search.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()

        func expectQuery(_ text: String) {
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", text), object: field)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 5), .completed, app.debugDescription)
        }

        field.typeText("curious")
        expectQuery("curious")
        XCTAssertTrue(app.staticTexts["Stay curious"].waitForExistence(timeout: 5), app.debugDescription)
        let filteredOut = app.staticTexts["Practice mindful listening"]
        let filtered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: filteredOut)
        XCTAssertEqual(XCTWaiter.wait(for: [filtered], timeout: 5), .completed, app.debugDescription)
        field.typeText("zzz")
        expectQuery("curiouszzz")
        XCTAssertFalse(app.staticTexts["Stay curious"].exists)
        XCTAssertTrue(search.exists)
    }

    #if os(iOS)
    @MainActor
    func testDeletingLastIntentionReturnsToOnboarding() throws {
        let app = isolatedApp()
        app.launch()

        let skip = app.buttons["Skip"].firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 10), app.debugDescription)
        if !skip.isHittable { app.swipeUp() }
        skip.tap()

        let create = app.buttons["new-intention"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), app.debugDescription)
        create.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 10), app.debugDescription)
        editor.tap()
        let intention = "Make a little room for quiet"
        editor.typeText(intention)
        app.buttons["Save"].tap()

        app.terminate()
        app.launch()
        let saved = app.staticTexts[intention].firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.buttons["first-save"].exists)
        saved.tap()

        let edit = app.buttons["Edit Intention"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10), app.debugDescription)
        edit.tap()
        let delete = app.buttons["Delete Intention"].firstMatch
        for _ in 0..<5 where !delete.isHittable { app.swipeUp() }
        XCTAssertTrue(delete.isHittable, app.debugDescription)
        delete.tap()
        app.alerts["Delete Intention"].buttons["Delete"].tap()

        let welcome = app.buttons["first-save"]
        XCTAssertTrue(welcome.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(saved.exists)
        app.terminate()
        app.launch()
        XCTAssertTrue(welcome.waitForExistence(timeout: 10), app.debugDescription)
    }

    @MainActor
    func testDeletingLocalDataReturnsToOnboarding() throws {
        let app = isolatedApp(populateLibrary: true)
        app.launch()

        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10), app.debugDescription)
        settings.tap()
        let localData = app.buttons["settings.section.localData"]
        XCTAssertTrue(localData.waitForExistence(timeout: 10), app.debugDescription)
        localData.tap()
        let delete = app.buttons["Delete Local Data"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10), app.debugDescription)
        delete.tap()
        app.alerts["Delete Local Data"].buttons["Delete"].tap()

        XCTAssertTrue(app.buttons["first-save"].waitForExistence(timeout: 10), app.debugDescription)
    }

    @MainActor
    func testWidgetGuideInSettings() throws {
        let app = isolatedApp(populateLibrary: true)
        app.launch()

        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10), app.debugDescription)
        settings.tap()
        let help = app.buttons["settings.section.aboutHelp"]
        XCTAssertTrue(help.waitForExistence(timeout: 5), app.debugDescription)
        help.tap()
        let guide = app.buttons["settings.widget-setup"]
        XCTAssertTrue(guide.waitForExistence(timeout: 5), app.debugDescription)
        if !guide.isHittable { app.swipeUp() }
        guide.tap()

        XCTAssertTrue(app.staticTexts["Keep your intention in view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Touch and hold an empty spot")).firstMatch.exists)

        app.buttons["widget-setup.step.2"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH %@", "Daily Intention.")).firstMatch.exists)
        app.buttons["widget-setup.step.3"].tap()
        XCTAssertTrue(app.staticTexts["Pick a size, tap Add Widget, then tap Done."].exists)

        app.buttons["Lock Screen"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Touch and hold the Lock Screen.")).firstMatch.exists)
        app.buttons["widget-setup.step.3"].tap()
        XCTAssertTrue(app.staticTexts["Tap the widget or drag it into the widget area. Close the picker, then tap Done."].exists)
    }

    @MainActor
    func testFrenchIntentionDetailsUseLocalizedLabels() throws {
        let app = isolatedApp()
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "store"
        app.launchEnvironment["ATTUNETION_TEST_SCENE"] = "detail"
        app.launchArguments = ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let details = app.descendants(matching: .any)["intention-details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 15), app.debugDescription)
        if !details.isHittable { app.swipeUp() }
        details.tap()
        XCTAssertTrue(app.staticTexts["Créée le"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Thème"].exists)
        XCTAssertTrue(app.staticTexts["Police"].exists)
    }

    @MainActor
    func testDraftSurvivesRotation() throws {
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        let app = isolatedApp(populateLibrary: true)
        app.launch()

        let create = app.buttons["new-intention"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 15), app.debugDescription)
        create.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8), app.debugDescription)
        editor.tap()
        editor.typeText("Keep a draft while rotating")
        let save = app.buttons["Save"].firstMatch

        for orientation: UIDeviceOrientation in [.landscapeLeft, .landscapeRight, .portrait] {
            device.orientation = orientation
            XCTAssertTrue(editor.waitForExistence(timeout: 8), app.debugDescription)
            XCTAssertEqual(editor.value as? String, "Keep a draft while rotating")
            XCTAssertTrue(save.exists && save.isEnabled, app.debugDescription)
        }
    }
    #endif
    #endif

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
