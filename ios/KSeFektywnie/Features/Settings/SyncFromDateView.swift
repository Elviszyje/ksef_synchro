import SwiftUI
import AppServices

/// Synchronizacja od wybranego dnia: dociąga faktury starsze niż domyślny zakres pierwszej
/// synchronizacji i wprost pokazuje limity KSeF, od których zależy czas pobierania.
struct SyncFromDateView: View {
    @Environment(AppModel.self) private var model
    /// Ostatnio wybrany dzień (sekundy od 2001-01-01); 0 = trzy miesiące wstecz.
    @AppStorage("syncFromDay") private var storedDay: Double = 0
    @State private var pendingXML = 0
    @State private var started = false

    /// KSeF przyjmuje faktury od 1.01.2022 (wtedy dobrowolnie) — wcześniejszych w nim nie ma.
    static let earliest = Calendar.current.date(from: DateComponents(year: 2022, month: 1, day: 1)) ?? .distantPast

    private typealias Limits = KSeFSyncService.Limits

    private var day: Date {
        storedDay > 0 ? Date(timeIntervalSinceReferenceDate: storedDay)
            : Calendar.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
    }

    private var dayBinding: Binding<Date> {
        Binding(get: { day }, set: { storedDay = $0.timeIntervalSinceReferenceDate })
    }

    var body: some View {
        Form {
            Section {
                // Kalendarz w treści ekranu, nie w okienku: przy okienku pierwsze dotknięcie przycisku
                // tylko je zamykało i synchronizacja nie startowała.
                DatePicker("Od dnia", selection: dayBinding, in: Self.earliest...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                Button {
                    Task {
                        started = true
                        await model.sync(from: day)
                        refreshPending()
                    }
                } label: {
                    HStack {
                        Text("Synchronizuj od \(day.formatted(date: .long, time: .omitted))")
                        Spacer()
                        if model.syncInProgress { ProgressView() }
                    }
                }
                .disabled(model.ksefToken == nil || model.syncInProgress)
                if started, !model.syncInProgress, let message = model.syncMessage {
                    Text(message).font(.appFootnote)
                }
            } footer: {
                Text("Aplikacja pobierze faktury zakupowe i sprzedażowe z KSeF od wybranego dnia. Faktury już zapisane w aplikacji nie zostaną zdublowane.")
            }

            if pendingXML > 0 {
                Section {
                    LabeledContent("Czeka na pobranie treści", value: "\(pendingXML)")
                    LabeledContent("Szacowany czas", value: String(localized: "co najmniej \(KSeFSyncService.minimumXMLHours(for: pendingXML)) godz."))
                } header: {
                    Text("Postęp")
                } footer: {
                    Text("To minimum wynikające z limitu KSeF. Kolejne partie aplikacja pobiera przy każdej synchronizacji: po otwarciu aplikacji, po przeciągnięciu listy w dół i w tle, gdy pozwoli na to iOS.")
                }
            }

            Section {
                LimitRow(symbol: "list.bullet.rectangle",
                         title: "Lista faktur pojawia się od razu",
                         detail: "Faktury trafiają do aplikacji z numerem, sprzedawcą i kwotą zaraz po synchronizacji. KSeF pozwala zapytać o listę \(Limits.metadataQueriesPerHour) razy na godzinę, a jedno zapytanie obejmuje do \(Limits.daysPerQuery) dni, więc długi zakres zużywa kilka zapytań. Nie powtarzaj synchronizacji od daty kilka razy z rzędu.")
                LimitRow(symbol: "doc.text.magnifyingglass",
                         title: "Treść faktur jest uzupełniana stopniowo",
                         detail: "Pozycje, termin płatności i numer konta do przelewu są w treści faktury. KSeF wydaje ją najwyżej \(Limits.xmlPerHour) razy na godzinę i \(Limits.xmlPerMinute) razy na minutę. Przy 300 fakturach to co najmniej \(KSeFSyncService.minimumXMLHours(for: 300)) godz., a w praktyce zwykle dłużej, bo pobieranie postępuje tylko podczas synchronizacji.")
                LimitRow(symbol: "hourglass",
                         title: "Po przekroczeniu limitu aplikacja czeka",
                         detail: "Gdy KSeF chwilowo wstrzyma pobieranie, aplikacja zapamiętuje, na czym skończyła, i wraca do kolejki o wskazanej przez KSeF porze. Nic nie trzeba robić ręcznie.")
                LimitRow(symbol: "calendar.badge.exclamationmark",
                         title: "Starsze faktury",
                         detail: "KSeF jest obowiązkowy od 1 lutego 2026 r. Wcześniejsze faktury są w nim tylko wtedy, gdy sprzedawca wysłał je dobrowolnie.")
            } header: {
                Text("Limity KSeF")
            } footer: {
                Text("Limity ustala Ministerstwo Finansów i dotyczą każdej aplikacji korzystającej z KSeF. Przy wielu fakturach pełne pobranie może potrwać od kilku godzin do kilku dni.")
            }
        }
        .appScreenBackground()
        .navigationTitle("Synchronizacja od daty")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refreshPending)
    }

    private func refreshPending() {
        pendingXML = (try? model.syncStore?.pendingXMLCount()) ?? 0
    }
}

private struct LimitRow: View {
    let symbol: String
    let title: LocalizedStringResource
    let detail: LocalizedStringResource

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.appHeadline)
                Text(detail).font(.appFootnote).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(.tint)
        }
        .padding(.vertical, 2)
    }
}
