import XCTest

/// Lupa w pasku nawigacji: wyszukiwanie po sprzedawcy i nazwach pozycji w Fakturach i Przelewach.
final class SearchUITests: XCTestCase {
    @MainActor
    func launch(tab: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-tab", tab, "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()
        return app
    }

    @MainActor
    func search(_ text: String, in app: XCUIApplication) {
        let button = app.buttons["search-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 15), app.debugDescription)
        button.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.typeText(text)
    }

    /// Pozycja „Internet światłowodowy” wpisana bez polskich znaków zawęża listę faktur.
    @MainActor
    func testInvoicesSearchByItemName() {
        let app = launch(tab: "invoices")
        XCTAssertTrue(app.staticTexts["FV/2026/0001"].waitForExistence(timeout: 15), app.debugDescription)
        search("swiatlowodowy", in: app)
        XCTAssertTrue(app.staticTexts["FV/2026/0006"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["FV/2026/0001"].exists)
    }

    @MainActor
    func testInvoicesSearchWithoutResults() {
        let app = launch(tab: "invoices")
        search("zzzqqq", in: app)
        XCTAssertTrue(app.staticTexts["Brak wyników"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Pokaż wszystkie"].tap()
        XCTAssertTrue(app.staticTexts["FV/2026/0001"].waitForExistence(timeout: 5), app.debugDescription)
    }

    /// W Przelewach „abonament” (pozycja faktury Serwisu IT) zostawia jedną fakturę do zapłaty.
    @MainActor
    func testPaymentsSearchByItemName() {
        let app = launch(tab: "payments")
        XCTAssertTrue(app.staticTexts["FV/2026/0005"].waitForExistence(timeout: 15), app.debugDescription)
        search("abonament", in: app)
        XCTAssertTrue(app.staticTexts["FV/2026/0002"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["FV/2026/0005"].exists)
    }
}
