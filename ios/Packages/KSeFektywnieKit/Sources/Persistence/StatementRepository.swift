import Foundation
import GRDB
import Domain

extension BankStatement: FetchableRecord, PersistableRecord {
    public static let databaseTableName = "bankStatement"

    public init(row: Row) throws {
        self.init(id: row["id"], companyID: row["companyId"], fileName: row["fileName"], accountNumber: row["accountNumber"],
                  statementDate: row["statementDate"], status: BankStatementStatus(rawValue: row["status"]) ?? .pending,
                  fileFormat: row["fileFormat"], rawContent: row["rawContent"], uploadedAt: row["uploadedAt"],
                  confirmedAt: row["confirmedAt"])
    }

    public func encode(to c: inout PersistenceContainer) throws {
        c["id"] = id
        c["companyId"] = companyID
        c["fileName"] = fileName
        c["accountNumber"] = accountNumber
        c["statementDate"] = statementDate
        c["status"] = status.rawValue
        c["fileFormat"] = fileFormat
        c["rawContent"] = rawContent
        c["uploadedAt"] = uploadedAt
        c["confirmedAt"] = confirmedAt
    }
}

extension BankTransaction: FetchableRecord, PersistableRecord {
    public static let databaseTableName = "bankTransaction"

    public init(row: Row) throws {
        self.init(id: row["id"], statementID: row["bankStatementId"], transactionDate: row["transactionDate"],
                  valueDate: row["valueDate"], amount: Money.decimal(row["amount"] as Int64), currency: row["currency"],
                  isDebit: row["isDebit"], description: row["description"], counterparty: row["counterparty"],
                  reference: row["reference"], isMatched: row["isMatched"])
    }

    public func encode(to c: inout PersistenceContainer) throws {
        c["id"] = id
        c["bankStatementId"] = statementID
        c["transactionDate"] = transactionDate
        c["valueDate"] = valueDate
        c["amount"] = Money.db(amount)
        c["currency"] = currency
        c["isDebit"] = isDebit
        c["description"] = description
        c["counterparty"] = counterparty
        c["reference"] = reference
        c["isMatched"] = isMatched
    }
}

extension TransactionMatch: FetchableRecord, PersistableRecord {
    public static let databaseTableName = "transactionMatch"

    public init(row: Row) throws {
        self.init(id: row["id"], transactionID: row["bankTransactionId"], invoiceID: row["invoiceId"],
                  type: MatchType(rawValue: row["matchType"]) ?? .manual,
                  confidence: MatchConfidence(rawValue: row["confidence"]) ?? .low,
                  isConfirmed: row["isConfirmed"], confirmedAt: row["confirmedAt"])
    }

    public func encode(to c: inout PersistenceContainer) throws {
        c["id"] = id
        c["bankTransactionId"] = transactionID
        c["invoiceId"] = invoiceID
        c["matchType"] = type.rawValue
        c["confidence"] = confidence.rawValue
        c["isConfirmed"] = isConfirmed
        c["confirmedAt"] = confirmedAt
    }
}

public enum StatementRepositoryError: Error, Equatable, LocalizedError {
    case alreadyConfirmed
    case nothingConfirmed

    public var errorDescription: String? {
        switch self {
        case .alreadyConfirmed: "Wyciąg jest już rozliczony."
        case .nothingConfirmed: "Zaznacz płatność albo przypisz fakturę, aby rozliczyć wyciąg."
        }
    }
}

/// Podsumowanie wyciągu do listy.
public struct StatementSummary: Identifiable, Hashable, Sendable {
    public var statement: BankStatement
    public var debitCount: Int
    public var matchCount: Int
    public var confirmedCount: Int
    /// Obciążenia z samą niepotwierdzoną propozycją „po kwocie” — czekają na decyzję użytkownika.
    public var toCheckCount: Int
    public var id: UUID { statement.id }
}

