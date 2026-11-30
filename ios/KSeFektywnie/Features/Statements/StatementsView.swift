import SwiftUI
import UniformTypeIdentifiers
import GRDB
import Domain
import Persistence

/// Wyciągi: import pliku z banku → przegląd rozpoznanych płatności → oznaczenie faktur jako opłaconych.
struct StatementsView: View {
    @Environment(AppModel.self) private var model
    @State private var summaries: [StatementSummary] = []
    @State private var period: DatePeriod = .all
    @State private var importing = false
    @State private var error: String?
    @State private var path: [UUID] = []
    @State private var openedFromLaunch = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                }
                if !summaries.isEmpty {
                    DatePeriodSection(period: $period)
                }
                if visible.isEmpty && !summaries.isEmpty {
                    NoResultsSection { period = .all }
                }
                ForEach(visible) { summary in
                    NavigationLink(value: summary.statement.id) { StatementRow(summary: summary) }
                }
                .onDelete { offsets in offsets.map { visible[$0].id }.forEach { try? model.statements?.delete($0) } }
            }
            .appScreenBackground()
            .overlay {
                if summaries.isEmpty {
                    ContentUnavailableView {
                        Label("Brak wyciągów", systemImage: "tray.and.arrow.down")
                    } description: {
                        Text("Pobierz wyciąg z bankowości (MT940, CSV Erste lub VeloBank, historia transakcji Millennium w CSV, XLS lub HTML) i zaimportuj go, aby rozliczyć nieopłacone faktury.")
                    } actions: {
                        Button("Importuj wyciąg") { importing = true }.buttonStyle(.appPrimaryCompact)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { importing = true } label: { Label("Importuj wyciąg", systemImage: "square.and.arrow.down") }
                }
            }
            .navigationTitle("Wyciągi")
            .companySwitcher()
            .navigationDestination(for: UUID.self) { StatementReviewView(statementID: $0) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .text, .data]) { result in
                importFile(result)
            }
            .task { await observe() }
        }
    }

    /// Wyciągi z wybranego okresu: po dacie wyciągu, a gdy jej brak — po dacie importu.
    private var visible: [StatementSummary] {
        guard let bounds = period.bounds() else { return summaries }
        return summaries.filter { bounds.contains($0.statement.statementDate ?? LocalDate($0.statement.uploadedAt)) }
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard let statements = model.statements else { return }
            let statement = try statements.importStatement(fileName: url.lastPathComponent, data: data,
                                                           preferredBankKeys: model.preferredBankKeys)
            error = nil
            path = [statement.id]
        } catch {
            self.error = error.userMessage
        }
    }

    private func observe() async {
        guard let statements = model.statements else { return }
        do {
            for try await value in statements.observeSummaries().values(in: model.database.reader) {
                summaries = value
                if DebugLaunch.openFirstStatement, path.isEmpty, !openedFromLaunch, let first = value.first {
                    openedFromLaunch = true
                    path = [first.id]
                }
            }
        } catch {}
    }
}

struct StatementRow: View {
    let summary: StatementSummary

    private var isSettled: Bool { summary.statement.status == .confirmed }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(summary.statement.fileName).lineLimit(1)
            Group {
                if isSettled {
                    Text("Opłacone faktury: \(summary.confirmedCount)")
                } else {
                    Text("Rozpoznane: \(max(summary.matchCount - summary.toCheckCount, 0)) · do sprawdzenia: \(summary.toCheckCount)")
                }
            }
            .font(.appCaption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                AppPill(text: Text(isSettled ? "Rozliczony" : "Do rozliczenia"), tone: isSettled ? .success : .warning)
                if let date = summary.statement.statementDate {
                    Text(date.formatted).font(.appCaption2).foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)
        }
    }
}

