import Foundation

/// Wyszukiwanie tekstowe na listach: bez rozróżniania wielkości liter i polskich znaków
/// („zabka” znajduje „Żabka”, „lozysko” — „Łożysko”). Zapytanie dzielone jest na słowa;
/// każde musi wystąpić w którymś z pól („orlen paliwo” = sprzedawca Orlen i pozycja z paliwem).
public enum SearchText {
    /// Tekst do porównań: małe litery, bez znaków diakrytycznych.
    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            // „ł” nie rozkłada się na literę i znak diakrytyczny, więc `folding` go nie zmienia.
            .replacingOccurrences(of: "ł", with: "l")
    }

    /// Słowa zapytania po złożeniu (`fold`); puste dla zapytania z samych odstępów.
    public static func words(_ query: String) -> [String] {
        fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func matches(_ query: String, in fields: [String]) -> Bool {
        matches(words: words(query), in: fields)
    }

    /// Wariant dla list: słowa zapytania liczone raz, nie dla każdego wiersza.
    public static func matches(words: [String], in fields: [String]) -> Bool {
        guard !words.isEmpty else { return true }
        let folded = fields.map(fold)
        return words.allSatisfy { word in folded.contains { $0.contains(word) } }
    }
}

extension Invoice {
    /// Pola przeszukiwane na listach faktur i przelewów. `description` to nazwy pozycji faktury.
    public var searchFields: [String] {
        [sellerName, invoiceNumber, sellerNIP, description, ksefReferenceNumber]
    }
}

extension OutgoingInvoice {
    /// Pola przeszukiwane na liście faktur sprzedażowych (nabywca, numer, nazwy pozycji).
    public var searchFields: [String] {
        [buyerName, invoiceNumber, buyerNIP, ksefNumber] + items.map(\.name)
    }
}

extension Sequence {
    /// Elementy pasujące do zapytania; puste zapytanie niczego nie odrzuca.
    public func matching(_ query: String, fields: (Element) -> [String]) -> [Element] {
        let words = SearchText.words(query)
        guard !words.isEmpty else { return Array(self) }
        return filter { SearchText.matches(words: words, in: fields($0)) }
    }
}
