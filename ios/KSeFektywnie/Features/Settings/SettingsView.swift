import SwiftUI
import Domain
import KSeFClient
import AppServices

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppLock.self) private var lock
    @State private var confirmDelete = false
    @State private var addingCompany = false

    var body: some View {
        NavigationStack {
            Form {
                CompaniesSection(adding: $addingCompany)

                Section("Firma") {
                    NavigationLink { CompanySettingsView() } label: {
                        LabeledContent(model.company?.name ?? "", value: model.company?.nip ?? "")
                    }
                    NavigationLink { BankAccountsView() } label: {
                        LabeledContent("Rachunki bankowe", value: "\(model.bankAccounts.count)")
                    }
                    NavigationLink { CatalogView() } label: {
                        Label("Katalog pozycji", systemImage: "shippingbox")
                    }
                    NavigationLink { InvoiceTemplatesView() } label: {
                        Label("Szablony faktur", systemImage: "doc.richtext")
                    }
                }

                Section {
                    NavigationLink { KSeFSettingsView() } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Połączenie z KSeF")
                                Text(model.ksefToken == nil ? "Nie skonfigurowano" : "Token zapisany")
                                    .font(.appCaption).foregroundStyle(.secondary)
                            }
                        } icon: { Image(systemName: "link") }
                    }
                }

                Section {
                    NavigationLink { CloudSettingsView() } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text("iCloud Drive")
                                Text(model.cloud.isEnabled ? "Kopia danych włączona" : "Wyłączona")
                                    .font(.appCaption).foregroundStyle(.secondary)
                            }
                        } icon: { Image(systemName: "icloud") }
                    }
                }

                Section {
                    Toggle(isOn: Binding(get: { lock.isEnabled }, set: { on in
                        if on { Task { _ = await lock.enable() } } else { lock.disable() }
                    })) {
                        Label("Blokada \(lock.biometryName)", systemImage: "faceid")
                    }
                    .disabled(!lock.isAvailable)
                } header: {
                    Text("Bezpieczeństwo")
                } footer: {
                    Text("Po włączeniu aplikacja wymaga uwierzytelnienia przy uruchomieniu i po powrocie z tła.")
                }

                Section {
                    NavigationLink { KSeFGuideView() } label: {
                        Label("Jak połączyć się z KSeF", systemImage: "questionmark.circle")
                    }
                    Link(destination: Support.reportURL(environment: model.company?.ksefEnvironment)) {
                        Label("Zgłoś problem", systemImage: "envelope")
                    }
                    .accessibilityIdentifier("report-problem")
                    Link(destination: Support.website) {
                        Label("Strona aplikacji", systemImage: "safari")
                    }
                    Link(destination: Support.privacyPolicy) {
                        Label("Polityka prywatności", systemImage: "hand.raised")
                    }
                } header: {
                    Text("Pomoc")
                } footer: {
                    Text("Zgłoszenie otwiera wiadomość e-mail do autora z wersją aplikacji i systemu. Dopisz, co się stało — możesz dołączyć zrzut ekranu.")
                }

                Section {
                    NavigationLink { TipJarView() } label: {
                        Label("Napiwek dla autora", systemImage: "cup.and.saucer")
                    }
                } footer: {
                    Text("Aplikacja jest bezpłatna i nie wyświetla reklam. Napiwek wspiera jej dalszy rozwój i niczego nie odblokowuje.")
                }

                Section {
                    LabeledContent("Wersja", value: Bundle.main.appVersion)
                    Button("Usuń wszystkie dane", role: .destructive) { confirmDelete = true }
                }
            }
            .appScreenBackground()
            .navigationTitle("Ustawienia")
            .sheet(isPresented: $addingCompany) { AddCompanyView() }
            .confirmationDialog("Usunąć wszystkie dane z tego iPhone'a?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Usuń", role: .destructive) { try? model.deleteAllData() }
            } message: {
                Text("Faktury, pliki przelewów, wyciągi i token KSeF zostaną usunięte z telefonu. Pliki w iCloud Drive też znikną przy najbliższym zapisie — wyłącz wcześniej kopię w iCloud, jeśli chcesz je zachować.")
            }
        }
    }
}

struct NotificationsToggle: View {
    @State private var enabled = BackgroundSync.notificationsEnabled

    var body: some View {
        Toggle(isOn: Binding(get: { enabled }, set: { on in
            if on {
                Task {
                    let granted = await BackgroundSync.requestNotificationPermission()
                    enabled = granted
                    BackgroundSync.notificationsEnabled = granted
                }
            } else {
                enabled = false
                BackgroundSync.notificationsEnabled = false
            }
        })) {
            Label("Powiadomienia o nowych fakturach", systemImage: "bell.badge")
        }
    }
}

