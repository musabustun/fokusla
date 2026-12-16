import Foundation

/// Bir denemenin tek bir testindeki sonuç (ör. TYT Temel Matematik: 28 D, 8 Y, 4 B).
public struct MockExamTestScore: Sendable, Equatable {
    public var testKey: String
    public var correct: Int
    public var wrong: Int
    public var blank: Int

    public init(testKey: String, correct: Int, wrong: Int, blank: Int) {
        self.testKey = testKey
        self.correct = correct
        self.wrong = wrong
        self.blank = blank
    }

    /// D − Y/4.
    public var net: Double { TestsCalc.computeNet(correct: correct, wrong: wrong) }
}

/// Bir denemenin özeti: testleri (kitapçık sırasıyla) ve toplamları.
public struct MockExamSummary: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var exam: ExamType
    public var field: YksField?
    public var takenAt: Date
    public var tests: [MockExamTestScore]

    public init(id: UUID, exam: ExamType, field: YksField?, takenAt: Date, tests: [MockExamTestScore]) {
        self.id = id
        self.exam = exam
        self.field = field
        self.takenAt = takenAt
        self.tests = tests
    }

    public var correct: Int { tests.reduce(0) { $0 + $1.correct } }
    public var wrong: Int { tests.reduce(0) { $0 + $1.wrong } }
    public var blank: Int { tests.reduce(0) { $0 + $1.blank } }
    /// Testlerin netlerinin toplamı (= toplam D − toplam Y/4).
    public var net: Double { TestsCalc.computeNet(correct: correct, wrong: wrong) }

    /// Testin sonucu; denemede o test yoksa `nil`.
    public func score(forTest key: String) -> MockExamTestScore? {
        tests.first { $0.testKey == key }
    }
}

/// Bir oturum türünün (TYT/AYT/YDT) deneme istatistikleri.
public struct MockExamStats: Sendable, Equatable {
    public var exam: ExamType
    public var count: Int
    /// En yeni denemenin toplam neti.
    public var lastNet: Double
    /// En yeni denemenin bir öncekine göre farkı; tek deneme varsa `nil`.
    public var changeFromPrevious: Double?
    /// Son `recentLimit` denemenin ortalama neti.
    public var recentAverageNet: Double
    public var bestNet: Double

    public init(
        exam: ExamType, count: Int, lastNet: Double, changeFromPrevious: Double?, recentAverageNet: Double,
        bestNet: Double
    ) {
        self.exam = exam
        self.count = count
        self.lastNet = lastNet
        self.changeFromPrevious = changeFromPrevious
        self.recentAverageNet = recentAverageNet
        self.bestNet = bestNet
    }
}

/// Deneme net trendinin bir noktası (bir deneme).
public struct MockExamTrendPoint: Sendable, Equatable {
    public var examId: UUID
    public var takenAt: Date
    public var net: Double

    public init(examId: UUID, takenAt: Date, net: Double) {
        self.examId = examId
        self.takenAt = takenAt
        self.net = net
    }
}

/// Deneme analizi hesapları — SAF fonksiyonlar (SwiftUI/SwiftData yok, `Date()` çağrılmaz).
///
/// Kurallar:
///  - Net SAKLANMAZ: test neti = D − Y/4, deneme neti = testlerin toplamı.
///  - Silinmiş denemeler ve silinmiş bölümler yok sayılır; denemesi olmayan bölüm hiçbir özete girmez.
///  - Aynı (deneme, test, ders) için birden çok canlı satır (senkron birleşmesi) → en yeni `updatedAt`
///    kazanır; eşitse küçük harfli `id` dizgesi küçük olan (deterministik).
///  - Bir testin ders kırılımı satırları (`subjectId != nil`) varsa test sonucu onların TOPLAMIDIR;
///    yoksa testin toplam satırı (`subjectId == nil`) kullanılır.
///  - Testler kitapçık sırasıyla (`ExamTestCatalog.order`), bilinmeyen anahtarlar sonda ada göre.
public enum MockExamCalc {
    /// İstatistiklerde "son denemeler" ortalamasına giren deneme sayısı.
    public static let recentLimit = 5

    // MARK: - Testler

    /// Bir denemenin bölümlerinden test sonuçları (bölümler zaten o denemeye ait olmalı).
    public static func testScores(_ sections: [MockExamSectionSnapshot]) -> [MockExamTestScore] {
        let winners = latestRows(sections.filter { $0.deletedAt == nil })
        var totalsRow: [String: MockExamSectionSnapshot] = [:]
        var subjectRows: [String: [MockExamSectionSnapshot]] = [:]
        for row in winners {
            if row.subjectId == nil {
                totalsRow[row.testKey] = row
            } else {
                subjectRows[row.testKey, default: []].append(row)
            }
        }
        let keys = Set(totalsRow.keys).union(subjectRows.keys)
        return keys.sorted(by: isBookletOrdered).compactMap { key in
            if let rows = subjectRows[key], !rows.isEmpty {
                return MockExamTestScore(
                    testKey: key, correct: rows.reduce(0) { $0 + $1.correct },
                    wrong: rows.reduce(0) { $0 + $1.wrong }, blank: rows.reduce(0) { $0 + $1.blank })
            }
            guard let row = totalsRow[key] else { return nil }
            return MockExamTestScore(testKey: key, correct: row.correct, wrong: row.wrong, blank: row.blank)
        }
    }

