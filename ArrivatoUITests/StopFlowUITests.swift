// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// The main paths through the app, driven as a person would: by what is on
/// screen. The app starts empty and search answers from a fixed list (see
/// `UITestMode`), so nothing here needs the network or a permission prompt.
final class StopFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // The offer to try the alert is made once per install; ask for it
        // every time so each run behaves the same.
        app.launchArguments = ["-uiTesting", "-hasOfferedAlertDemo", "NO"]
        app.launch()
    }

    private func assertAppears(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        // Generous: GitHub's runners are several times slower than a Mac.
        XCTAssertTrue(element.waitForExistence(timeout: 20), "\(what) did not appear", file: file, line: line)
    }

    /// The headline of the welcome screen, shown while there are no stops.
    private var welcome: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Doze off.")).firstMatch
    }

    /// "Add stop" may be offered in more than one place; any of them will do.
    private var addStopButton: XCUIElement { app.buttons["Add stop"].firstMatch }

    /// A text input found by its label or placeholder, whichever kind of
    /// field the screen uses for it.
    private func field(_ name: String) -> XCUIElement {
        let named = NSPredicate(format: "label == %@ OR placeholderValue == %@", name, name)
        for query in [app.textFields, app.searchFields, app.textViews] {
            let match = query.matching(named).firstMatch
            if match.exists { return match }
        }
        // Not on screen yet: wait on the kind it is today.
        return app.textFields.matching(named).firstMatch
    }

    /// Adds the stubbed station through search and returns to the list.
    private func addCentralStation() {
        addStopButton.tap()
        let search = field("Search for a stop or station")
        assertAppears(search, "The search field")
        search.tap()
        search.typeText("Central")

        let result = app.staticTexts["Test Central Station"]
        assertAppears(result, "The search result")
        result.tap()

        let name = field("Name")
        assertAppears(name, "The stop editor")
        XCTAssertEqual(name.value as? String, "Test Central Station")
        app.buttons["Save"].tap()

        let offer = app.alerts["Try the alert now?"]
        assertAppears(offer, "The offer to try the alert")
        offer.buttons["Not now"].tap()
    }

    func testStartsEmptyAndOffersTheNextSteps() {
        assertAppears(welcome, "The welcome screen")
        XCTAssertTrue(addStopButton.exists)
        XCTAssertTrue(app.buttons["Try the alert"].exists)
    }

    func testAddingAStopFromSearchShowsItInTheList() {
        assertAppears(welcome, "The welcome screen")
        addCentralStation()

        assertAppears(app.staticTexts["Test Central Station"], "The saved stop")
        XCTAssertFalse(welcome.exists)
    }

    func testSearchWithNoMatchSaysSoAndStillOffersTheMap() {
        addStopButton.tap()
        let search = field("Search for a stop or station")
        assertAppears(search, "The search field")
        search.tap()
        search.typeText("Nowhere")

        let noResults = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "No Results")).firstMatch
        assertAppears(noResults, "The no-results message")
        XCTAssertTrue(app.buttons["Choose on the map"].exists)
    }

    func testRenamingAStop() {
        addCentralStation()
        app.staticTexts["Test Central Station"].tap()

        let name = field("Name")
        assertAppears(name, "The stop editor")
        // The end of the field, so the text is appended wherever the middle falls.
        name.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        name.typeText(" North")
        app.buttons["Save"].tap()

        assertAppears(app.staticTexts["Test Central Station North"], "The renamed stop")
    }

    func testDeletingAStopBringsBackTheWelcome() {
        addCentralStation()
        let row = app.staticTexts["Test Central Station"]
        assertAppears(row, "The saved stop")

        row.swipeLeft()
        let delete = app.buttons["Delete"]
        assertAppears(delete, "The delete button")
        delete.tap()

        assertAppears(welcome, "The welcome screen")
    }

    func testSwitchingAStopOffInTheList() {
        addCentralStation()
        let alert = app.switches["Alert for Test Central Station"]
        assertAppears(alert, "The switch of the saved stop")
        XCTAssertEqual(alert.value as? String, "1")

        // The middle of the element is not always the middle of the control.
        alert.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).tap()

        let isOff = expectation(for: NSPredicate(format: "value == %@", "0"), evaluatedWith: alert)
        wait(for: [isOff], timeout: 10)
        XCTAssertFalse(app.buttons["Save"].exists, "The switch opened the stop")
    }

    func testTryTheAlertExplainsTheTestBeforeStartingIt() {
        app.buttons["Try the alert"].tap()
        assertAppears(app.buttons["Start the test"], "The test's start button")
        let checklist = app.staticTexts["Is this phone ready?"]
        if !checklist.waitForExistence(timeout: 2) { app.swipeUp() }
        assertAppears(checklist, "The readiness checklist")

        app.buttons["Close"].tap()
        assertAppears(welcome, "The welcome screen")
    }
}
