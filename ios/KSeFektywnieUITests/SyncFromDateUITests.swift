import XCTest

/// Synchronizacja od daty: po wybraniu dnia jedno dotknięcie przycisku musi uruchomić synchronizację
/// (z tokenem próbnym KSeF odrzuca autoryzację, więc pod przyciskiem pojawia się komunikat błędu).
/// Regresja 1.5.7: kalendarz w okienku przechwytywał pierwsze dotknięcie i synchronizacja nie startowała.
final class SyncFromDateUITests: XCTestCase {
    @MainActor
    func testButtonStartsSync() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()

        func element(_ text: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        }

        let tab = app.tabBars.buttons["Ustawienia"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15), app.debugDescription)
        tab.tap()
        element("Połączenie z KSeF").tap()
        let field = app.secureTextFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        field.typeText("token-testowy")
        app.buttons["Zapisz token"].tap()

        let link = element("Synchronizuj od daty")
        XCTAssertTrue(link.waitForExistence(timeout: 5), app.debugDescription)
        link.tap()

        // Jak użytkownik: wybór innego dnia, potem jedno dotknięcie przycisku.
        let day = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", 3 sierpnia")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5), app.debugDescription)
        day.tap()

        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Synchronizuj od ")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(start.label.contains("3 sierpnia"), start.label)
        start.tap()

        // Każdy przebieg kończy się komunikatem (podsumowaniem albo błędem) pod przyciskiem.
        let message = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@",
                                                           "Błąd", "Zakres:")).element(boundBy: 0)
        XCTAssertTrue(message.waitForExistence(timeout: 45), "Brak komunikatu po synchronizacji od daty: \(app.debugDescription)")
    }
}
