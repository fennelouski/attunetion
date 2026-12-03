//
//  AttunetionUITests.swift
//  AttunetionUITests
//
//  Created by Nathan Fennel on 12/2/25.
//

import XCTest

final class AttunetionUITests: XCTestCase {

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
        let app = XCUIApplication()
        #if os(visionOS)
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        #endif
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
        XCTAssertTrue(app.staticTexts["A moment of stillness"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["stillwater-new"].exists)
        XCTAssertTrue(app.buttons["stillwater-enter"].isEnabled)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["stillwater-enter"].waitForExistence(timeout: 15), app.debugDescription)
        #else
        func advance(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 15), app.debugDescription)
            for _ in 0..<6 where !button.isHittable {
                app.swipeUp()
            }
            XCTAssertTrue(button.isHittable, app.debugDescription)
            button.tap()
        }
        advance("Get Started")
        advance("Continue")
        #if os(iOS)
        advance("Continue")
        #endif
        advance("Maybe Later")
        advance("Get Started")
        XCTAssertTrue(app.buttons["New Intention"].waitForExistence(timeout: 15), app.debugDescription)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["New Intention"].waitForExistence(timeout: 15), app.debugDescription)
        #endif
    }

    #if os(iOS) || os(visionOS)
    @MainActor
    func testGuideFocusCarriesThroughWeekAndDay() throws {
        let app = XCUIApplication()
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
        for _ in 0..<5 where !seasonalIdeas.isHittable { app.swipeUp() }
        seasonalIdeas.tap()
        app.buttons["Build a routine I can sustain"].tap()
        XCTAssertTrue(containsValue("Build a routine I can sustain"))
    }

    @MainActor
    func testManualCreationPersists() throws {
        let app = XCUIApplication()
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
    #endif

    #if os(visionOS)
    @MainActor
    func testSearchKeepsFocusWithOneOrNoMatches() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ATTUNETION_TEST_STORE"] = UUID().uuidString
        app.launchEnvironment["ATTUNETION_TEST_LIBRARY"] = "1"
        app.launch()
        let library = app.buttons["stillwater-library"]
        XCTAssertTrue(library.waitForExistence(timeout: 15), app.debugDescription)
        library.tap()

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
        let filteredOut = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: app.staticTexts["Practice mindful listening"]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [filteredOut], timeout: 5), .completed, app.debugDescription)
        field.typeText("zzz")
        expectQuery("curiouszzz")
        XCTAssertFalse(app.staticTexts["Stay curious"].exists)
        XCTAssertTrue(search.exists)
    }
    #endif

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
