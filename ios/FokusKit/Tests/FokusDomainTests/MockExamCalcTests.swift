import Foundation
import Testing

@testable import FokusDomain

// Deneme analizi hesapları: bölüm önceliği, senkron kopyaları, sıralama, istatistik, trend.

private let examA = UUID(uuidString: "eeeeeeee-0000-4000-8000-000000000001")!
private let examB = UUID(uuidString: "eeeeeeee-0000-4000-8000-000000000002")!
private let examC = UUID(uuidString: "eeeeeeee-0000-4000-8000-000000000003")!
private let math = UUID(uuidString: "aaaaaaaa-0000-4000-8000-000000000001")!
private let geometry = UUID(uuidString: "aaaaaaaa-0000-4000-8000-000000000002")!
private let rowLow = UUID(uuidString: "cccccccc-0000-4000-8000-000000000001")!
private let rowHigh = UUID(uuidString: "cccccccc-0000-4000-8000-000000000002")!

private func day(_ day: Int) -> Date { Date(timeIntervalSince1970: TimeInterval(day) * 86_400) }

private func section(
    id: UUID = UUID(), exam: UUID? = examA, _ key: String, subject: UUID? = nil, _ c: Int, _ w: Int, _ b: Int,
    updated: Int = 0, deleted: Bool = false
) -> MockExamSectionSnapshot {
    MockExamSectionSnapshot(
        id: id, examId: exam, testKey: key, subjectId: subject, correct: c, wrong: w, blank: b,
        updatedAt: day(updated), deletedAt: deleted ? day(99) : nil)
}

private func summary(_ id: UUID, _ exam: ExamType, day d: Int, _ tests: [MockExamTestScore]) -> MockExamSummary {
    MockExamSummary(id: id, exam: exam, field: .say, takenAt: day(d), tests: tests)
}

private func score(_ key: String, _ c: Int, _ w: Int, _ b: Int = 0) -> MockExamTestScore {
    MockExamTestScore(testKey: key, correct: c, wrong: w, blank: b)
}

struct MockExamCalcTests {
    // MARK: - testScores

    @Test func emptySectionsGiveNoScores() {
        #expect(MockExamCalc.testScores([]).isEmpty)
    }

    @Test func scoresAreInBookletOrderWithNet() {
        let scores = MockExamCalc.testScores([
            section("tyt-fen-bilimleri", 10, 4, 6),
            section("tyt-turkce", 30, 8, 2),
        ])
        #expect(scores.map(\.testKey) == ["tyt-turkce", "tyt-fen-bilimleri"])
        #expect(scores[0].net == 28)
        #expect(scores[1].net == 9)
    }

    @Test func unknownKeysGoLastSortedByName() {
        let scores = MockExamCalc.testScores([
            section("zz-ozel", 1, 0, 0), section("aa-ozel", 1, 0, 0), section("tyt-turkce", 1, 0, 0),
        ])
        #expect(scores.map(\.testKey) == ["tyt-turkce", "aa-ozel", "zz-ozel"])
    }

    @Test func deletedSectionsAreIgnored() {
        let scores = MockExamCalc.testScores([section("tyt-turkce", 30, 8, 2, deleted: true)])
        #expect(scores.isEmpty)
    }

    @Test func subjectRowsOverrideTotalsRowAndAreSummed() {
        let scores = MockExamCalc.testScores([
            section("tyt-temel-matematik", 1, 1, 38),
            section("tyt-temel-matematik", subject: math, 20, 4, 6),
            section("tyt-temel-matematik", subject: geometry, 6, 2, 2),
        ])
        #expect(scores == [score("tyt-temel-matematik", 26, 6, 8)])
    }

    @Test func deletedSubjectRowsFallBackToTotalsRow() {
        let scores = MockExamCalc.testScores([
            section("tyt-temel-matematik", 25, 5, 10),
            section("tyt-temel-matematik", subject: math, 20, 4, 6, deleted: true),
        ])
        #expect(scores == [score("tyt-temel-matematik", 25, 5, 10)])
    }

    @Test func syncDuplicatesNewestUpdatedWins() {
        let scores = MockExamCalc.testScores([
            section("tyt-turkce", 20, 0, 20, updated: 1),
            section("tyt-turkce", 30, 0, 10, updated: 2),
        ])
        #expect(scores == [score("tyt-turkce", 30, 0, 10)])
    }

    @Test func syncDuplicatesSameUpdatedSmallestIdWins() {
        let scores = MockExamCalc.testScores([
            section(id: rowHigh, "tyt-turkce", 20, 0, 20, updated: 1),
            section(id: rowLow, "tyt-turkce", 30, 0, 10, updated: 1),
        ])
        #expect(scores == [score("tyt-turkce", 30, 0, 10)])
    }

    // MARK: - summaries