/// Przegląd wyciągu. Obciążenia są rozdzielone na trzy grupy — „Do sprawdzenia”, „Rozpoznane”
/// i „Bez faktury” — a każda mówi w nagłówku, co z nią zrobić. Rozpoznane płatności są zaznaczone
/// od razu, więc w typowym przypadku zostaje jeden przycisk na dole: „Oznacz jako opłacone”.
struct StatementReviewView: View {
    let statementID: UUID
    @Environment(AppModel.self) private var model
    @State private var statement: BankStatement?
    @State private var rows: [ReviewedTransaction] = []
    @State private var loaded = false
    @State private var showCredits = false
    @State private var showOther = false
    @State private var assigning: BankTransaction?
    @State private var confirmAll = false
    @State private var message: String?
    @State private var info: String?
    /// Rachunki z wyciągów, których użytkownik nie chciał dodać (numery rozdzielone przecinkami).
    @AppStorage("declinedStatementAccounts") private var declinedAccounts = ""

    private var debits: [ReviewedTransaction] { rows.filter(\.transaction.isDebit) }
    private var credits: [ReviewedTransaction] { rows.filter { !$0.transaction.isDebit } }
    private var toCheck: [ReviewedTransaction] { debits.filter { $0.group == .toCheck } }
    private var recognized: [ReviewedTransaction] { debits.filter { $0.group == .recognized } }
    private var unmatched: [ReviewedTransaction] { debits.filter { $0.group == .unmatched } }
    /// Faktury, które przycisk na dole oznaczy jako opłacone.
    private var selectedCount: Int { rows.flatMap(\.matches).filter(\.match.isConfirmed).count }
    /// Rozpoznane, ale odznaczone — do zaznaczenia jednym ruchem.
    private var unselectedCount: Int { recognized.flatMap(\.matches).filter { !$0.match.isConfirmed }.count }
    private var isSettled: Bool { statement?.status == .confirmed }

    /// Rachunek z wyciągu (26 cyfr), którego firma nie ma na liście swoich rachunków.
    private var suggestedAccount: String? {
        guard let raw = statement?.accountNumber, Validation.isValidNRB(raw) else { return nil }
        var number = raw.uppercased().filter { ($0.isASCII && $0.isNumber) || $0.isLetter }
        if number.hasPrefix("PL") { number.removeFirst(2) }
        guard !model.bankAccounts.contains(where: { $0.accountNumber.filter { $0.isASCII && $0.isNumber } == number }),
              !declinedAccounts.split(separator: ",").contains(Substring(number)) else { return nil }
        return number
    }

    var body: some View {
        List {
            if loaded && statement != nil {
                if isSettled { settledSections } else { pendingSections }

                if !credits.isEmpty {
                    Section {
                        DisclosureGroup("Wpływy (\(credits.count))", isExpanded: $showCredits) {
                            ForEach(credits) { row in TransactionHeader(transaction: row.transaction) }
                        }
                    }
                }
                if let account = suggestedAccount { accountSuggestion(account) }
            }
        }
        .animation(.snappy, value: rows)
        .appScreenBackground()
        .navigationTitle(statement?.fileName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if loaded && !isSettled && statement != nil { settleBar }
        }
        .sheet(item: $assigning) { tx in
            ManualMatchSheet(transaction: tx) { invoiceID in
                try? model.statements?.assignManually(transactionID: tx.id, invoiceID: invoiceID)
            }
        }
        .task {
            statement = try? model.statements?.statement(statementID)
            guard let statements = model.statements else { return }
            do {
                for try await value in statements.observeReview(statementID).values(in: model.database.reader) {
                    rows = value
                    loaded = true
                }
            } catch {}
        }
    }

    // MARK: Wyciąg do rozliczenia

