import Foundation
import Testing

@testable import FokusDomain

// ÖSYM test yapısı — web `curriculum/structure.ts` ile aynı anahtarlar ve soru sayıları.
struct ExamTestCatalogTests {
    @Test func keysMatchWebStructureInBookletOrder() {
        #expect(
            ExamTestCatalog.all.map(\.key) == [
                "tyt-turkce", "tyt-sosyal-bilimler", "tyt-temel-matematik", "tyt-fen-bilimleri",
                "ayt-tde-sosyal-1", "ayt-sosyal-2", "ayt-matematik", "ayt-fen-bilimleri", "ydt-yabanci-dil",
            ])
    }

    @Test(arguments: ExamType.allCases)
    func testQuestionCountsSumToSessionTotal(exam: ExamType) {
        let sum = ExamTestCatalog.tests(for: exam).reduce(0) { $0 + $1.questionCount }
        #expect(sum == ExamTestCatalog.questionTotals[exam])
    }

    @Test func subjectKeysAreUniqueAcrossTests() {
        let keys = ExamTestCatalog.all.flatMap(\.subjectKeys)
        #expect(Set(keys).count == keys.count)
    }

    struct FieldCase: Sendable, CustomTestStringConvertible {
        var name: String
        var exam: ExamType
        var field: YksField?
        var expected: [String]
        var testDescription: String { name }
    }

    static let fieldCases: [FieldCase] = [
        FieldCase(
            name: "TYT alandan bağımsız", exam: .tyt, field: .soz,
            expected: ["tyt-turkce", "tyt-sosyal-bilimler", "tyt-temel-matematik", "tyt-fen-bilimleri"]),
        FieldCase(
            name: "AYT SAY = Matematik + Fen", exam: .ayt, field: .say,
            expected: ["ayt-matematik", "ayt-fen-bilimleri"]),
        FieldCase(
            name: "AYT EA = Edebiyat-Sosyal 1 + Matematik", exam: .ayt, field: .ea,
            expected: ["ayt-tde-sosyal-1", "ayt-matematik"]),
        FieldCase(
            name: "AYT SÖZ = Edebiyat-Sosyal 1 + Sosyal 2", exam: .ayt, field: .soz,
            expected: ["ayt-tde-sosyal-1", "ayt-sosyal-2"]),
        FieldCase(
            name: "AYT DİL → tüm testler", exam: .ayt, field: .dil,
            expected: ["ayt-tde-sosyal-1", "ayt-sosyal-2", "ayt-matematik", "ayt-fen-bilimleri"]),
        FieldCase(
            name: "AYT alan yok → tüm testler", exam: .ayt, field: nil,
            expected: ["ayt-tde-sosyal-1", "ayt-sosyal-2", "ayt-matematik", "ayt-fen-bilimleri"]),
        FieldCase(name: "YDT", exam: .ydt, field: .dil, expected: ["ydt-yabanci-dil"]),
    ]

    @Test(arguments: fieldCases)
    func testsForField(_ testCase: FieldCase) {
        #expect(ExamTestCatalog.tests(for: testCase.exam, field: testCase.field).map(\.key) == testCase.expected)
    }

    @Test func examsForField() {
        #expect(ExamTestCatalog.exams(for: .say) == [.tyt, .ayt])
        #expect(ExamTestCatalog.exams(for: .ea) == [.tyt, .ayt])
        #expect(ExamTestCatalog.exams(for: .soz) == [.tyt, .ayt])
        #expect(ExamTestCatalog.exams(for: .dil) == [.tyt, .ydt])
    }

    @Test func lookupAndOrder() {
        #expect(ExamTestCatalog.test(forKey: "ayt-matematik")?.questionCount == 40)
        #expect(ExamTestCatalog.test(forKey: "yok") == nil)
        #expect(ExamTestCatalog.order(ofKey: "tyt-turkce") == 0)
        #expect(ExamTestCatalog.order(ofKey: "ydt-yabanci-dil") == 8)
        #expect(ExamTestCatalog.order(ofKey: "bilinmeyen") == ExamTestCatalog.all.count)
    }
}