    @Test func summariesNewestFirstSkipDeletedExamsAndForeignSections() {
        let exams = [
            MockExamSnapshot(id: examA, exam: .tyt, field: .say, takenAt: day(1)),
            MockExamSnapshot(id: examB, exam: .tyt, field: .say, takenAt: day(5)),
            MockExamSnapshot(id: examC, exam: .ayt, field: .say, takenAt: day(9), deletedAt: day(10)),
        ]
        let sections = [
            section(exam: examA, "tyt-turkce", 20, 4, 16),
            section(exam: examB, "tyt-turkce", 30, 8, 2),
            section(exam: examC, "ayt-matematik", 30, 0, 10),
            section(exam: nil, "tyt-turkce", 40, 0, 0),
        ]
        let result = MockExamCalc.summaries(exams: exams, sections: sections)
        #expect(result.map(\.id) == [examB, examA])
        #expect(result[0].net == 28)
        #expect(result[1].net == 19)
    }

    @Test func summariesSameTakenAtOrderedById() {
        let exams = [
            MockExamSnapshot(id: examB, exam: .tyt, takenAt: day(1)),
            MockExamSnapshot(id: examA, exam: .tyt, takenAt: day(1)),
        ]
        #expect(MockExamCalc.summaries(exams: exams, sections: []).map(\.id) == [examA, examB])
    }

    @Test func summaryTotalsAcrossTests() {
        let value = summary(
            examA, .tyt, day: 1, [score("tyt-turkce", 30, 8, 2), score("tyt-temel-matematik", 20, 4, 16)])
        #expect(value.correct == 50)
        #expect(value.wrong == 12)
        #expect(value.blank == 18)
        #expect(value.net == 47)
        #expect(value.score(forTest: "tyt-turkce")?.net == 28)
        #expect(value.score(forTest: "tyt-fen-bilimleri") == nil)
    }

    // MARK: - previous / netChanges

    @Test func previousSkipsOtherExamTypes() {
        let list = [
            summary(examC, .tyt, day: 9, []),
            summary(examB, .ayt, day: 5, []),
            summary(examA, .tyt, day: 1, []),
        ]
        #expect(MockExamCalc.previous(of: list[0], in: list)?.id == examA)
        #expect(MockExamCalc.previous(of: list[2], in: list) == nil)
        #expect(MockExamCalc.previous(of: summary(UUID(), .tyt, day: 3, []), in: list) == nil)
    }

    @Test func netChangesOnlyForSharedTests() {
        let old = summary(examA, .tyt, day: 1, [score("tyt-turkce", 20, 4), score("tyt-fen-bilimleri", 5, 0)])
        let new = summary(examB, .tyt, day: 2, [score("tyt-turkce", 30, 8), score("tyt-temel-matematik", 10, 0)])
        #expect(MockExamCalc.netChanges(from: old, to: new) == ["tyt-turkce": 9])
    }

    // MARK: - stats / trend

    @Test func statsNilWhenNoExamOfType() {
        #expect(MockExamCalc.stats([summary(examA, .ayt, day: 1, [])], exam: .tyt) == nil)
    }

    @Test func statsForSingleExam() {
        let stats = MockExamCalc.stats([summary(examA, .tyt, day: 1, [score("tyt-turkce", 30, 8)])], exam: .tyt)
        #expect(
            stats
                == MockExamStats(
                    exam: .tyt, count: 1, lastNet: 28, changeFromPrevious: nil, recentAverageNet: 28, bestNet: 28))
    }

    @Test func statsUseRecentLimitAndBestOverall() {
        let list = [
            summary(UUID(), .tyt, day: 4, [score("tyt-turkce", 30, 0)]),
            summary(UUID(), .ayt, day: 3, [score("ayt-matematik", 40, 0)]),
            summary(UUID(), .tyt, day: 2, [score("tyt-turkce", 20, 0)]),
            summary(UUID(), .tyt, day: 1, [score("tyt-turkce", 40, 0)]),
        ]
        let stats = MockExamCalc.stats(list, exam: .tyt, recentLimit: 2)
        #expect(stats?.count == 3)
        #expect(stats?.lastNet == 30)
        #expect(stats?.changeFromPrevious == 10)
        #expect(stats?.recentAverageNet == 25)
        #expect(stats?.bestNet == 40)
        #expect(MockExamCalc.stats(list, exam: .tyt, recentLimit: 0)?.recentAverageNet == 30)
    }

    @Test func trendIsOldestFirstAndFiltered() {
        let list = [
            summary(examC, .tyt, day: 9, [score("tyt-turkce", 30, 0)]),
            summary(examB, .ayt, day: 5, []),
            summary(examA, .tyt, day: 1, [score("tyt-turkce", 20, 4)]),
        ]
        #expect(
            MockExamCalc.trend(list, exam: .tyt) == [
                MockExamTrendPoint(examId: examA, takenAt: day(1), net: 19),
                MockExamTrendPoint(examId: examC, takenAt: day(9), net: 30),
            ])
        #expect(MockExamCalc.trend(list, exam: .ydt).isEmpty)
    }
}
