import Foundation
import Testing

@testable import FokusDomain

// Deneme içgörüleri: kayıp dökümü, isabet, eğim, istikrar, test seyirleri ve gözlem kuralları.

private func day(_ day: Int) -> Date { Date(timeIntervalSince1970: TimeInterval(day) * 86_400) }

private func score(_ key: String, _ c: Int, _ w: Int, _ b: Int) -> MockExamTestScore {
    MockExamTestScore(testKey: key, correct: c, wrong: w, blank: b)
}

/// TYT denemesi: Türkçe (40) ve Fen (20) testleri; `day` büyük olan daha yeni.
private func tyt(day d: Int, turkce: (Int, Int), fen: (Int, Int)? = nil) -> MockExamSummary {
    var tests = [score("tyt-turkce", turkce.0, turkce.1, 40 - turkce.0 - turkce.1)]
    if let fen { tests.append(score("tyt-fen-bilimleri", fen.0, fen.1, 20 - fen.0 - fen.1)) }
    return MockExamSummary(id: UUID(), exam: .tyt, field: .say, takenAt: day(d), tests: tests)
}

/// EN YENİ ÜSTTE.
private func newestFirst(_ list: [MockExamSummary]) -> [MockExamSummary] {
    list.sorted { $0.takenAt > $1.takenAt }
}

struct MockExamInsightsTests {
    // MARK: - Temel ölçüler

    @Test(arguments: [(0, 0, nil), (9, 1, 0.9), (0, 4, 0.0), (3, 1, 0.75)] as [(Int, Int, Double?)])
    func accuracy(correct: Int, wrong: Int, expected: Double?) {
        #expect(MockExamInsights.accuracy(correct: correct, wrong: wrong) == expected)
    }

    @Test func netLossAddsUpToQuestionCount() {
        let loss = MockExamInsights.netLoss(score("tyt-turkce", 28, 8, 4))
        #expect(loss.net == 26)
        #expect(loss.lostToWrong == 10)
        #expect(loss.lostToBlank == 4)
        #expect(loss.totalLost == 14)
        #expect(loss.net + loss.totalLost == 40)
    }

    @Test func summaryNetLoss() {
        let loss = MockExamInsights.netLoss(tyt(day: 1, turkce: (30, 4), fen: (10, 2)))
        #expect(loss.testKey == nil)
        #expect(loss.lostToWrong == 7.5)
        #expect(loss.lostToBlank == 14)
        #expect(loss.net + loss.totalLost == 60)
    }

    struct SlopeCase: Sendable, CustomTestStringConvertible {
        var name: String
        var values: [Double]
        var expected: Double?
        var testDescription: String { name }
    }

    static let slopeCases: [SlopeCase] = [
        SlopeCase(name: "boş", values: [], expected: nil),
        SlopeCase(name: "tek nokta", values: [5], expected: nil),
        SlopeCase(name: "iki nokta", values: [10, 12], expected: 2),
        SlopeCase(name: "düz", values: [7, 7, 7, 7], expected: 0),
        SlopeCase(name: "doğrusal artış", values: [50, 52, 54, 56, 58], expected: 2),
        SlopeCase(name: "düşüş", values: [60, 57, 54], expected: -3),
        SlopeCase(name: "gürültülü", values: [10, 14, 12, 16], expected: 1.6),
    ]

    @Test(arguments: slopeCases)
    func slope(_ testCase: SlopeCase) {
        let value = MockExamInsights.slope(testCase.values)
        if let expected = testCase.expected {
            #expect(abs((value ?? .nan) - expected) < 1e-9)
        } else {
            #expect(value == nil)
        }
    }

    @Test func standardDeviation() {
        #expect(MockExamInsights.standardDeviation([5]) == nil)
        #expect(MockExamInsights.standardDeviation([4, 4, 4]) == 0)
        #expect(MockExamInsights.standardDeviation([2, 4, 4, 4, 5, 5, 7, 9]) == 2)
    }

    // MARK: - Test seyirleri

    @Test func testTrendsPerTestInBookletOrder() {
        let list = newestFirst([
            tyt(day: 1, turkce: (20, 0), fen: (10, 4)),
            tyt(day: 2, turkce: (24, 0)),
            tyt(day: 3, turkce: (30, 8), fen: (14, 0)),
        ])
        let trends = MockExamInsights.testTrends(list, exam: .tyt)
        #expect(trends.map(\.testKey) == ["tyt-turkce", "tyt-fen-bilimleri"])
        let turkce = trends[0]
        #expect(turkce.points.map(\.net) == [20, 24, 28])
        #expect(turkce.recentAverageNet == 24)
        #expect(turkce.bestNet == 28)
        #expect(turkce.lastChange == 4)
        #expect(abs(turkce.recentNetRatio - 0.6) < 1e-9)
        let fen = trends[1]
        #expect(fen.points.map(\.net) == [9, 14])
        #expect(fen.lastChange == 5)
    }

    @Test func testTrendsUseWindowAndIgnoreOtherExams() {
        var list = (1...7).map { tyt(day: $0, turkce: ($0 * 4, 0)) }
        list.append(MockExamSummary(id: UUID(), exam: .ayt, field: .say, takenAt: day(9), tests: []))
        let trends = MockExamInsights.testTrends(newestFirst(list), exam: .tyt, window: 3)
        #expect(trends.count == 1)
        #expect(trends[0].points.count == 7)
        #expect(trends[0].recentAverageNet == 24)
        #expect(trends[0].bestNet == 28)
        #expect(MockExamInsights.testTrends(newestFirst(list), exam: .ydt).isEmpty)
    }