/// Grupa, do której trafia obciążenie na ekranie przeglądu wyciągu.
public enum ReviewGroup: Sendable {
    /// Faktura rozpoznana (pewnie, po numerze albo ręcznie) lub potwierdzona przez użytkownika.
    case recognized
    /// Tylko propozycja „po kwocie” — użytkownik musi ją potwierdzić albo odrzucić.
    case toCheck
    /// Brak faktury.
    case unmatched
}

/// Transakcja z propozycjami dopasowań i danymi faktur do ekranu przeglądu.
public struct ReviewedTransaction: Identifiable, Hashable, Sendable {
    public var transaction: BankTransaction
    public var matches: [(match: TransactionMatch, invoice: Invoice)]
    public var id: UUID { transaction.id }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.transaction == rhs.transaction && lhs.matches.map(\.match) == rhs.matches.map(\.match)
    }

    public func hash(into hasher: inout Hasher) { hasher.combine(transaction) }

    /// Ta sama reguła co `toCheckCount` w podsumowaniu wyciągu.
    public var group: ReviewGroup {
        if matches.isEmpty { return .unmatched }
        let recognized = matches.contains {
            $0.match.isConfirmed || $0.match.type == .manual || StatementRepository.bulkConfirmLevels.contains($0.match.confidence)
        }
        return recognized ? .recognized : .toCheck
    }
}

/// Wyciągi bankowe — port `apps/bank_statements/views.py` (upload, review, toggle, confirm, delete).
public struct StatementRepository: Sendable {
    let db: AppDatabase
    public let companyID: UUID
    public let device: String

    public init(db: AppDatabase, companyID: UUID, device: String) {
        self.db = db
        self.companyID = companyID
        self.device = device
    }

    /// Import pliku: dekodowanie, rozpoznanie formatu, zapis transakcji i automatyczne dopasowanie
    /// do nieopłaconych faktur (`autoMatch`).
    @discardableResult
    public func importStatement(fileName: String, data: Data, preferredBankKeys: [String] = [], now: Date = Date()) throws -> BankStatement {
        let content = try StatementImporter.decode(data)
        let parsed = try StatementImporter.parse(content, preferredBankKeys: preferredBankKeys)
        return try db.writer.write { db in
            let statement = BankStatement(companyID: companyID, fileName: fileName, accountNumber: parsed.accountNumber,
                                          statementDate: parsed.statementDate, fileFormat: parsed.bankKey,
                                          rawContent: content, uploadedAt: now)
            try statement.insert(db)
            for tx in parsed.transactions {
                let row = BankTransaction(statementID: statement.id, transactionDate: tx.transactionDate, valueDate: tx.valueDate,
                                          amount: tx.amount, currency: tx.currency, isDebit: !tx.isCredit,
                                          description: tx.description, counterparty: tx.counterparty,
                                          reference: String(tx.reference.prefix(35)))
                try row.insert(db)
            }
            try Self.autoMatch(db, statementID: statement.id, companyID: companyID, now: now)
            return statement
        }
    }

    /// Faktury, które można ręcznie przypisać do przelewu: wszystkie nieopłacone.
    static let unpaidStatuses = InvoiceStatus.allCases.filter { $0 != .paid }.map(\.rawValue)

    /// Kandydaci automatycznego dopasowania. Wcześniej tylko „przekazano do opłacenia”, ale kto płaci
    /// poza aplikacją (bez plików przelewów), ma faktury w statusie „nowa” — matcher nie miał wtedy
    /// żadnych kandydatów. Faktury sporne są wstrzymane, więc automat ich nie proponuje.
    static let autoMatchStatuses = [InvoiceStatus.new, .accepted, .sentForPayment].map(\.rawValue)

