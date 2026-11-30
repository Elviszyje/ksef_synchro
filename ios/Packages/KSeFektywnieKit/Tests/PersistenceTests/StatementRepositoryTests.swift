import Foundation
import Testing
import GRDB
import Domain
@testable import Persistence

@Suite("Wyciągi: import, dopasowanie, zatwierdzenie")
struct StatementRepositoryTests {
    let db: AppDatabase
    let company: Company
    let invoices: InvoiceRepository
    let statements: StatementRepository

    static let mt940 = """
        :20:MT940
        :25:/PL61109010140000071219812874
        :60F:C261010PLN100000,00
        :61:2610121012D1446,00NTRFNONREF
        :86:Faktura FV/30/09/2026 NIP 5260250274
        :61:2610121012D999,99NTRF
        :86:Bez opisu
        :61:2610131013D50,00NTRF
        :86:Nic wspolnego
        :61:261013C5000,00NTRF
        :86:Wplata
        :62F:C261013PLN97554,01
        """

    init() throws {
        db = try AppDatabase.inMemory()
        company = Company(nip: "1111111111", name: "Firma")
        try db.writer.write { [company] in try company.insert($0) }
        invoices = InvoiceRepository(db: db, companyID: company.id, device: "d")
        statements = StatementRepository(db: db, companyID: company.id, device: "d")
        func inv(_ ref: String, _ number: String, _ nip: String, _ gross: Decimal, _ status: InvoiceStatus) -> Invoice {
            Invoice(companyID: company.id, ksefReferenceNumber: ref, invoiceNumber: number, sellerName: "S \(ref)", sellerNIP: nip,
                    amountGross: gross, issueDate: LocalDate(year: 2026, month: 10, day: 1)!,
                    bankAccountNumber: "11114010100000123456789012", status: status)
        }
        try invoices.upsertFromKSeF([
            inv("A", "FV/0030/09/2026", "5260250274", 1446, .sentForPayment),
            inv("B", "X/1", "1830166138", Decimal(string: "999.99")!, .sentForPayment),
            inv("C", "Y/1", "2860913907", 50, .accepted),
            inv("D", "Z/1", "5213000111", 1446, .paid),
        ])
    }