struct CompanySettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""
    /// Firma, której dane są na ekranie — zapis przy wyjściu nie może trafić do innej (po usunięciu lub przełączeniu).
    @State private var companyID: UUID?
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section {
                LabeledContent("NIP", value: model.company?.nip ?? "")
                TextField("Nazwa firmy", text: $name)
                TextField("Adres (do plików bankowych)", text: $address, axis: .vertical)
            } footer: {
                Text("W plikach Elixir-0 nazwa i adres są skracane do 35 znaków każde.")
            }
            if model.companies.count > 1 {
                Section {
                    Button("Usuń tę firmę", role: .destructive) { confirmDelete = true }
                } footer: {
                    Text("Usuwa z telefonu faktury, pliki przelewów, wyciągi i token tej firmy. Pozostałe firmy zostają bez zmian.")
                }
            }
        }
        .appScreenBackground()
        .navigationTitle("Firma")
        .onAppear {
            companyID = model.company?.id
            name = model.company?.name ?? ""
            address = model.company?.address ?? ""
        }
        .onDisappear {
            guard let companyID, model.company?.id == companyID else { return }
            try? model.updateCompany { $0.name = name; $0.address = address }
        }
        .confirmationDialog("Usunąć firmę \(name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Usuń", role: .destructive) {
                guard let company = model.company, company.id == companyID else { return }
                companyID = nil
                try? model.deleteCompany(company)
                dismiss()
            }
        }
    }
}

struct BankAccountsView: View {
    @Environment(AppModel.self) private var model
    @State private var number = ""
    @State private var label = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                ForEach(model.bankAccounts) { account in
                    VStack(alignment: .leading) {
                        Text(account.label.isEmpty ? BankDetection.label(for: account.bankKey).nonEmptyOr(String(localized: "Rachunek")) : account.label)
                        Text(account.accountNumber.groupedNRB).font(.appCaption.monospaced()).foregroundStyle(.secondary)
                        Text("Format pliku: \(PaymentFileFormat.forBank(account.bankKey).label)").font(.appCaption2).foregroundStyle(.secondary)
                    }
                }
                .onDelete { idx in idx.map { model.bankAccounts[$0] }.forEach { try? model.deleteBankAccount($0) } }
            } footer: {
                Text("Rachunek obciążany przy przelewach. Format pliku dla banku jest dobierany automatycznie: Erste i mBank mają własne formaty, pozostałe banki Elixir-0.")
            }

            Section("Dodaj rachunek") {
                TextField("Numer rachunku (26 cyfr)", text: $number).keyboardType(.numberPad)
                TextField("Opis (opcjonalnie)", text: $label)
                if let error { Text(error).foregroundStyle(.red) }
                Button("Dodaj") { add() }.disabled(number.filter(\.isNumber).count != 26)
            }
        }
        .appScreenBackground()
        .navigationTitle("Rachunki bankowe")
    }

    private func add() {
        guard Validation.isValidNRB(number) else {
            error = String(localized: "Nieprawidłowy numer rachunku — sprawdź cyfry kontrolne.")
            return
        }
        do {
            try model.addBankAccount(number.filter(\.isNumber), label: label)
            number = ""
            label = ""
            error = nil
        } catch {
            self.error = error.userMessage
        }
    }
}

