import Foundation
import Testing
@testable import Domain

@Suite("Wyszukiwanie tekstowe na listach")
struct SearchTextTests {
    @Test("Wielkość liter i polskie znaki nie mają znaczenia")
    func folding() {
        #expect(SearchText.matches("zabka", in: ["Żabka Polska sp. z o.o."]))
        #expect(SearchText.matches("ŻABKA", in: ["żabka"]))
        #expect(SearchText.matches("lozysko", in: ["Łożysko kulkowe 6204"]))
        #expect(SearchText.matches("śruba", in: ["Śruba M8"]))
        #expect(!SearchText.matches("nakrętka", in: ["Śruba M8"]))
    }

    @Test("Każde słowo zapytania musi wystąpić, w dowolnym polu")
    func words() {
        let fields = ["Orlen S.A.", "FV/12/2026", "Paliwo ON; Płyn do spryskiwaczy"]
        #expect(SearchText.matches("orlen paliwo", in: fields))
        #expect(SearchText.matches("  plyn   fv/12 ", in: fields))
        #expect(!SearchText.matches("orlen opony", in: fields))
        #expect(SearchText.matches("", in: fields))
        #expect(SearchText.matches("   ", in: []))
    }

    @Test("Faktura kosztowa: sprzedawca, numer, NIP i nazwy pozycji")
    func invoiceFields() {
        let invoice = Invoice(companyID: UUID(), ksefReferenceNumber: "K1", invoiceNumber: "FV/7", sellerName: "Hurtownia Ołówek",
                              sellerNIP: "5260250995", issueDate: LocalDate(year: 2026, month: 12, day: 1)!,
                              description: "Papier A4; Toner czarny")
        let all = [invoice]
        #expect(all.matching("toner", fields: \.searchFields).count == 1)
        #expect(all.matching("olowek papier", fields: \.searchFields).count == 1)
        #expect(all.matching("526025", fields: \.searchFields).count == 1)
        #expect(all.matching("tusz", fields: \.searchFields).isEmpty)
        #expect(all.matching("", fields: \.searchFields).count == 1)
    }

    @Test("Faktura sprzedażowa: nabywca i nazwy pozycji")
    func salesFields() {
        let day = LocalDate(year: 2026, month: 12, day: 1)!
        let sale = OutgoingInvoice(companyID: UUID(), invoiceNumber: "FV/2026/0001", issueDate: day, paymentDueDate: day,
                                   buyerName: "Świat Kwiatów",
                                   items: [OutgoingInvoiceItem(name: "Usługa doradcza"), OutgoingInvoiceItem(name: "Dojazd")])
        #expect([sale].matching("swiat usluga", fields: \.searchFields).count == 1)
        #expect([sale].matching("dojazd", fields: \.searchFields).count == 1)
        #expect([sale].matching("szkolenie", fields: \.searchFields).isEmpty)
    }
}
