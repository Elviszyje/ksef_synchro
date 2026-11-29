import Foundation
import Synchronization
import Testing
import Domain
import KSeFClient
import Persistence
@testable import AppServices

/// Atrapa KSeF: metadane, XML dla wybranych numerów, opcjonalny limit 429 po N pobraniach.
final class FakeKSeF: KSeFInvoiceSource {
    let headers: [JSONValue]
    let salesHeaders: [JSONValue]
    let xml: [String: Data]
    let rateLimitAfter: Int?
    let downloads = Mutex(0)
    let downloaded = Mutex<[String]>([])
    let salesQueries = Mutex<[Date]>([])
    let purchaseQueries = Mutex<[Date]>([])

    init(headers: [JSONValue], salesHeaders: [JSONValue] = [], xml: [String: Data], rateLimitAfter: Int? = nil) {
        self.headers = headers
        self.salesHeaders = salesHeaders
        self.xml = xml
        self.rateLimitAfter = rateLimitAfter
    }

    func salesInvoiceMetadata(from: Date, to: Date, pageSize: Int) async throws -> [JSONValue] {
        salesQueries.withLock { $0.append(from) }
        return salesHeaders
    }

    func authenticate() async throws -> KSeFClient.AccessToken { .init(token: "T", validUntil: nil) }

    func purchaseInvoiceMetadata(from: Date, to: Date, pageSize: Int) async throws -> [JSONValue] {
        purchaseQueries.withLock { $0.append(from) }
        return headers
    }

    func invoiceXML(ksefNumber: String) async throws -> Data? {
        let n = downloads.withLock { $0 += 1; return $0 }
        if let limit = rateLimitAfter, n > limit { throw KSeFError.rateLimited(retryAfter: 600) }
        downloaded.withLock { $0.append(ksefNumber) }
        return xml[ksefNumber]
    }
}

@Suite("Synchronizacja KSeF")
struct KSeFSyncServiceTests {
    let db = try! AppDatabase.inMemory()
    let company = Company(nip: "1132854320", name: "Moja Firma")

    init() throws {
        try db.writer.write { [company] in try company.insert($0) }
    }

    static func header(_ ref: String, gross: String) -> JSONValue {
        .object(["ksefNumber": .string(ref), "invoiceNumber": .string("FV/\(ref)"), "invoiceIssueDate": .string("2026-10-01"),
                 "subjectBy": .object(["identifier": .object(["value": .string("5260250274")]), "name": .string("Hurtownia")]),
                 "gross": .string(gross)])
    }

    static let xml = Data("""
        <Faktura xmlns="http://crd.gov.pl/wzor/2025/06/25/13775/"><Podmiot1><DaneIdentyfikacyjne><NIP>5260250274</NIP>
        <Nazwa>Hurtownia Łódzka</Nazwa></DaneIdentyfikacyjne></Podmiot1><Fa><P_1>2026-10-01</P_1><P_2>FV/A</P_2>
        <P_13_1>100</P_13_1><P_14_1>23</P_14_1><P_15>123</P_15><Platnosc><TerminPlatnosci><Termin>2026-10-15</Termin></TerminPlatnosci>
        <RachunekBankowy><NrRB>11114010100000123456789012</NrRB></RachunekBankowy></Platnosc></Fa></Faktura>
        """.utf8)