    @ViewBuilder private var pendingSections: some View {
        Section {
            ReviewGuideCard(recognized: recognized.count, toCheck: toCheck.count, unmatched: unmatched.count,
                            selected: selectedCount)
        }
        if let message { Section { Text(message).foregroundStyle(Color.appDanger) } }

        if !toCheck.isEmpty {
            Section {
                ForEach(toCheck) { row in
                    ToCheckRow(row: row,
                               onConfirm: { try? model.statements?.setConfirmed($0, true) },
                               onReject: { try? model.statements?.removeMatch($0) })
                }
            } header: {
                ReviewSectionHeader(group: .toCheck, count: toCheck.count)
            }
        }

        if !recognized.isEmpty {
            Section {
                ForEach(recognized) { row in
                    RecognizedRow(row: row, locked: false,
                                  onToggle: { id, on in try? model.statements?.setConfirmed(id, on) },
                                  onChange: { assigning = row.transaction },
                                  onRemove: { try? model.statements?.removeMatch($0) })
                }
            } header: {
                ReviewSectionHeader(group: .recognized, count: recognized.count) {
                    if unselectedCount > 0 {
                        Button("Zaznacz wszystkie") { _ = try? model.statements?.confirmProposals(statementID) }
                            .accessibilityIdentifier("confirm-proposals")
                    }
                }
            }
        }

        if !unmatched.isEmpty {
            Section {
                if let info { Text(info).font(.appFootnote).foregroundStyle(Color.appMuted) }
                ForEach(unmatched) { row in
                    UnmatchedRow(transaction: row.transaction) { assigning = row.transaction }
                }
            } header: {
                ReviewSectionHeader(group: .unmatched, count: unmatched.count) {
                    Button("Szukaj ponownie") { rematch() }
                        .accessibilityIdentifier("rematch-statement")
                }
            }
        }
    }

