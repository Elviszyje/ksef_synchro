import XCTest

/// Wyciąg demo: pewne dopasowania są zaznaczone od razu, płatność zgodną tylko kwotą trzeba potwierdzić,
/// a odznaczone wracają jednym ruchem („Zaznacz wszystkie”).
final class StatementMatchingUITests: XCTestCase {
    @MainActor
    func testReviewGroupsAndSettle() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()

        let tab = app.tabBars.buttons["Wyciągi"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15), app.debugDescription)
        tab.tap()
        let statement = app.staticTexts["wyciag_demo.sta"]
        XCTAssertTrue(statement.waitForExistence(timeout: 10), app.debugDescription)
        statement.tap()

        // Trzy grupy od razu po otwarciu; dwie pewne płatności są już zaznaczone.
        XCTAssertTrue(app.staticTexts["Rozpoznano 2 z 4 płatności"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Do sprawdzenia (1)"].exists, app.debugDescription)
        let settle = app.buttons["confirm-statement"]
        XCTAssertTrue(settle.label.contains("· 2"), settle.label)
        XCTAssertTrue(app.staticTexts["Zostało do sprawdzenia: 1"].exists, app.debugDescription)

        // Potwierdzenie płatności „po kwocie” przenosi ją do rozpoznanych.
        app.buttons["confirm-match"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Rozpoznano 3 z 4 płatności"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["Do sprawdzenia (1)"].exists)
        XCTAssertTrue(settle.label.contains("· 3"), settle.label)

        // Odznaczona faktura nie jest rozliczana; „Zaznacz wszystkie” ją przywraca.
        // (Pierwsza na liście jest płatność potwierdzona „po kwocie” — odznaczona wróciłaby do sprawdzenia.)
        app.buttons.matching(identifier: "select-match").element(boundBy: 1).tap()
        XCTAssertTrue(NSPredicate(format: "label CONTAINS %@", "· 2").evaluate(with: settle), settle.label)
        let selectAll = app.buttons["confirm-proposals"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5), app.debugDescription)
        selectAll.tap()
        XCTAssertTrue(NSPredicate(format: "label CONTAINS %@", "· 3").evaluate(with: settle), settle.label)
        XCTAssertFalse(selectAll.exists, "nie ma już czego zaznaczać")

        // Jedno potwierdzenie na końcu zamyka wyciąg.
        settle.tap()
        let confirm = app.buttons["Oznacz jako opłacone"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), app.debugDescription)
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Wyciąg rozliczony"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Faktury oznaczone jako opłacone: 3"].exists, app.debugDescription)
    }
}