    /// Proponuje dopasowania transakcjom wyciągu, które jeszcze ich nie mają. Pomija faktury opłacone
    /// i sporne oraz faktury dopasowane już do innej transakcji. Zwraca liczbę nowych propozycji.
    /// Propozycje pewne i możliwe (`bulkConfirmLevels`) są od razu zaznaczone do rozliczenia —
    /// użytkownik odznacza wyjątki, zamiast potwierdzać każdą z osobna. „Niepewne” czekają na decyzję.
    @discardableResult
    static func autoMatch(_ db: Database, statementID: UUID, companyID: UUID, now: Date = Date()) throws -> Int {
        let matched = Set(try UUID.fetchAll(db, sql: """
            SELECT m.bankTransactionId FROM transactionMatch m JOIN bankTransaction t ON t.id = m.bankTransactionId
            WHERE t.bankStatementId = ?
            """, arguments: [statementID]))
        let open = try BankTransaction.filter(Column("bankStatementId") == statementID).filter(Column("isDebit") == true)
            .order(Column("transactionDate"), Column("amount").desc).fetchAll(db)
            .filter { !matched.contains($0.id) }
        guard !open.isEmpty else { return 0 }
        let used = Set(try UUID.fetchAll(db, sql: """
            SELECT m.invoiceId FROM transactionMatch m JOIN invoice i ON i.id = m.invoiceId WHERE i.companyId = ?
            """, arguments: [companyID]))
        let candidates = try Invoice.filter(Column("companyId") == companyID)
            .filter(autoMatchStatuses.contains(Column("status"))).fetchAll(db)
            .filter { !used.contains($0.id) }
        let matches = InvoiceMatcher.assign(open.map(\.matchable), dates: open.map(\.transactionDate), candidates: candidates)
        for match in matches {
            let preselected = bulkConfirmLevels.contains(match.confidence)
            try TransactionMatch(transactionID: open[match.transactionIndex].id, invoiceID: match.invoiceID,
                                 type: match.type, confidence: match.confidence,
                                 isConfirmed: preselected, confirmedAt: preselected ? now : nil).insert(db)
        }
        return matches.count
    }

    /// „Szukaj ponownie”: odrzuca niepotwierdzone propozycje „po kwocie” i dopasowuje od nowa do aktualnych
    /// faktur (np. pobranych z KSeF po imporcie wyciągu). Potwierdzone i ręczne dopasowania zostają,
    /// podobnie jak pewne i możliwe, które użytkownik odznaczył — inaczej wróciłyby jako zaznaczone.
    /// Zwraca liczbę nowych propozycji.
    @discardableResult
    public func rematch(_ statementID: UUID, now: Date = Date()) throws -> Int {
        try db.writer.write { db in
            guard let statement = try BankStatement.filter(Column("companyId") == companyID).filter(key: statementID).fetchOne(db) else { return 0 }
            guard statement.status != .confirmed else { throw StatementRepositoryError.alreadyConfirmed }
            try db.execute(sql: """
                DELETE FROM transactionMatch WHERE isConfirmed = 0 AND matchType != ? AND confidence = ? AND bankTransactionId IN
                  (SELECT id FROM bankTransaction WHERE bankStatementId = ?)
                """, arguments: [MatchType.manual.rawValue, MatchConfidence.low.rawValue, statementID])
            return try Self.autoMatch(db, statementID: statementID, companyID: companyID, now: now)
        }
    }

    /// Poziomy pewności zaznaczane bez pytania: „pewne” i „możliwe” (zgodna kwota i numer faktury).
    /// „Niepewne” (sama kwota) zostają do ręcznego sprawdzenia.
    public static let bulkConfirmLevels: [MatchConfidence] = [.high, .medium]

    /// „Zaznacz wszystkie”: zaznacza odznaczone dopasowania z `bulkConfirmLevels` (np. z wyciągów
    /// zaimportowanych, zanim automat zaczął je zaznaczać sam). Zwraca ich liczbę.
    @discardableResult
    public func confirmProposals(_ statementID: UUID, now: Date = Date()) throws -> Int {
        try db.writer.write { db in
            let levels = Self.bulkConfirmLevels.map(\.rawValue)
            try db.execute(sql: """
                UPDATE transactionMatch SET isConfirmed = 1, confirmedAt = ?
                WHERE isConfirmed = 0 AND confidence IN (\(databaseQuestionMarks(count: levels.count)))
                  AND bankTransactionId IN (SELECT id FROM bankTransaction WHERE bankStatementId = ?)
                """, arguments: StatementArguments([now] + levels + [statementID]))
            return db.changesCount
        }
    }