    private var settleBar: some View {
        VStack(spacing: 8) {
            if !toCheck.isEmpty {
                Label("Zostało do sprawdzenia: \(toCheck.count)", systemImage: ReviewGroup.toCheck.icon)
                    .font(.appFootnote).foregroundStyle(Color.appWarning)
            } else if selectedCount == 0 && !debits.isEmpty {
                Text("Zaznacz płatność albo przypisz fakturę, aby rozliczyć wyciąg.")
                    .font(.appFootnote).foregroundStyle(Color.appMuted)
                    .multilineTextAlignment(.center)
            }
            Button { confirmAll = true } label: {
                if selectedCount == 0 { Text("Oznacz jako opłacone") } else { Text("Oznacz jako opłacone · \(selectedCount) faktur") }
            }
            .buttonStyle(.appPrimary)
            .disabled(selectedCount == 0)
            .accessibilityIdentifier("confirm-statement")
            // Jedyne potwierdzenie w całym przebiegu: status „opłacona” jest nieodwracalny.
            .confirmationDialog("Oznaczyć \(selectedCount) faktur jako opłacone?", isPresented: $confirmAll, titleVisibility: .visible) {
                Button("Oznacz jako opłacone") { settle() }
            } message: {
                if toCheck.isEmpty {
                    Text("Wyciąg zostanie zamknięty. Tej operacji nie można cofnąć.")
                } else {
                    Text("Płatności do sprawdzenia (\(toCheck.count)) zostaną pominięte. Wyciąg zostanie zamknięty i tej operacji nie można cofnąć.")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private func settle() {
        do {
            try model.statements?.confirm(statementID)
            statement = try model.statements?.statement(statementID)
            message = nil
        } catch {
            message = error.userMessage
        }
    }

    private func rematch() {
        do {
            let count = try model.statements?.rematch(statementID) ?? 0
            info = count == 0 ? String(localized: "Brak nowych dopasowań.") : String(localized: "Nowe propozycje dopasowań: \(count).")
            message = nil
        } catch {
            message = error.userMessage
        }
    }

    // MARK: Wyciąg rozliczony

    @ViewBuilder private var settledSections: some View {
        let paid = debits.filter { $0.matches.contains(where: \.match.isConfirmed) }
        let other = debits.filter { !$0.matches.contains(where: \.match.isConfirmed) }
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("Wyciąg rozliczony", systemImage: "checkmark.seal.fill")
                    .font(.appHeadline).foregroundStyle(Color.appSuccess)
                Text("Faktury oznaczone jako opłacone: \(paid.flatMap(\.matches).filter(\.match.isConfirmed).count)")
                    .font(.appSubheadline).foregroundStyle(Color.appMuted)
            }
            .padding(.vertical, 4)
        }
        if let message { Section { Text(message).foregroundStyle(Color.appDanger) } }
        if !paid.isEmpty {
            Section("Opłacone faktury") {
                ForEach(paid) { row in
                    RecognizedRow(row: row, locked: true, onToggle: { _, _ in }, onChange: {}, onRemove: { _ in })
                }
            }
        }
        if !other.isEmpty {
            Section {
                DisclosureGroup("Pozostałe płatności (\(other.count))", isExpanded: $showOther) {
                    ForEach(other) { row in TransactionHeader(transaction: row.transaction) }
                }
            }
        }
    }

    private func accountSuggestion(_ account: String) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Dodać ten rachunek do swoich rachunków?", systemImage: "building.columns")
                    .font(.appHeadline)
                Text(account.groupedNRB).font(.appCaption.monospaced()).foregroundStyle(.secondary)
                Text("Wyciąg dotyczy tego rachunku. Po dodaniu możesz generować dla niego pliki przelewów.")
                    .font(.appFootnote).foregroundStyle(.secondary)
                HStack {
                    Button("Dodaj rachunek") {
                        do { try model.addBankAccount(account, label: "") } catch { message = error.userMessage }
                    }
                    .buttonStyle(.appPrimaryCompact)
                    Button("Nie teraz") {
                        declinedAccounts = (declinedAccounts.split(separator: ",").map(String.init) + [account]).joined(separator: ",")
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.top, 2)
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Grupy płatności

extension ReviewGroup {
    var icon: String {
        switch self {
        case .toCheck: "exclamationmark.circle.fill"
        case .recognized: "checkmark.circle.fill"
        case .unmatched: "minus.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .toCheck: Color(light: 0xC98A00, dark: 0xFFB547)
        case .recognized: .appAccent
        case .unmatched: Color.appMuted.opacity(0.55)
        }
    }

    func title(_ count: Int) -> Text {
        switch self {
        case .toCheck: Text("Do sprawdzenia (\(count))")
        case .recognized: Text("Rozpoznane (\(count))")
        case .unmatched: Text("Bez faktury (\(count))")
        }
    }

    /// Co oznacza grupa i co użytkownik ma z nią zrobić.
    var hint: Text {
        switch self {
        case .toCheck: Text("Zgadza się tylko kwota. Potwierdź, jeśli to zapłata za tę fakturę.")
        case .recognized: Text("Zaznaczone faktury zostaną oznaczone jako opłacone. Odznacz te, które się nie zgadzają.")
        case .unmatched: Text("Opłaty bankowe, podatki i inne płatności bez faktury — nic nie musisz z nimi robić. Zapłatę za fakturę przypisz ręcznie.")
        }
    }
}

/// Podsumowanie nad listą: ile płatności rozpoznano i co zrobić teraz.
struct ReviewGuideCard: View {
    let recognized: Int
    let toCheck: Int
    let unmatched: Int
    let selected: Int

    private var total: Int { recognized + toCheck + unmatched }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if total == 0 {
                Text("Ten wyciąg nie zawiera płatności wychodzących, więc nie ma czego rozliczać.")
                    .font(.appSubheadline)
            } else {
                Text("Rozpoznano \(recognized) z \(total) płatności")
                    .font(.grotesk(18, .medium, relativeTo: .headline))
                bar
                HStack(alignment: .top, spacing: 8) {
                    if toCheck > 0 { stat(.toCheck, toCheck, "do sprawdzenia") }
                    stat(.recognized, recognized, "rozpoznane")
                    if unmatched > 0 { stat(.unmatched, unmatched, "bez faktury") }
                }
                Text(nextStep).font(.appSubheadline)
            }
        }
        .padding(.vertical, 6)
    }

    private var nextStep: LocalizedStringKey {
        if toCheck > 0 { return "Najpierw sprawdź płatności, w których zgadza się tylko kwota. Potem oznacz faktury jako opłacone przyciskiem na dole." }
        if selected > 0 { return "Przejrzyj listę i oznacz faktury jako opłacone przyciskiem na dole." }
        if recognized > 0 { return "Zaznacz płatności, które chcesz rozliczyć." }
        return "Żadna płatność nie pasuje do nieopłaconej faktury. Przypisz faktury ręcznie albo pobierz je z KSeF i wybierz „Szukaj ponownie”."
    }

    /// Liczba z kolorem grupy i podpisem — legenda paska.
    private func stat(_ group: ReviewGroup, _ count: Int, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Circle().fill(group.color).frame(width: 8, height: 8)
                Text(count, format: .number).font(.grotesk(17, .medium, relativeTo: .headline)).monospacedDigit()
            }
            Text(label).font(.appCaption).foregroundStyle(Color.appMuted).lineLimit(2).minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Pasek udziałów w tej samej kolejności co sekcje listy.
    private var bar: some View {
        let parts: [(group: ReviewGroup, count: Int)] = [(.toCheck, toCheck), (.recognized, recognized), (.unmatched, unmatched)]
            .filter { $0.count > 0 }
        return GeometryReader { geometry in
            let spacing: CGFloat = 3
            let width = max(geometry.size.width - spacing * CGFloat(max(parts.count - 1, 0)), 0)
            HStack(spacing: spacing) {
                ForEach(parts, id: \.group) { part in
                    Capsule().fill(part.group.color)
                        .frame(width: max(width * CGFloat(part.count) / CGFloat(max(total, 1)), 6))
                }
            }
        }
        .frame(height: 8)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Nagłówek grupy: ikona, nazwa z liczbą, opcjonalna akcja i jedno zdanie o tym, co zrobić.
struct ReviewSectionHeader<Action: View>: View {
    let group: ReviewGroup
    let count: Int
    @ViewBuilder var action: Action

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: group.icon).foregroundStyle(group.color).accessibilityHidden(true)
                group.title(count).font(.appHeadline).foregroundStyle(Color.appInk)
                Spacer(minLength: 8)
                action.font(.appSubheadline)
            }
            group.hint.font(.appFootnote).foregroundStyle(Color.appMuted)
        }
        .textCase(nil)
        .padding(.bottom, 6)
    }
}