    @Test func recentNetsOldestFirstWithinWindow() {
        let list = newestFirst((1...6).map { tyt(day: $0, turkce: ($0, 0)) })
        #expect(MockExamInsights.recentNets(list, exam: .tyt, window: 3) == [4, 5, 6])
    }

    // MARK: - İçgörüler

    @Test func noInsightsWithoutExams() {
        #expect(MockExamInsights.insights([], exam: .tyt).isEmpty)
    }

    @Test func singleBalancedExamHasNoInsights() {
        // Yanlış kaybı 5, boş kaybı 6: hiçbiri belirgin değil; tek test → zayıf test yok.
        #expect(MockExamInsights.insights([tyt(day: 1, turkce: (30, 4))], exam: .tyt).isEmpty)
    }

    @Test func personalBestTrendAndWeakestTest() {
        let list = newestFirst([
            tyt(day: 1, turkce: (20, 4), fen: (6, 4)),
            tyt(day: 2, turkce: (24, 4), fen: (8, 4)),
            tyt(day: 3, turkce: (28, 4), fen: (10, 4)),
        ])
        let insights = MockExamInsights.insights(list, exam: .tyt)
        #expect(insights.count == 3)
        #expect(insights[0] == .personalBest(exam: .tyt, net: 36))
        #expect(insights[1] == .trend(exam: .tyt, perExam: 6, examCount: 3))
        guard case .weakestTest(let key, let ratio) = insights[2] else {
            Issue.record("weakestTest beklenirdi")
            return
        }
        #expect(key == "tyt-fen-bilimleri")
        #expect(abs(ratio - 0.35) < 1e-9)
    }

    @Test func flatTrendIsNotReported() {
        let list = newestFirst([
            tyt(day: 1, turkce: (30, 4)), tyt(day: 2, turkce: (30, 4)), tyt(day: 3, turkce: (30, 5)),
        ])
        #expect(!MockExamInsights.insights(list, exam: .tyt).contains { if case .trend = $0 { true } else { false } })
    }

    @Test func tieForBestIsNotARecord() {
        let list = newestFirst([tyt(day: 1, turkce: (30, 4)), tyt(day: 2, turkce: (30, 4))])
        #expect(
            !MockExamInsights.insights(list, exam: .tyt).contains {
                if case .personalBest = $0 { true } else { false }
            })
    }

    @Test func attemptMoreWhenAccurateWithManyBlanks() {
        // 20 D, 2 Y, 18 B: isabet %90, boş payı %45, boş kaybı 18 ≥ 1,5 × 2,5.
        let insights = MockExamInsights.insights([tyt(day: 1, turkce: (20, 2))], exam: .tyt)
        #expect(insights == [.attemptMore(blank: 18, accuracy: 20.0 / 22.0)])
    }

    @Test func manyBlanksButLowAccuracyDoesNotSayAttemptMore() {
        // 10 D, 6 Y, 24 B: isabet %62,5 < %75.
        let insights = MockExamInsights.insights([tyt(day: 1, turkce: (10, 6))], exam: .tyt)
        #expect(insights.isEmpty)
    }

    @Test func wrongsCostMost() {
        // 26 D, 12 Y, 2 B: yanlış kaybı 15, boş kaybı 2.
        let insights = MockExamInsights.insights([tyt(day: 1, turkce: (26, 12))], exam: .tyt)
        #expect(insights == [.wrongsCostMost(lostToWrong: 15, lostToBlank: 2)])
    }

    @Test func insightsAreCappedAtMax() {
        let list = newestFirst([
            tyt(day: 1, turkce: (10, 20), fen: (2, 10)),
            tyt(day: 2, turkce: (14, 20), fen: (3, 10)),
            tyt(day: 3, turkce: (20, 18), fen: (4, 10)),
        ])
        #expect(MockExamInsights.insights(list, exam: .tyt).count == MockExamInsights.maxInsights)
    }

    // MARK: - Metin

    @Test func messages() {
        #expect(
            MockExamInsights.message(.personalBest(exam: .tyt, net: 78.25))
                == "Rekor: Bu TYT denemesi şimdiye kadarki en iyi netin (78,25).")
        #expect(
            MockExamInsights.message(.trend(exam: .ayt, perExam: 1.4, examCount: 5))
                == "Son 5 AYT denemesinde netin deneme başına ortalama 1,40 artıyor.")
        #expect(
            MockExamInsights.message(.trend(exam: .tyt, perExam: -2, examCount: 3))
                == "Son 3 TYT denemesinde netin deneme başına ortalama 2,00 düşüyor.")
        #expect(MockExamInsights.message(.weakestTest(testKey: "tyt-fen-bilimleri", netRatio: 0.35)).contains("Fen"))
        #expect(MockExamInsights.message(.attemptMore(blank: 18, accuracy: 0.9)).contains("18 soru boş"))
        #expect(
            MockExamInsights.message(.wrongsCostMost(lostToWrong: 15, lostToBlank: 2))
                .hasPrefix("Son denemede yanlışlar 15,00 net, boşlar 2,00 net"))
    }
}
