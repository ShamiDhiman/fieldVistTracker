import XCTest

final class FieldVisitTrackerUITests: XCTestCase {
    @MainActor
    func testAddingVisitDisplaysItInTodaysVisits() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        let addVisitButton = app.buttons["addVisitButton"]
        XCTAssertTrue(addVisitButton.waitForExistence(timeout: 2))
        addVisitButton.tap()

        let shopNameField = app.textFields["shopNameField"]
        XCTAssertTrue(shopNameField.waitForExistence(timeout: 2))
        shopNameField.tap()
        shopNameField.typeText("UI Test Market")

        let followUpOutcome = app.buttons["Follow Up"]
        XCTAssertTrue(followUpOutcome.waitForExistence(timeout: 2))
        followUpOutcome.tap()

        let saveVisitButton = app.buttons["saveVisitButton"]
        XCTAssertTrue(saveVisitButton.isEnabled)
        saveVisitButton.tap()

        XCTAssertTrue(app.staticTexts["UI Test Market"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Follow Up"].exists)
    }
}