extension ReviewSectionHeader where Action == EmptyView {
    init(group: ReviewGroup, count: Int) {
        self.init(group: group, count: count) { EmptyView() }
    }
}

// MARK: - Wiersze

struct TransactionHeader: View {
    let transaction: BankTransaction

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.description.isEmpty ? transaction.counterparty : transaction.description)
                    .font(.appSubheadline).lineLimit(3)
                Text(transaction.transactionDate.formatted).font(.appCaption).foregroundStyle(.secondary)
            }
            Spacer()
            Text((transaction.isDebit ? -transaction.amount : transaction.amount).money(transaction.currency))
                .font(.appSubheadline.monospacedDigit().bold())
                .foregroundStyle(transaction.isDebit ? Color.appInk : Color.appSuccess)
        }
    }
}

/// Faktura przypisana do płatności — ramka pod opisem przelewu.
struct MatchedInvoiceBox<Trailing: View>: View {
    let pair: (match: TransactionMatch, invoice: Invoice)
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(pair.invoice.sellerName).font(.appSubheadline).lineLimit(1)
                Spacer(minLength: 6)
                trailing
            }
            HStack(spacing: 6) {
                Text("\(pair.invoice.invoiceNumber) · \(pair.invoice.amountGross.money(pair.invoice.currency))")
                    .font(.appCaption).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 6)
                ConfidenceBadge(confidence: pair.match.confidence, manual: pair.match.type == .manual)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.appSurfaceRaised.opacity(0.6), in: .rect(cornerRadius: 12))
    }
}

