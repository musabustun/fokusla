import FokusDomain
import Foundation

/// Deneme ekranlarının tek veri kaynağı: canlı denemeler ve `MockExamCalc` özetleri. Girdiler (`@Query`
/// sonucu) silinmişleri hariç tutar ve aynı `id`'li kopyaları tekilleştirir.
public struct MockExamData {
    /// Canlı denemeler, `id` ile.
    public let examsById: [UUID: MockExam]
    /// Özetler, EN YENİ ÜSTTE.
    public let summaries: [MockExamSummary]

    @MainActor
    public static func build(exams rawExams: [MockExam], sections rawSections: [MockExamSection]) -> MockExamData {
        let exams = EntityStore<MockExam>.deduplicated(rawExams.filter(\.isLive))
        let sections = EntityStore<MockExamSection>.deduplicated(rawSections.filter(\.isLive))
        return MockExamData(
            examsById: Dictionary(uniqueKeysWithValues: exams.map { ($0.id, $0) }),
            summaries: MockExamCalc.summaries(exams: exams.map(\.snapshot), sections: sections.map(\.snapshot)))
    }

    public var isEmpty: Bool { summaries.isEmpty }

    /// Denemenin özeti; yoksa (silinmiş) `nil`.
    public func summary(for examId: UUID) -> MockExamSummary? {
        summaries.first { $0.id == examId }
    }

    /// Aynı oturum türünden bir önceki deneme.
    public func previous(of summary: MockExamSummary) -> MockExamSummary? {
        MockExamCalc.previous(of: summary, in: summaries)
    }

    /// Kullanıcının denemelerinde görülen oturum türleri, TYT → AYT → YDT sırasıyla.
    public var examTypes: [ExamType] {
        let present = Set(summaries.map(\.exam))
        return ExamType.allCases.filter(present.contains)
    }
}