    private struct RowKey: Hashable {
        var testKey: String
        var subjectId: UUID?
    }

    /// Her (test, ders) için tek satır: en yeni `updatedAt`, eşitse küçük `id` dizgesi.
    private static func latestRows(_ rows: [MockExamSectionSnapshot]) -> [MockExamSectionSnapshot] {
        var winners: [RowKey: MockExamSectionSnapshot] = [:]
        for row in rows {
            let key = RowKey(testKey: row.testKey, subjectId: row.subjectId)
            if let current = winners[key], !isNewer(row, than: current) { continue }
            winners[key] = row
        }
        return Array(winners.values)
    }

    private static func isNewer(_ a: MockExamSectionSnapshot, than b: MockExamSectionSnapshot) -> Bool {
        if a.updatedAt != b.updatedAt { return a.updatedAt > b.updatedAt }
        return Identifiers.lowercasedString(a.id) < Identifiers.lowercasedString(b.id)
    }

    private static func isBookletOrdered(_ a: String, _ b: String) -> Bool {
        let (oa, ob) = (ExamTestCatalog.order(ofKey: a), ExamTestCatalog.order(ofKey: b))
        return oa != ob ? oa < ob : a < b
    }

    // MARK: - Denemeler

    /// Tek bir denemenin özeti; bölümler içinden yalnızca bu denemeye ait olanlar alınır.
    public static func summarize(
        _ exam: MockExamSnapshot, sections: [MockExamSectionSnapshot]
    ) -> MockExamSummary {
        MockExamSummary(
            id: exam.id, exam: exam.exam, field: exam.field, takenAt: exam.takenAt,
            tests: testScores(sections.filter { $0.examId == exam.id }))
    }

    /// Silinmemiş denemelerin özetleri, EN YENİ ÜSTTE (`takenAt` azalan; eşitse küçük `id` dizgesi önce).
    public static func summaries(
        exams: [MockExamSnapshot], sections: [MockExamSectionSnapshot]
    ) -> [MockExamSummary] {
        var byExam: [UUID: [MockExamSectionSnapshot]] = [:]
        for section in sections {
            guard let examId = section.examId else { continue }
            byExam[examId, default: []].append(section)
        }
        return exams
            .filter { $0.deletedAt == nil }
            .sorted(by: isNewestFirst)
            .map { summarize($0, sections: byExam[$0.id] ?? []) }
    }

    private static func isNewestFirst(_ a: MockExamSnapshot, _ b: MockExamSnapshot) -> Bool {
        if a.takenAt != b.takenAt { return a.takenAt > b.takenAt }
        return Identifiers.lowercasedString(a.id) < Identifiers.lowercasedString(b.id)
    }

    /// Aynı oturum türünden bir önceki deneme. `summaries` EN YENİ ÜSTTE sıralı olmalı
    /// (`summaries(exams:sections:)` çıktısı).
    public static func previous(
        of summary: MockExamSummary, in summaries: [MockExamSummary]
    ) -> MockExamSummary? {
        guard let index = summaries.firstIndex(where: { $0.id == summary.id }) else { return nil }
        return summaries[(index + 1)...].first { $0.exam == summary.exam }
    }

    /// Test bazında net farkı (bu − önceki); yalnızca iki denemede de bulunan testler.
    public static func netChanges(
        from previous: MockExamSummary, to current: MockExamSummary
    ) -> [String: Double] {
        var changes: [String: Double] = [:]
        for score in current.tests {
            guard let old = previous.score(forTest: score.testKey) else { continue }
            changes[score.testKey] = score.net - old.net
        }
        return changes
    }

    // MARK: - İstatistik ve trend

    /// Bir oturum türünün istatistikleri; o türde deneme yoksa `nil`. `summaries` EN YENİ ÜSTTE sıralı.
    /// `recentLimit` 1'den küçükse 1 sayılır.
    public static func stats(
        _ summaries: [MockExamSummary], exam: ExamType, recentLimit: Int = recentLimit
    ) -> MockExamStats? {
        let ofExam = summaries.filter { $0.exam == exam }
        guard let last = ofExam.first else { return nil }
        let recent = ofExam.prefix(Swift.max(1, recentLimit))
        return MockExamStats(
            exam: exam, count: ofExam.count, lastNet: last.net,
            changeFromPrevious: ofExam.dropFirst().first.map { last.net - $0.net },
            recentAverageNet: recent.reduce(0) { $0 + $1.net } / Double(recent.count),
            bestNet: ofExam.map(\.net).max() ?? last.net)
    }

    /// Bir oturum türünün toplam net trendi, ESKİDEN YENİYE. `summaries` EN YENİ ÜSTTE sıralı.
    public static func trend(_ summaries: [MockExamSummary], exam: ExamType) -> [MockExamTrendPoint] {
        summaries
            .filter { $0.exam == exam }
            .reversed()
            .map { MockExamTrendPoint(examId: $0.id, takenAt: $0.takenAt, net: $0.net) }
    }
}