    @Test("Metadane zapisane od razu, XML uzupełnia dane, kolejka się opróżnia")
    func fullSync() async throws {
        let source = FakeKSeF(headers: [Self.header("A", gross: "123"), Self.header("B", gross: "50")], xml: ["A": Self.xml])
        let service = KSeFSyncService(company: company, source: source, db: db, device: "d")
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let result = try await service.run(now: now)
        #expect(result == .init(fetched: 2, new: 2, xmlDownloaded: 1, xmlPending: 0, xmlResumesAt: nil,
                                purchasesFrom: KSeFSyncService.initialPurchaseFrom(now)))

        let repo = InvoiceRepository(db: db, companyID: company.id, device: "d")
        let a = try #require(try repo.fetch().first { $0.ksefReferenceNumber == "A" })
        #expect(a.sellerName == "Hurtownia Łódzka")
        #expect(a.bankAccountNumber == "11114010100000123456789012")
        #expect(a.paymentDueDate == LocalDate(year: 2026, month: 10, day: 15))
        let b = try #require(try repo.fetch().first { $0.ksefReferenceNumber == "B" })
        #expect(b.rawXML.isEmpty)
        #expect(b.sellerName == "Hurtownia")

        let logs = try SyncStore(db: db, companyID: company.id).logs()
        #expect(logs.first?.status == .success)
        #expect(logs.first?.invoicesNew == 2)
    }

    @Test("Limit 429 wstrzymuje kolejkę, kolejny przebieg ją kontynuuje")
    func rateLimitedQueueResumes() async throws {
        let headers = (1...3).map { Self.header("R\($0)", gross: "10") }
        let xml = Dictionary(uniqueKeysWithValues: (1...3).map { ("R\($0)", Self.xml) })
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let limited = KSeFSyncService(company: company, source: FakeKSeF(headers: headers, xml: xml, rateLimitAfter: 1), db: db, device: "d")
        let first = try await limited.run(now: now)
        #expect(first.xmlDownloaded == 1)
        #expect(first.xmlPending == 2)
        #expect(first.xmlResumesAt == now.addingTimeInterval(600))

        let store = SyncStore(db: db, companyID: company.id)
        #expect(try store.pendingXML(now: now.addingTimeInterval(60), limit: 10).isEmpty)

        let later = KSeFSyncService(company: company, source: FakeKSeF(headers: [], xml: xml), db: db, device: "d")
        let (downloaded, resumesAt) = try await later.downloadXML(now: now.addingTimeInterval(700), budget: 10)
        #expect(downloaded == 2)
        #expect(resumesAt == nil)
        #expect(try store.pendingXMLCount() == 0)
    }

    // MARK: - Zakres dat

    @Test("Pierwsza synchronizacja sięga 60 dni wstecz")
    func initialRangeIs60Days() async throws {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let source = FakeKSeF(headers: [], xml: [:])
        _ = try await KSeFSyncService(company: company, source: source, db: db, device: "d").run(now: now)
        #expect(source.purchaseQueries.withLock { $0 } == [now.addingTimeInterval(-60 * 24 * 3600)])
    }

    @Test("Synchronizacja od wybranej daty: wcześniejsza data cofa zakres zakupów i sprzedaży")
    func syncFromEarlierDate() async throws {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        var synced = company
        synced.lastSyncAt = now.addingTimeInterval(-3600)
        try SyncStore(db: db, companyID: company.id).markSalesSynced(at: now.addingTimeInterval(-3600))
        let requested = now.addingTimeInterval(-200 * 24 * 3600)
        let source = FakeKSeF(headers: [], xml: [:])
        _ = try await KSeFSyncService(company: synced, source: source, db: db, device: "d").run(from: requested, now: now)
        #expect(source.purchaseQueries.withLock { $0 } == [requested])
        #expect(source.salesQueries.withLock { $0 } == [requested])
    }

    @Test("Data późniejsza niż kursor nie zostawia luki")
    func laterDateKeepsCursor() async throws {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let cursor = now.addingTimeInterval(-10 * 24 * 3600)
        var synced = company
        synced.lastSyncAt = cursor
        let source = FakeKSeF(headers: [], xml: [:])
        _ = try await KSeFSyncService(company: synced, source: source, db: db, device: "d")
            .run(from: now.addingTimeInterval(-24 * 3600), now: now)
        #expect(source.purchaseQueries.withLock { $0 } == [cursor])
        // Sprzedaż bez kursora: pierwszy import i tak sięga dalej niż wybrana data.
        #expect(source.salesQueries.withLock { $0 } == [KSeFSyncService.initialSalesFrom(now)])
    }

    @Test("Szacunek czasu pobrania treści przy limicie 64/h")
    func xmlHoursEstimate() {
        #expect(KSeFSyncService.minimumXMLHours(for: 0) == 0)
        #expect(KSeFSyncService.minimumXMLHours(for: 1) == 1)
        #expect(KSeFSyncService.minimumXMLHours(for: 64) == 1)
        #expect(KSeFSyncService.minimumXMLHours(for: 65) == 2)
        #expect(KSeFSyncService.minimumXMLHours(for: 640) == 10)
    }

    @Test("Błąd autoryzacji trafia do logu")
    func errorLogged() async throws {
        struct Failing: KSeFInvoiceSource {
            func authenticate() async throws -> KSeFClient.AccessToken { throw KSeFError.api(status: 401, message: "x") }
            func purchaseInvoiceMetadata(from: Date, to: Date, pageSize: Int) async throws -> [JSONValue] { [] }
            func invoiceXML(ksefNumber: String) async throws -> Data? { nil }
        }
        let service = KSeFSyncService(company: company, source: Failing(), db: db, device: "d")
        await #expect(throws: KSeFError.self) { try await service.run() }
        let log = try #require(try SyncStore(db: db, companyID: company.id).logs().first)
        #expect(log.status == .error)
        #expect(log.errorMessage.contains("401"))
    }

    // MARK: - Faktury sprzedażowe

    static func saleXML(_ number: String) -> Data {
        Data("""
            <Faktura xmlns="http://crd.gov.pl/wzor/2025/06/25/13775/"><Podmiot1><DaneIdentyfikacyjne><NIP>1132854320</NIP>
            <Nazwa>Moja Firma</Nazwa></DaneIdentyfikacyjne></Podmiot1><Podmiot2><DaneIdentyfikacyjne><NIP>6260181591</NIP>
            <Nazwa>Klient</Nazwa></DaneIdentyfikacyjne></Podmiot2><Fa><KodWaluty>PLN</KodWaluty><P_1>2026-10-01</P_1><P_2>\(number)</P_2>
            <P_13_1>100</P_13_1><P_14_1>23</P_14_1><P_15>123</P_15><FaWiersz><P_7>Usługa</P_7><P_8B>1</P_8B><P_9A>100</P_9A>
            <P_11>100</P_11><P_12>23</P_12></FaWiersz></Fa></Faktura>
            """.utf8)
    }

    static func saleHeader(_ ref: String, number: String) -> JSONValue {
        .object(["ksefNumber": .string(ref), "invoiceNumber": .string(number)])
    }

    @Test("Faktury sprzedażowe: import z XML po fakturach zakupowych, kursor i brak duplikatów")
    func salesImport() async throws {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let source = FakeKSeF(headers: [Self.header("A", gross: "123")],
                              salesHeaders: [Self.saleHeader("S1", number: "FV/2026/0001"), Self.saleHeader("S2", number: "FV/2026/0002")],
                              xml: ["A": Self.xml, "S1": Self.saleXML("FV/2026/0001"), "S2": Self.saleXML("FV/2026/0002")])
        let service = KSeFSyncService(company: company, source: source, db: db, device: "d")
        let result = try await service.run(now: now)
        #expect(source.downloaded.withLock { $0 } == ["A", "S1", "S2"])
        #expect(result.salesNew == 2 && result.salesPending == 0 && result.salesError == nil)
        #expect(source.salesQueries.withLock { $0 } == [KSeFSyncService.initialSalesFrom(now)])

        let sales = try SalesRepository(db: db, companyID: company.id, device: "d").invoices()
        #expect(sales.map(\.ksefNumber).sorted() == ["S1", "S2"])
        #expect(sales.allSatisfy { $0.status == .imported && $0.amountGross == 123 })

        // Drugi przebieg: kursor od poprzedniej synchronizacji, znane faktury nie są pobierane ponownie.
        let later = now.addingTimeInterval(3600)
        let again = try await service.run(now: later)
        #expect(source.salesQueries.withLock { $0.last } == now)
        #expect(again.salesNew == 0)
        #expect(source.downloaded.withLock { $0 } == ["A", "S1", "S2"])
    }

    @Test("Błąd zapytania o sprzedaż nie przerywa synchronizacji zakupów")
    func salesErrorIsReported() async throws {
        struct SalesFailing: KSeFInvoiceSource {
            func authenticate() async throws -> KSeFClient.AccessToken { .init(token: "T", validUntil: nil) }
            func purchaseInvoiceMetadata(from: Date, to: Date, pageSize: Int) async throws -> [JSONValue] { [] }
            func salesInvoiceMetadata(from: Date, to: Date, pageSize: Int) async throws -> [JSONValue] {
                throw KSeFError.api(status: 403, message: "brak uprawnień")
            }
            func invoiceXML(ksefNumber: String) async throws -> Data? { nil }
        }
        let service = KSeFSyncService(company: company, source: SalesFailing(), db: db, device: "d")
        let result = try await service.run()
        #expect(result.salesError != nil)
        let store = SyncStore(db: db, companyID: company.id)
        #expect(try store.logs().first?.status == .success)
        #expect(try store.lastSalesSync() == nil)
    }
}