/// Płatność z samą zgodnością kwoty: użytkownik potwierdza albo odrzuca propozycję.
struct ToCheckRow: View {
    let row: ReviewedTransaction
    let onConfirm: (UUID) -> Void
    let onReject: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TransactionHeader(transaction: row.transaction)
            ForEach(row.matches, id: \.match.id) { pair in
                MatchedInvoiceBox(pair: pair) { EmptyView() }
                HStack(spacing: 8) {
                    Button("Potwierdź") { onConfirm(pair.match.id) }
                        .buttonStyle(ReviewActionButtonStyle(prominent: true))
                        .accessibilityIdentifier("confirm-match")
                    Button("To nie ta faktura") { onReject(pair.match.id) }
                        .buttonStyle(ReviewActionButtonStyle())
                        .accessibilityIdentifier("reject-match")
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Rozpoznana płatność: znacznik decyduje, czy faktura zostanie oznaczona jako opłacona.
struct RecognizedRow: View {
    let row: ReviewedTransaction
    let locked: Bool
    let onToggle: (UUID, Bool) -> Void
    let onChange: () -> Void
    let onRemove: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TransactionHeader(transaction: row.transaction)
            ForEach(row.matches, id: \.match.id) { pair in
                let selected = pair.match.isConfirmed
                HStack(spacing: 10) {
                    Button { onToggle(pair.match.id, !selected) } label: {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 26))
                            .foregroundStyle(selected ? Color.appAccent : Color.appMuted)
                    }
                    .buttonStyle(.borderless)
                    .disabled(locked)
                    .accessibilityLabel(selected ? Text("Odznacz") : Text("Zaznacz"))
                    .accessibilityIdentifier("select-match")
                    MatchedInvoiceBox(pair: pair) {
                        if !locked {
                            Menu {
                                Button("Zmień fakturę", systemImage: "arrow.left.arrow.right", action: onChange)
                                Button("Usuń dopasowanie", systemImage: "trash", role: .destructive) { onRemove(pair.match.id) }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 30, height: 22).contentShape(.rect)
                            }
                            .tint(Color.appMuted)
                            .accessibilityLabel(Text("Więcej"))
                        }
                    }
                    .opacity(selected || locked ? 1 : 0.55)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Płatność bez faktury: można ją zostawić albo przypisać fakturę ręcznie.
struct UnmatchedRow: View {
    let transaction: BankTransaction
    let onAssign: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TransactionHeader(transaction: transaction)
            Button(action: onAssign) { Label("Przypisz fakturę", systemImage: "link.badge.plus") }
                .font(.appSubheadline)
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

/// Mały przycisk w wierszu listy (potwierdzenie albo odrzucenie propozycji).
struct ReviewActionButtonStyle: ButtonStyle {
    var prominent = false

    // `ButtonStyleConfiguration` wprost: w tym pliku `Configuration` oznacza typ z importowanych modułów.
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .font(.grotesk(14, .medium, relativeTo: .subheadline))
            .foregroundStyle(prominent ? Color.appOnPrimary : Color.appInk)
            .padding(.horizontal, 16)
            .frame(minHeight: 38)
            .background(prominent ? Color.appPrimaryFill : Color.appSurfaceRaised, in: .capsule)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct ConfidenceBadge: View {
    let confidence: MatchConfidence
    let manual: Bool

    var body: some View {
        AppPill(text: Text(manual ? LocalizedStringResource("ręcznie") : label), tone: tone)
    }

    private var label: LocalizedStringResource {
        switch confidence {
        case .high: "pewne"
        case .medium: "możliwe"
        case .low: "tylko kwota"
        }
    }

    private var tone: AppPill.Tone {
        if manual { return .neutral }
        switch confidence {
        case .high: return .success
        case .medium, .low: return .warning
        }
    }
}

struct ManualMatchSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let transaction: BankTransaction
    let onPick: (UUID) -> Void
    @State private var candidates: [Invoice] = []

    var body: some View {
        NavigationStack {
            List {
                Section { TransactionHeader(transaction: transaction) }
                Section("Faktury do zapłaty") {
                    ForEach(candidates) { invoice in
                        Button {
                            onPick(invoice.id)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(invoice.sellerName).lineLimit(1)
                                    Text(invoice.invoiceNumber).font(.appCaption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(invoice.amountGross.money(invoice.currency)).font(.appSubheadline.monospacedDigit())
                                    .foregroundStyle(invoice.amountGross == transaction.amount ? Color.appSuccess : Color.appInk)
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
            .appScreenBackground()
            .overlay {
                if candidates.isEmpty {
                    ContentUnavailableView("Brak faktur do przypisania", systemImage: "doc.text.magnifyingglass",
                                           description: Text("Przypisać można faktury „Do zapłaty” i z przygotowanym przelewem."))
                }
            }
            .navigationTitle("Przypisz fakturę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Anuluj") { dismiss() } } }
            .task { candidates = (try? model.statements?.manualCandidates(for: transaction)) ?? [] }
        }
    }
}
