import Foundation

/// Deneme formu — SAF yardımcılar. Her test için yalnızca doğru ve yanlış girilir; boş, testin resmî
/// soru sayısından otomatik hesaplanır (B = soru − D − Y). İki alanı da boş bırakılan test
/// "çözülmedi" sayılır ve kaydedilmez; yalnızca birini doldurmak diğerini 0 yapar.
public enum MockExamForm {
    /// Başlık ve yayın adı azami uzunluğu.
    public static let maxTextLength = 80
    /// Not azami uzunluğu.
    public static let maxNoteLength = 500

    /// Bir testin ham girişleri.
    public struct CountValues: Sendable, Equatable {
        public var correct: String
        public var wrong: String

        public init(correct: String = "", wrong: String = "") {
            self.correct = correct
            self.wrong = wrong
        }

        var isEmpty: Bool {
            correct.trimmingCharacters(in: .whitespaces).isEmpty
                && wrong.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    public struct Values: Sendable, Equatable {
        public var exam: ExamType
        public var field: YksField
        public var title: String
        public var publisherName: String
        public var date: Date
        /// `testKey` → girişler. Görünmeyen testlerin girişleri yok sayılır.
        public var counts: [String: CountValues]
        public var nationalRank: String
        public var provinceRank: String
        public var note: String

        public init(
            exam: ExamType, field: YksField, title: String = "", publisherName: String = "", date: Date,
            counts: [String: CountValues] = [:], nationalRank: String = "", provinceRank: String = "",
            note: String = ""
        ) {
            self.exam = exam
            self.field = field
            self.title = title
            self.publisherName = publisherName
            self.date = date
            self.counts = counts
            self.nationalRank = nationalRank
            self.provinceRank = provinceRank
            self.note = note
        }

        /// Formda gösterilen testler (oturum + alan).
        public var visibleTests: [ExamTest] { ExamTestCatalog.tests(for: exam, field: field) }

        /// Testin girişleri (yoksa boş).
        public func counts(for key: String) -> CountValues { counts[key] ?? CountValues() }
    }

    public enum Field: Hashable, Sendable {
        case title, publisherName, date, nationalRank, provinceRank, note
        /// Hiç test girilmedi.
        case tests
        case correct(testKey: String)
        case wrong(testKey: String)
        /// D + Y soru sayısını aşıyor.
        case total(testKey: String)
    }

    public struct SectionInput: Sendable, Equatable {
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
    }

    /// Geçerli formdan kaydedilecek girdi.
    public struct Input: Sendable, Equatable {
        public var exam: ExamType
        public var field: YksField
        public var title: String?
        public var publisherName: String?
        public var date: Date
        /// Girilen testler, kitapçık sırasıyla.
        public var sections: [SectionInput]
        public var nationalRank: Int?
        public var provinceRank: Int?
        public var note: String?

        public init(
            exam: ExamType, field: YksField, title: String? = nil, publisherName: String? = nil, date: Date,
            sections: [SectionInput], nationalRank: Int? = nil, provinceRank: Int? = nil, note: String? = nil
        ) {
            self.exam = exam
            self.field = field
            self.title = title
            self.publisherName = publisherName
            self.date = date
            self.sections = sections
            self.nationalRank = nationalRank
            self.provinceRank = provinceRank
            self.note = note
        }
    }

    public enum Validation: Sendable, Equatable {
        case valid(Input)
        case invalid([Field: String])
    }

    public enum Message {
        public static let countInvalid = "Negatif olmayan bir tam sayı gir."
        public static let noTests = "En az bir testin doğru ve yanlış sayısını gir."
        public static let dateInFuture = "Gelecekteki bir tarih seçilemez."
        public static let textTooLong = "En fazla \(maxTextLength) karakter olabilir."
        public static let noteTooLong = "En fazla \(maxNoteLength) karakter olabilir."
        public static let rankInvalid = "Sıralama 1 veya daha büyük bir tam sayı olmalı."

        /// D + Y testin soru sayısını aşınca.
        public static func totalExceeds(questionCount: Int) -> String {
            "Doğru + yanlış en fazla \(questionCount) olabilir."
        }
    }

    // MARK: - Başlangıç değerleri

    /// Yeni deneme: varsayılan TYT, bugünün tarihi.
    public static func emptyValues(today: Date, field: YksField, exam: ExamType = .tyt) -> Values {
        Values(exam: exam, field: field, date: today)
    }

    /// Düzenleme için mevcut denemeden form.
    public static func values(
        exam: ExamType, field: YksField, title: String?, publisherName: String?, takenAt: Date,
        scores: [MockExamTestScore], nationalRank: Int?, provinceRank: Int?, note: String?
    ) -> Values {
        var counts: [String: CountValues] = [:]
        for score in scores {
            counts[score.testKey] = CountValues(correct: String(score.correct), wrong: String(score.wrong))
        }
        return Values(
            exam: exam, field: field, title: title ?? "", publisherName: publisherName ?? "", date: takenAt,
            counts: counts, nationalRank: nationalRank.map(String.init) ?? "",
            provinceRank: provinceRank.map(String.init) ?? "", note: note ?? "")
    }

    // MARK: - Ayrıştırma

    private static func isDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Boş alan 0 sayılır; geçersizse `nil`.
    private static func parseCount(_ raw: String) -> Int? {
        let value = raw.trimmingCharacters(in: .whitespaces)
        if value.isEmpty { return 0 }
        return isDigits(value) ? Int(value) : nil
    }

    private static func optionalText(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// D + Y ≤ soru sayısı. Toplama yapılmaz: çok uzun girişlerde `Int` taşıp uygulamayı çökertmesin.
    private static func fits(correct: Int, wrong: Int, questionCount: Int) -> Bool {
        wrong <= questionCount && correct <= questionCount - wrong
    }

    /// Önizleme: girilmiş ve geçerli bir testin sonucu (B otomatik); boş, geçersiz ya da soru
    /// sayısını aşıyorsa `nil`.
    public static func previewScore(_ values: Values, test: ExamTest) -> MockExamTestScore? {
        let raw = values.counts(for: test.key)
        guard !raw.isEmpty, let correct = parseCount(raw.correct), let wrong = parseCount(raw.wrong),
            fits(correct: correct, wrong: wrong, questionCount: test.questionCount)
        else { return nil }
        return MockExamTestScore(
            testKey: test.key, correct: correct, wrong: wrong, blank: test.questionCount - correct - wrong)
    }

    /// Önizleme: görünen ve geçerli testlerin toplam neti; hiçbiri yoksa `nil`.
    public static func previewNet(_ values: Values) -> Double? {
        let scores = values.visibleTests.compactMap { previewScore(values, test: $0) }
        return scores.isEmpty ? nil : scores.reduce(0) { $0 + $1.net }
    }

    // MARK: - Doğrulama

    private static func validateSections(_ values: Values, errors: inout [Field: String]) -> [SectionInput] {
        var sections: [SectionInput] = []
        for test in values.visibleTests {
            let raw = values.counts(for: test.key)
            if raw.isEmpty { continue }
            let correct = parseCount(raw.correct)
            let wrong = parseCount(raw.wrong)
            if correct == nil { errors[.correct(testKey: test.key)] = Message.countInvalid }
            if wrong == nil { errors[.wrong(testKey: test.key)] = Message.countInvalid }
            guard let correct, let wrong else { continue }
            guard fits(correct: correct, wrong: wrong, questionCount: test.questionCount) else {
                errors[.total(testKey: test.key)] = Message.totalExceeds(questionCount: test.questionCount)
                continue
            }
            sections.append(
                SectionInput(
                    testKey: test.key, correct: correct, wrong: wrong,
                    blank: test.questionCount - correct - wrong))
        }
        return sections
    }

    private static func parseRank(_ raw: String, field: Field, errors: inout [Field: String]) -> Int? {
        let value = raw.trimmingCharacters(in: .whitespaces)
        if value.isEmpty { return nil }
        guard isDigits(value), let rank = Int(value), rank >= 1 else {
            errors[field] = Message.rankInvalid
            return nil
        }
        return rank
    }

    private static func isTestError(_ field: Field) -> Bool {
        switch field {
        case .correct, .wrong, .total: true
        default: false
        }
    }

    /// Formu doğrular; geçerliyse kaydedilecek girdiyi, değilse alan bazlı Türkçe hataları döner.
    public static func validate(_ values: Values, today: Date, calendar: Calendar = .current) -> Validation {
        var errors: [Field: String] = [:]
        let sections = validateSections(values, errors: &errors)
        if sections.isEmpty && !errors.keys.contains(where: isTestError) { errors[.tests] = Message.noTests }

        if Identifiers.isoDate(values.date, calendar: calendar) > Identifiers.isoDate(today, calendar: calendar) {
            errors[.date] = Message.dateInFuture
        }
        let title = optionalText(values.title)
        let publisherName = optionalText(values.publisherName)
        let note = optionalText(values.note)
        if (title?.count ?? 0) > maxTextLength { errors[.title] = Message.textTooLong }
        if (publisherName?.count ?? 0) > maxTextLength { errors[.publisherName] = Message.textTooLong }
        if (note?.count ?? 0) > maxNoteLength { errors[.note] = Message.noteTooLong }
        let nationalRank = parseRank(values.nationalRank, field: .nationalRank, errors: &errors)
        let provinceRank = parseRank(values.provinceRank, field: .provinceRank, errors: &errors)

        guard errors.isEmpty else { return .invalid(errors) }
        return .valid(
            Input(
                exam: values.exam, field: values.field, title: title, publisherName: publisherName,
                date: values.date, sections: sections, nationalRank: nationalRank, provinceRank: provinceRank,
                note: note))
    }
}