    public func summaries() throws -> [StatementSummary] {
        let companyID = companyID
        return try db.reader.read { try Self.fetchSummaries($0, companyID: companyID) }
    }

    public func observeSummaries() -> ValueObservation<ValueReducers.Fetch<[StatementSummary]>> {
        let companyID = companyID
        return ValueObservation.tracking { try Self.fetchSummaries($0, companyID: companyID) }
    }

    static func fetchSummaries(_ db: Database, companyID: UUID) throws -> [StatementSummary] {
        let levels = bulkConfirmLevels.map(\.rawValue)
        return try BankStatement.filter(Column("companyId") == companyID).order(Column("uploadedAt").desc).fetchAll(db).map { s in
            let counts = try Row.fetchOne(db, sql: """
                SELECT
                  (SELECT COUNT(*) FROM bankTransaction WHERE bankStatementId = ? AND isDebit = 1) AS debits,
                  (SELECT COUNT(*) FROM transactionMatch m JOIN bankTransaction t ON t.id = m.bankTransactionId WHERE t.bankStatementId = ?) AS matches,
                  (SELECT COUNT(*) FROM transactionMatch m JOIN bankTransaction t ON t.id = m.bankTransactionId WHERE t.bankStatementId = ? AND m.isConfirmed = 1) AS confirmed,
                  (SELECT COUNT(*) FROM bankTransaction t WHERE t.bankStatementId = ? AND t.isDebit = 1
                     AND EXISTS (SELECT 1 FROM transactionMatch m WHERE m.bankTransactionId = t.id)
                     AND NOT EXISTS (SELECT 1 FROM transactionMatch m WHERE m.bankTransactionId = t.id
                       AND (m.isConfirmed = 1 OR m.matchType = ? OR m.confidence IN (\(databaseQuestionMarks(count: levels.count)))))) AS toCheck
                """, arguments: StatementArguments([s.id, s.id, s.id, s.id]) + StatementArguments([MatchType.manual.rawValue] + levels))!
            return StatementSummary(statement: s, debitCount: counts["debits"], matchCount: counts["matches"],
                                    confirmedCount: counts["confirmed"], toCheckCount: counts["toCheck"])
        }
    }

    public func statement(_ id: UUID) throws -> BankStatement? {
        try db.reader.read { try BankStatement.filter(Column("companyId") == companyID).filter(key: id).fetchOne($0) }
    }

    /// Transakcje wyciągu z dopasowaniami (obciążenia najpierw, w kolejności dat).
    public func review(_ statementID: UUID) throws -> [ReviewedTransaction] {
        try db.reader.read { try Self.fetchReview($0, statementID: statementID) }
    }

    public func observeReview(_ statementID: UUID) -> ValueObservation<ValueReducers.Fetch<[ReviewedTransaction]>> {
        ValueObservation.tracking { try Self.fetchReview($0, statementID: statementID) }
    }

    static func fetchReview(_ db: Database, statementID: UUID) throws -> [ReviewedTransaction] {
        let transactions = try BankTransaction.filter(Column("bankStatementId") == statementID)
            .order(Column("isDebit").desc, Column("transactionDate"), Column("amount").desc).fetchAll(db)
        return try transactions.map { tx in
            let matches = try TransactionMatch.filter(Column("bankTransactionId") == tx.id).fetchAll(db)
            let pairs = try matches.compactMap { m in try Invoice.fetchOne(db, key: m.invoiceID).map { (m, $0) } }
            return ReviewedTransaction(transaction: tx, matches: pairs)
        }
    }

