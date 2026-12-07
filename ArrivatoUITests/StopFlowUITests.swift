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

    /// Adds the stubbed station through search and returns to the list.
    private func addCentralStation() {
        app.buttons["Add stop"].tap()
        let search = app.textFields["Search for a stop or station"]
        assertAppears(search, "The search field")
        search.tap()
        search.typeText("Central")

        let result = app.staticTexts["Test Central Station"]
        assertAppears(result, "The search result")
        result.tap()

        let name = app.textFields["Name"]
        assertAppears(name, "The stop editor")
        XCTAssertEqual(name.value as? String, "Test Central Station")
        app.buttons["Save"].tap()

        let offer = app.alerts["Try the alert now?"]
        assertAppears(offer, "The offer to try the alert")
        offer.buttons["Not now"].tap()
    }

    func testStartsEmptyAndOffersTheNextSteps() {
        assertAppears(app.staticTexts["No stops yet"], "The empty state")
        XCTAssertTrue(app.buttons["Add stop"].exists)
        XCTAssertTrue(app.buttons["Try the alert"].exists)
    }

    func testAddingAStopFromSearchShowsItInTheList() {
        assertAppears(app.staticTexts["No stops yet"], "The empty state")
        addCentralStation()

        assertAppears(app.staticTexts["Test Central Station"], "The saved stop")
        XCTAssertFalse(app.staticTexts["No stops yet"].exists)
    }

    func testSearchWithNoMatchSaysSoAndStillOffersTheMap() {
        app.buttons["Add stop"].tap()
        let search = app.textFields["Search for a stop or station"]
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

        let name = app.textFields["Name"]
        assertAppears(name, "The stop editor")
        // The end of the field, so the text is appended wherever the middle falls.
        name.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        name.typeText(" North")
        app.buttons["Save"].tap()

        assertAppears(app.staticTexts["Test Central Station North"], "The renamed stop")
    }

    func testDeletingAStopBringsBackTheEmptyState() {
        addCentralStation()
        let row = app.staticTexts["Test Central Station"]
        assertAppears(row, "The saved stop")

        row.swipeLeft()
        let delete = app.buttons["Delete"]
        assertAppears(delete, "The delete button")
        delete.tap()

        assertAppears(app.staticTexts["No stops yet"], "The empty state")
    }

    func testTryTheAlertExplainsTheTestBeforeStartingIt() {
        app.buttons["Try the alert"].tap()
        assertAppears(app.buttons["Start the test"], "The test's start button")
        let checklist = app.staticTexts["Is this phone ready?"]
        if !checklist.waitForExistence(timeout: 2) { app.swipeUp() }
        assertAppears(checklist, "The readiness checklist")

        app.buttons["Close"].tap()
        assertAppears(app.staticTexts["No stops yet"], "The stop list")
    }
}
