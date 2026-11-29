import XCTest

/// Wyciąg demo: „Dopasuj wszystkie” dopasowuje od nowa, a zbiorcze potwierdzenie obejmuje
/// dopasowania pewne i możliwe (niepewne zostają do ręcznego sprawdzenia).
final class StatementMatchingUITests: XCTestCase {
    @MainActor
    func testRematchAndBulkConfirm() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()

        let tab = app.tabBars.buttons["Wyciągi"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15), app.debugDescription)
        tab.tap()
        let statement = app.staticTexts["wyciag_demo.sta"]
        XCTAssertTrue(statement.waitForExistence(timeout: 10), app.debugDescription)
        statement.tap()

        let rematch = app.buttons["rematch-statement"]
        XCTAssertTrue(rematch.waitForExistence(timeout: 10), app.debugDescription)
        rematch.tap()
        XCTAssertTrue(app.staticTexts["Nowe propozycje dopasowań: 3."].waitForExistence(timeout: 5), app.debugDescription)

        let bulk = app.buttons["confirm-proposals"]
        XCTAssertTrue(bulk.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(bulk.label.contains("(2)"), bulk.label)
        bulk.tap()
        let confirm = app.buttons["confirm-statement"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(NSPredicate(format: "label CONTAINS %@", "· 2").evaluate(with: confirm), confirm.label)
        XCTAssertFalse(bulk.exists, "po potwierdzeniu nie ma już czego potwierdzać zbiorczo")
    }
}