    public func setConfirmed(_ matchID: UUID, _ confirmed: Bool, now: Date = Date()) throws {
        try db.writer.write { db in
            guard var match = try TransactionMatch.fetchOne(db, key: matchID) else { return }
            match.isConfirmed = confirmed
            match.confirmedAt = confirmed ? now : nil
            try match.update(db)
        }
    }

    /// Faktury, które można ręcznie przypisać do transakcji: wszystkie nieopłacone; najpierw te z identyczną kwotą.
    public func manualCandidates(for transaction: BankTransaction) throws -> [Invoice] {
        try db.reader.read { db in
            let invoices = try Invoice.filter(Column("companyId") == companyID)
                .filter(Self.unpaidStatuses.contains(Column("status")))
                .order(Column("paymentDueDate").ascNullsLast).fetchAll(db)
            return invoices.sorted { a, b in
                let ae = a.amountGross == transaction.amount, be = b.amountGross == transaction.amount
                return ae && !be
            }
        }
    }

    /// Ręczne przypisanie faktury — od razu potwierdzone. Zastępuje inne dopasowania tej transakcji
    /// (zmiana faktury w przelewie rozpoznanym błędnie).
    public func assignManually(transactionID: UUID, invoiceID: UUID, now: Date = Date()) throws {
        try db.writer.write { db in
            try TransactionMatch.filter(Column("bankTransactionId") == transactionID)
                .filter(Column("invoiceId") != invoiceID).deleteAll(db)
            if var existing = try TransactionMatch.filter(Column("bankTransactionId") == transactionID)
                .filter(Column("invoiceId") == invoiceID).fetchOne(db) {
                existing.isConfirmed = true
                existing.confirmedAt = now
                try existing.update(db)
                return
            }
            try TransactionMatch(transactionID: transactionID, invoiceID: invoiceID, type: .manual, confidence: .high,
                                 isConfirmed: true, confirmedAt: now).insert(db)
        }
    }

    public func removeMatch(_ matchID: UUID) throws {
        _ = try db.writer.write { try TransactionMatch.deleteOne($0, key: matchID) }
    }

    /// Zatwierdzenie: potwierdzone dopasowania → faktury „opłacona” (z historią), wyciąg „zatwierdzony”.
    /// Zwraca liczbę faktur oznaczonych jako opłacone.
    @discardableResult
    public func confirm(_ statementID: UUID, now: Date = Date()) throws -> Int {
        try db.writer.write { db in
            guard var statement = try BankStatement.filter(Column("companyId") == companyID).filter(key: statementID).fetchOne(db) else { return 0 }
            guard statement.status != .confirmed else { throw StatementRepositoryError.alreadyConfirmed }
            let matches = try TransactionMatch.fetchAll(db, sql: """
                SELECT m.* FROM transactionMatch m JOIN bankTransaction t ON t.id = m.bankTransactionId
                WHERE t.bankStatementId = ? AND m.isConfirmed = 1
                """, arguments: [statementID])
            guard !matches.isEmpty else { throw StatementRepositoryError.nothingConfirmed }
            var paid = 0
            for match in matches {
                if var invoice = try Invoice.fetchOne(db, key: match.invoiceID), invoice.companyID == companyID,
                   let change = invoice.forceStatus(.paid, note: "Zatwierdzony wyciąg \(statement.fileName)", at: now, device: device) {
                    try invoice.update(db)
                    try InvoiceStatusLogEntry(invoiceID: invoice.id, change: change, device: device).insert(db)
                    paid += 1
                }
                try db.execute(sql: "UPDATE bankTransaction SET isMatched = 1 WHERE id = ?", arguments: [match.transactionID])
            }
            statement.status = .confirmed
            statement.confirmedAt = now
            try statement.update(db)
            return paid
        }
    }

    public func delete(_ statementID: UUID) throws {
        _ = try db.writer.write { try BankStatement.filter(Column("companyId") == companyID).filter(key: statementID).deleteAll($0) }
    }
}