    func id(_ ref: String) throws -> UUID { try #require(try invoices.fetch().first { $0.ksefReferenceNumber == ref }).id }

    func review(_ statementID: UUID) throws -> [ReviewedTransaction] {
        try statements.review(statementID)
    }

    @Test("Import dopasowuje nieopłacone faktury (nie tylko przekazane do opłacenia), z poziomem pewności jak w Django")
    func importMatches() throws {
        let s = try statements.importStatement(fileName: "wyciag.sta", data: Data(Self.mt940.utf8))
        #expect(s.fileFormat == "mt940")
        #expect(s.statementDate == LocalDate(year: 2026, month: 10, day: 10))
        let rows = try review(s.id)
        #expect(rows.count == 4)
        #expect(rows.last?.transaction.isDebit == false)
        let byAmount = Dictionary(uniqueKeysWithValues: rows.map { ($0.transaction.amount, $0) })
        #expect(byAmount[1446]?.matches.first?.invoice.ksefReferenceNumber == "A")
        #expect(byAmount[1446]?.matches.first?.match.confidence == .high)
        #expect(byAmount[Decimal(string: "999.99")!]?.matches.first?.match.confidence == .low)
        #expect(byAmount[50]?.matches.first?.invoice.ksefReferenceNumber == "C", "faktura zaakceptowana też jest kandydatem")
        #expect(byAmount[50]?.matches.first?.match.confidence == .low)
        #expect(rows.flatMap(\.matches).allSatisfy { $0.invoice.ksefReferenceNumber != "D" }, "opłacona nie jest kandydatem")
    }

    @Test("Pewne dopasowania są od razu zaznaczone; „po kwocie” czekają na sprawdzenie")
    func preselectionAndGroups() throws {
        let s = try statements.importStatement(fileName: "wyciag.sta", data: Data(Self.mt940.utf8))
        var rows = try review(s.id).filter(\.transaction.isDebit)
        func row(_ amount: Decimal) throws -> ReviewedTransaction { try #require(rows.first { $0.transaction.amount == amount }) }
        #expect(try row(1446).matches.first?.match.isConfirmed == true)
        #expect(try row(1446).group == .recognized)
        #expect(try row(50).matches.first?.match.isConfirmed == false)
        #expect(try row(50).group == .toCheck)
        #expect(try statements.summaries().first?.toCheckCount == 2)

        // Potwierdzona propozycja „po kwocie” jest rozpoznana, odrzucona — bez faktury.
        try statements.setConfirmed(try #require(try row(50).matches.first).match.id, true)
        try statements.removeMatch(try #require(try row(Decimal(string: "999.99")!).matches.first).match.id)
        // Odznaczone pewne dopasowanie zostaje w rozpoznanych (odznaczone), nie wraca do sprawdzenia.
        try statements.setConfirmed(try #require(try row(1446).matches.first).match.id, false)
        rows = try review(s.id).filter(\.transaction.isDebit)
        #expect(try row(50).group == .recognized)
        #expect(try row(Decimal(string: "999.99")!).group == .unmatched)
        #expect(try row(1446).group == .recognized)
        #expect(try statements.summaries().first?.toCheckCount == 0)

        // „Szukaj ponownie” nie zaznacza z powrotem tego, co użytkownik odznaczył.
        try statements.rematch(s.id)
        rows = try review(s.id).filter(\.transaction.isDebit)
        #expect(try row(1446).matches.first?.match.isConfirmed == false)
        #expect(try row(Decimal(string: "999.99")!).group == .toCheck, "odrzucona propozycja wraca po ponownym szukaniu")
    }

    @Test("Ręczne przypisanie zastępuje wcześniejszą propozycję")
    func manualReplaces() throws {
        let s = try statements.importStatement(fileName: "wyciag.sta", data: Data(Self.mt940.utf8))
        let fifty = try #require(try review(s.id).first { $0.transaction.amount == 50 }?.transaction)
        try statements.assignManually(transactionID: fifty.id, invoiceID: try id("B"))
        let matches = try #require(try review(s.id).first { $0.transaction.id == fifty.id }).matches
        #expect(matches.map(\.invoice.ksefReferenceNumber) == ["B"])
        #expect(matches.first?.match.type == .manual)
        #expect(matches.first?.match.isConfirmed == true)
    }

    @Test("Zatwierdzenie oznacza jako opłacone tylko potwierdzone dopasowania")
    func confirmFlow() throws {
        let s = try statements.importStatement(fileName: "wyciag.sta", data: Data(Self.mt940.utf8))
        let rows = try review(s.id)
        let high = try #require(rows.first { $0.transaction.amount == 1446 }?.matches.first?.match)
        #expect(high.isConfirmed, "pewne dopasowanie jest zaznaczone od importu")
        try statements.setConfirmed(high.id, false)
        #expect(throws: StatementRepositoryError.nothingConfirmed) { try statements.confirm(s.id) }
        try statements.setConfirmed(high.id, true)

        let fifty = try #require(rows.first { $0.transaction.amount == 50 }?.transaction)
        #expect(try statements.manualCandidates(for: fifty).first?.ksefReferenceNumber == "C")
        try statements.assignManually(transactionID: fifty.id, invoiceID: try id("C"))

        #expect(try statements.confirm(s.id) == 2)
        #expect(try invoices.find(try id("A"))?.status == .paid)
        #expect(try invoices.find(try id("B"))?.status == .sentForPayment)
        #expect(try invoices.find(try id("C"))?.status == .paid)
        #expect(try invoices.statusLog(try id("A")).first?.change.note == "Zatwierdzony wyciąg wyciag.sta")
        #expect(try statements.statement(s.id)?.status == .confirmed)
        #expect(throws: StatementRepositoryError.alreadyConfirmed) { try statements.confirm(s.id) }
    }

    @Test("Podsumowania i usuwanie wyciągu")
    func summariesAndDelete() throws {
        let s = try statements.importStatement(fileName: "wyciag.sta", data: Data(Self.mt940.utf8))
        let summary = try #require(try statements.summaries().first)
        #expect(summary.debitCount == 3)
        #expect(summary.matchCount == 3)
        #expect(summary.confirmedCount == 1)
        #expect(summary.toCheckCount == 2)
        try statements.delete(s.id)
        #expect(try db.reader.read { try BankTransaction.fetchCount($0) } == 0)
        #expect(try invoices.fetch().count == 4)
    }

    static let mt940Payments = """
        :20:MT940
        :25:/PL61109010140000071219812874
        :60F:C261010PLN100000,00
        :61:2609210921D1500,00NTRFNONREF
        :86:Zwrot aktywnie w zlobku
        :61:2610281028D1500,00NTRFNONREF
        :86:Zwrot aktywnie w zlobku
        :61:2610111011D2700,00NTRFNONREF
        :86:Faktura 2/10/2026
        :61:2610191019D960,00NTRFNONREF
        :86:Faktura nr 4/09/2026
        :62F:C261031PLN93340,00
        """

    @Test("Faktura najwyżej raz, nie wcześniej niż wystawiona; numer z opisu wygrywa z samą kwotą")
    func uniqueAndDated() throws {
        func inv(_ ref: String, _ number: String, _ gross: Decimal, issued day: Int, month: Int) -> Invoice {
            Invoice(companyID: company.id, ksefReferenceNumber: ref, invoiceNumber: number, sellerName: "S", sellerNIP: "8993007861",
                    amountGross: gross, issueDate: LocalDate(year: 2026, month: month, day: day)!, status: .new)
        }
        try invoices.upsertFromKSeF([
            inv("Z1", "FR/03/10/2026", 1500, issued: 3, month: 10),
            inv("K1", "29/10/2026", 2700, issued: 29, month: 10),
            inv("K2", "2/10/2026", 2700, issued: 2, month: 10),
            inv("P1", "2/10/2026-X", 960, issued: 2, month: 10),
        ])
        let s = try statements.importStatement(fileName: "w.sta", data: Data(Self.mt940Payments.utf8))
        let rows = try review(s.id)
        func matched(_ description: String, on day: Int) -> [String] {
            rows.filter { $0.transaction.description == description && $0.transaction.transactionDate.day == day }
                .flatMap(\.matches).map(\.invoice.ksefReferenceNumber)
        }
        // 21.09 — faktura wystawiona 3.10 nie mogła być opłacona wcześniej; 28.10 — ta sama faktura raz.
        #expect(matched("Zwrot aktywnie w zlobku", on: 21) == [])
        #expect(matched("Zwrot aktywnie w zlobku", on: 28) == ["Z1"])
        #expect(matched("Faktura 2/10/2026", on: 11) == ["K2"])
        // Opis podaje inny numer niż jedyna faktura z tą kwotą — bez propozycji „po kwocie”.
        #expect(matched("Faktura nr 4/09/2026", on: 19) == [])
    }

    @Test("Dopasuj wszystkie: nowe faktury po imporcie, potwierdzone i ręczne zostają")
    func rematchAfterNewInvoices() throws {
        let s = try statements.importStatement(fileName: "w.sta", data: Data(Self.mt940Payments.utf8))
        #expect(try statements.summaries().first?.matchCount == 0)

        // Faktura pobrana z KSeF po imporcie wyciągu.
        try invoices.upsertFromKSeF([Invoice(companyID: company.id, ksefReferenceNumber: "N1", invoiceNumber: "2/10/2026",
                                             sellerName: "S", sellerNIP: "8862963580", amountGross: 2700,
                                             issueDate: LocalDate(year: 2026, month: 10, day: 2)!, status: .new)])
        #expect(try statements.rematch(s.id) == 1)
        let match = try #require(try review(s.id).flatMap(\.matches).first)
        #expect(match.invoice.ksefReferenceNumber == "N1")
        #expect(match.match.confidence == .medium)
        #expect(match.match.isConfirmed, "możliwe dopasowanie jest zaznaczone od razu")

        #expect(try statements.rematch(s.id) == 0)
        #expect(try review(s.id).flatMap(\.matches).map(\.match.isConfirmed) == [true])
    }

    @Test("Zaznacz wszystkie: odznaczone pewne i możliwe dopasowania jednym ruchem; niepewne zostają")
    func confirmProposals() throws {
        let s = try statements.importStatement(fileName: "w.sta", data: Data(Self.mt940Payments.utf8))
        try invoices.upsertFromKSeF([
            Invoice(companyID: company.id, ksefReferenceNumber: "N1", invoiceNumber: "2/10/2026", sellerName: "S",
                    sellerNIP: "8862963580", amountGross: 2700, issueDate: LocalDate(year: 2026, month: 10, day: 2)!, status: .new),
            Invoice(companyID: company.id, ksefReferenceNumber: "Z1", invoiceNumber: "FR/1", sellerName: "S",
                    sellerNIP: "9131616120", amountGross: 1500, issueDate: LocalDate(year: 2026, month: 10, day: 3)!, status: .new),
        ])
        try statements.rematch(s.id)
        let medium = try #require(try review(s.id).flatMap(\.matches).first { $0.invoice.ksefReferenceNumber == "N1" })
        try statements.setConfirmed(medium.match.id, false)
        #expect(try statements.confirmProposals(s.id) == 1)
        let matches = try review(s.id).flatMap(\.matches)
        #expect(matches.filter(\.match.isConfirmed).map(\.invoice.ksefReferenceNumber) == ["N1"])
        #expect(matches.first { $0.invoice.ksefReferenceNumber == "Z1" }?.match.confidence == .low)
    }

    @Test("Nierozpoznany plik")
    func unknownFormat() {
        #expect(throws: StatementError.unrecognizedFormat) {
            try statements.importStatement(fileName: "x.txt", data: Data("to nie wyciąg".utf8))
        }
    }
}