struct KSeFSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var token = ""
    @State private var testState: TestState = .idle
    @State private var pendingXML = 0

    enum TestState: Equatable { case idle, running, ok, failed(String) }

    var body: some View {
        Form {
            Section {
                Picker("Środowisko", selection: Binding(
                    get: { model.company?.ksefEnvironment ?? .production },
                    set: { env in try? model.updateCompany { $0.ksefEnvironment = env } })) {
                    ForEach(KSeFEnvironment.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                LabeledContent("NIP", value: model.company?.nip ?? "")
            }

            Section {
                SecureField("Wklej token KSeF", text: $token)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                Button("Zapisz token") {
                    model.ksefToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
                    token = ""
                    testState = .idle
                }
                // Sam odstęp po przycięciu byłby pustym tokenem, a pusty token kasuje zapisany.
                .disabled(token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if model.ksefToken != nil {
                    Button("Usuń token", role: .destructive) { model.ksefToken = nil }
                }
            } header: {
                Text("Token")
            } footer: {
                Text("Token jest przechowywany wyłącznie w pęku kluczy tego iPhone'a. Nie trafia do kopii zapasowej ani do iCloud.")
            }

            Section {
                Button {
                    Task { await test() }
                } label: {
                    HStack {
                        Text("Testuj połączenie")
                        Spacer()
                        switch testState {
                        case .running: ProgressView()
                        case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        case .failed: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
                        case .idle: EmptyView()
                        }
                    }
                }
                .disabled(model.ksefToken == nil || testState == .running)
                if case .failed(let message) = testState { Text(message).font(.appFootnote).foregroundStyle(.red) }
                if testState == .ok { Text("Połączenie działa.").font(.appFootnote).foregroundStyle(.green) }

                Button {
                    Task { await model.sync(); refreshPending() }
                } label: {
                    HStack {
                        Text("Synchronizuj teraz")
                        Spacer()
                        if model.syncInProgress { ProgressView() }
                    }
                }
                .disabled(model.ksefToken == nil || model.syncInProgress)
                if let message = model.syncMessage { Text(message).font(.appFootnote) }

                NavigationLink { SyncFromDateView() } label: {
                    Label("Synchronizuj od daty…", systemImage: "calendar.badge.clock")
                }
                .disabled(model.ksefToken == nil)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pierwsza synchronizacja pobiera faktury z ostatnich \(KSeFSyncService.initialPurchaseLookbackDays) dni. Starsze pobierzesz synchronizacją od daty.")
                    if let last = model.company?.lastSyncAt {
                        Text("Ostatnia synchronizacja: \(last.formatted(date: .abbreviated, time: .shortened))")
                    }
                    if pendingXML > 0 {
                        Text("Faktury czekające na pobranie treści: \(pendingXML)")
                        Text("KSeF wydaje treść najwyżej \(KSeFSyncService.Limits.xmlPerHour) faktur na godzinę, więc potrwa to co najmniej \(KSeFSyncService.minimumXMLHours(for: pendingXML)) godz.")
                    }
                }
            }

            Section {
                NotificationsToggle()
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Moment synchronizacji w tle wybiera iOS i nie da się go wymusić, dlatego nie jest ona gwarantowana. Po otwarciu aplikacja sama pobiera nowe faktury, jeśli od ostatniej synchronizacji minęła co najmniej godzina.")
                    if !BackgroundSync.isAllowedBySystem {
                        Text("iOS zgłasza, że odświeżanie w tle jest dla tej aplikacji wyłączone. Włącz je w Ustawieniach systemu (Ogólne → Odświeżanie w tle); wstrzymuje je też tryb niskiego zużycia energii.")
                            .foregroundStyle(.orange)
                    }
                    if let run = BackgroundSync.lastRun {
                        Text("Ostatnie uruchomienie w tle: \(run.date.formatted(date: .abbreviated, time: .shortened)). \(run.outcome)")
                    } else {
                        Text("System nie uruchomił jeszcze synchronizacji w tle.")
                    }
                }
            }

            Section {
                NavigationLink { KSeFGuideView() } label: {
                    Label("Instrukcja krok po kroku", systemImage: "list.number")
                }
            }
        }
        .appScreenBackground()
        .navigationTitle("KSeF")
        .onAppear(perform: refreshPending)
    }

    private func refreshPending() {
        pendingXML = (try? model.syncStore?.pendingXMLCount()) ?? 0
    }

    private func test() async {
        testState = .running
        do {
            try await model.testConnection()
            testState = .ok
        } catch {
            testState = .failed(error.userMessage)
        }
    }
}

extension Bundle {
    var appVersion: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

extension String {
    nonisolated func nonEmptyOr(_ fallback: String) -> String { isEmpty ? fallback : self }

    /// NRB w grupach: `61 1090 1014 0000 0712 1981 2874`.
    nonisolated var groupedNRB: String {
        guard count == 26 else { return self }
        var out = String(prefix(2))
        var rest = dropFirst(2)
        while !rest.isEmpty { out += " " + rest.prefix(4); rest = rest.dropFirst(4) }
        return out
    }
}

/// Kontakt z autorem i strona aplikacji.
enum Support {
    static let email = "bartosz@ikolek.pl"
    static let website = URL(string: "https://ksefektywnie.ikolek.pl")!

    /// Polityka prywatności w języku interfejsu (strona ma wersję polską i angielską).
    static var privacyPolicy: URL {
        Bundle.main.preferredLocalizations.first == "pl"
            ? website.appending(path: "polityka-prywatnosci.html")
            : website.appending(path: "en/privacy.html")
    }

    /// Wiadomość e-mail z tematem i danymi diagnostycznymi (bez danych firmy i faktur).
    static func reportURL(environment: KSeFEnvironment?) -> URL {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [
            URLQueryItem(name: "subject", value: String(localized: "KS-eFektywnie — zgłoszenie problemu")),
            URLQueryItem(name: "body", value: reportBody(environment: environment)),
        ]
        return components.url ?? URL(string: "mailto:\(email)")!
    }

    static func reportBody(environment: KSeFEnvironment?) -> String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let lines = [
            String(localized: "Opisz, co się stało i jak to powtórzyć:"),
            "", "", "",
            "—",
            "KS-eFektywnie \(Bundle.main.appVersion)",
            "iOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion) · \(deviceModel)",
            "\(String(localized: "Język")): \(Bundle.main.preferredLocalizations.first ?? "?")"
                + (environment.map { " · KSeF: \($0.rawValue)" } ?? ""),
        ]
        return lines.joined(separator: "\n")
    }

    /// Identyfikator modelu, np. „iPhone17,1” (na symulatorze — model symulowany).
    static var deviceModel: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
