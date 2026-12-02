import SwiftUI

/// Lupa w pasku nawigacji. Pole wyszukiwania listy chowa się pod tytułem, więc bez przycisku
/// łatwo je przeoczyć; dotknięcie otwiera je z klawiaturą (`.searchable(text:isPresented:)`).
/// Wypełniona ikona oznacza, że lista jest zawężona szukanym tekstem.
struct SearchToolbarButton: View {
    @Binding var isPresented: Bool
    var isFiltering = false

    var body: some View {
        Button { isPresented = true } label: {
            Label("Szukaj", systemImage: isFiltering ? "text.magnifyingglass" : "magnifyingglass")
        }
        .accessibilityIdentifier("search-button")
    }
}
