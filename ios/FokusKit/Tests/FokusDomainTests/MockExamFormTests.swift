import Foundation
import Testing

@testable import FokusDomain

// Deneme formu: otomatik boş, çözülmeyen testler, sınırlar, metin ve sıralama doğrulaması.

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private let today = Date(timeIntervalSince1970: 1_780_000_000)

private func tytValues(_ counts: [String: MockExamForm.CountValues] = [:]) -> MockExamForm.Values {
    MockExamForm.Values(exam: .tyt, field: .say, date: today, counts: counts)
}

private func counts(_ c: String, _ w: String) -> MockExamForm.CountValues {
    MockExamForm.CountValues(correct: c, wrong: w)
}

private func errors(_ values: MockExamForm.Values) -> [MockExamForm.Field: String] {
    if case .invalid(let errors) = MockExamForm.validate(values, today: today, calendar: utc) { return errors }
    return [:]
}

private func input(_ values: MockExamForm.Values) -> MockExamForm.Input? {
    if case .valid(let input) = MockExamForm.validate(values, today: today, calendar: utc) { return input }
    return nil
}

struct MockExamFormTests {
    @Test func validFormComputesBlankAndSkipsEmptyTests() {
        let result = input(
            tytValues([
                "tyt-turkce": counts("30", "8"),
                "tyt-fen-bilimleri": counts("", ""),
                "tyt-temel-matematik": counts(" 20 ", ""),
            ]))
        #expect(
            result?.sections == [
                MockExamForm.SectionInput(testKey: "tyt-turkce", correct: 30, wrong: 8, blank: 2),
                MockExamForm.SectionInput(testKey: "tyt-temel-matematik", correct: 20, wrong: 0, blank: 20),
            ])
        #expect(result?.title == nil)
        #expect(result?.nationalRank == nil)
    }

    @Test func zeroZeroMeansAllBlank() {
        let result = input(tytValues(["tyt-sosyal-bilimler": counts("0", "0")]))
        #expect(result?.sections.first?.blank == 20)
    }

    @Test func noTestsEntered() {
        #expect(errors(tytValues()) == [.tests: MockExamForm.Message.noTests])
    }

    @Test func invalidCountsReportedPerFieldWithoutNoTestsError() {
        let found = errors(tytValues(["tyt-turkce": counts("3a", "-1")]))
        #expect(found[.correct(testKey: "tyt-turkce")] == MockExamForm.Message.countInvalid)
        #expect(found[.wrong(testKey: "tyt-turkce")] == MockExamForm.Message.countInvalid)
        #expect(found[.tests] == nil)
    }

    @Test func totalExceedingQuestionCount() {
        let found = errors(tytValues(["tyt-fen-bilimleri": counts("15", "6")]))
        #expect(found[.total(testKey: "tyt-fen-bilimleri")] == "Doğru + yanlış en fazla 20 olabilir.")
    }

    @Test func hugeCountsDoNotOverflow() {
        let huge = counts("9000000000000000000", "9000000000000000000")
        let turkce = ExamTestCatalog.test(forKey: "tyt-turkce")!
        #expect(MockExamForm.previewScore(tytValues(["tyt-turkce": huge]), test: turkce) == nil)
        #expect(errors(tytValues(["tyt-turkce": huge]))[.total(testKey: "tyt-turkce")] != nil)
        #expect(errors(tytValues(["tyt-turkce": counts("99999999999999999999", "0")]))[.correct(testKey: "tyt-turkce")] != nil)
    }

    @Test func totalEqualToQuestionCountIsValid() {
        #expect(input(tytValues(["tyt-fen-bilimleri": counts("14", "6")]))?.sections.first?.blank == 0)
    }

    @Test func hiddenTestsAreIgnored() {
        var values = MockExamForm.Values(
            exam: .ayt, field: .say, date: today,
            counts: ["ayt-sosyal-2": counts("99", "99"), "ayt-matematik": counts("30", "4")])
        #expect(input(values)?.sections.map(\.testKey) == ["ayt-matematik"])
        values.field = .soz
        #expect(errors(values)[.total(testKey: "ayt-sosyal-2")] != nil)
    }

    @Test func futureDateRejected() {
        var values = tytValues(["tyt-turkce": counts("1", "0")])
        values.date = today.addingTimeInterval(86_400)
        #expect(errors(values)[.date] == MockExamForm.Message.dateInFuture)
    }

    @Test func textsTrimmedAndLimited() {
        var values = tytValues(["tyt-turkce": counts("1", "0")])
        values.title = "  TYT-5  "
        values.publisherName = "\n"
        values.note = "  Paragrafta zaman kaybettim. "
        let result = input(values)
        #expect(result?.title == "TYT-5")
        #expect(result?.publisherName == nil)
        #expect(result?.note == "Paragrafta zaman kaybettim.")

        values.title = String(repeating: "a", count: MockExamForm.maxTextLength + 1)
        values.publisherName = String(repeating: "b", count: MockExamForm.maxTextLength + 1)
        values.note = String(repeating: "c", count: MockExamForm.maxNoteLength + 1)
        let found = errors(values)
        #expect(found[.title] == MockExamForm.Message.textTooLong)
        #expect(found[.publisherName] == MockExamForm.Message.textTooLong)
        #expect(found[.note] == MockExamForm.Message.noteTooLong)
    }

    @Test(arguments: [("", nil), ("1250", 1250), (" 7 ", 7)] as [(String, Int?)])
    func validRanks(raw: String, expected: Int?) {
        var values = tytValues(["tyt-turkce": counts("1", "0")])
        values.nationalRank = raw
        values.provinceRank = raw
        #expect(input(values)?.nationalRank == expected)
        #expect(input(values)?.provinceRank == expected)
    }

    @Test(arguments: ["0", "-3", "1.5", "abc"])
    func invalidRanks(raw: String) {
        var values = tytValues(["tyt-turkce": counts("1", "0")])
        values.nationalRank = raw
        values.provinceRank = raw
        let found = errors(values)
        #expect(found[.nationalRank] == MockExamForm.Message.rankInvalid)
        #expect(found[.provinceRank] == MockExamForm.Message.rankInvalid)
    }

    @Test func previewScoreAndNet() {
        let values = tytValues([
            "tyt-turkce": counts("30", "8"), "tyt-fen-bilimleri": counts("19", "5"),
            "tyt-temel-matematik": counts("20", ""),
        ])
        let turkce = ExamTestCatalog.test(forKey: "tyt-turkce")!
        let fen = ExamTestCatalog.test(forKey: "tyt-fen-bilimleri")!
        let sosyal = ExamTestCatalog.test(forKey: "tyt-sosyal-bilimler")!
        #expect(MockExamForm.previewScore(values, test: turkce)?.blank == 2)
        #expect(MockExamForm.previewScore(values, test: fen) == nil)
        #expect(MockExamForm.previewScore(values, test: sosyal) == nil)
        #expect(MockExamForm.previewNet(values) == 48)
        #expect(MockExamForm.previewNet(tytValues()) == nil)
    }

    @Test func editingValuesRoundTrip() {
        let values = MockExamForm.values(
            exam: .ayt, field: .ea, title: "AYT-2", publisherName: nil, takenAt: today,
            scores: [MockExamTestScore(testKey: "ayt-matematik", correct: 25, wrong: 7, blank: 8)],
            nationalRank: 4200, provinceRank: nil, note: nil)
        #expect(values.counts(for: "ayt-matematik") == counts("25", "7"))
        #expect(values.counts(for: "ayt-tde-sosyal-1") == counts("", ""))
        #expect(values.nationalRank == "4200")
        #expect(values.provinceRank == "")
        #expect(values.title == "AYT-2")
        #expect(values.publisherName == "")
        #expect(
            input(values)?.sections == [
                MockExamForm.SectionInput(testKey: "ayt-matematik", correct: 25, wrong: 7, blank: 8)
            ])
    }

    @Test func emptyValuesDefaultToTyt() {
        let values = MockExamForm.emptyValues(today: today, field: .dil)
        #expect(values.exam == .tyt)
        #expect(values.field == .dil)
        #expect(values.visibleTests.count == 4)
    }
}
