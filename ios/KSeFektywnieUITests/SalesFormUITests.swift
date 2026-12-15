import XCTest

/// Formularz faktury sprzedażowej: długie nazwy i adresy mają być widoczne w całości podczas wpisywania.
final class SalesFormUITests: XCTestCase {
    private let longName = "Przedsiębiorstwo Produkcyjno-Handlowo-Usługowe Kowalski i Wspólnicy Spółka z ograniczoną odpowiedzialnością"
    private let longAddress = "ul. Generała Władysława Sikorskiego 125 lok. 14, 00-950 Warszawa"

    @MainActor
    func testLongBuyerNameStaysVisibleWhileTyping() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-tab", "sales", "-open-sale", "1", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()

        XCTAssertTrue(app.navigationBars.buttons["Zapisz"].waitForExistence(timeout: 15), app.debugDescription)
        let name = field(app, "buyer-name")
        XCTAssertTrue(name.waitForExistence(timeout: 5), app.debugDescription)
        replaceText(in: name, with: "Jan")
        let shortHeight = name.frame.height
        replaceText(in: name, with: longName)
        snapshot("sales-form-name")

        // Pole zajmuje prawie całą szerokość wiersza i rośnie w dół, zamiast pokazywać samą końcówkę tekstu.
        XCTAssertGreaterThan(name.frame.width, app.windows.firstMatch.frame.width * 0.75)
        XCTAssertGreaterThan(name.frame.height, shortHeight * 1.5)
        XCTAssertEqual(name.value as? String, longName)

        let address = field(app, "buyer-address")
        replaceText(in: address, with: longAddress)
        snapshot("sales-form-address")
        XCTAssertGreaterThan(address.frame.width, app.windows.firstMatch.frame.width * 0.75)
        XCTAssertEqual(address.value as? String, longAddress)
    }

    /// Pole wielowierszowe (`axis: .vertical`) bywa zgłaszane jako `textView`, jednowierszowe jako `textField`.
    @MainActor
    private func field(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let view = app.textViews[identifier]
        return view.exists ? view : app.textFields[identifier]
    }

    @MainActor
    private func replaceText(in element: XCUIElement, with text: String) {
        element.tap()
        let current = (element.value as? String) ?? ""
        if !current.isEmpty, current != element.placeholderValue {
            // Kursor na koniec tekstu (dotknięcie mogło go postawić w środku), potem kasowanie.
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.9)).tap()
            XCUIApplication().typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2))
        }
        XCUIApplication().typeText(text)
    }

    /// Zrzut ekranu do katalogu z `TEST_RUNNER_SHOTS_DIR` (tylko przy ręcznej weryfikacji wyglądu).
    @MainActor
    private func snapshot(_ name: String) {
        guard let directory = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let url = URL(fileURLWithPath: directory).appendingPathComponent("\(name).png")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
    }
}
