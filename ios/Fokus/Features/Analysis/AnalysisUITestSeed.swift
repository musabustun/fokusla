import FokusData
import FokusDomain
import Foundation
import SwiftData

/// UI testleri/ekran görüntüleri için örnek test sonuçları (yalnızca DEBUG + `-FokusUITestMode`).
/// `-FokusUITestAnalysisSeed 1` → TYT Matematik/Türkçe'ye son günlere yayılmış sonuçlar.
enum AnalysisUITestSeed {
    static let argumentKey = "FokusUITestAnalysisSeed"

    @MainActor
    static func applyIfRequested(context: ModelContext, now: Date = .now) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-FokusUITestMode"),
            UserDefaults.standard.string(forKey: argumentKey) != nil
        else { return }
        seedMockExams(context: context, now: now)
        let store = EntityStore<TestResult>(context: context)
        guard (try? store.all().isEmpty) == true else { return }
        let subjects = (try? EntityStore<Subject>(context: context).all()) ?? []
        let topics = (try? EntityStore<Topic>(context: context).all()) ?? []
        guard let math = subjects.first(where: { $0.catalogKey == "tyt-matematik" }),
            let turkish = subjects.first(where: { $0.catalogKey == "tyt-turkce" })
        else { return }
        let mathTopics = topics.filter { $0.subjectId == math.id }.sorted { $0.order < $1.order }
        let turkishTopics = topics.filter { $0.subjectId == turkish.id }.sorted { $0.order < $1.order }
        let calendar = Calendar.current

        func add(
            _ subject: Subject, _ topic: Topic?, daysAgo: Int, _ correct: Int, _ wrong: Int, _ blank: Int,
            label: String
        ) {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: now),
                let takenAt = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day)
            else { return }
            store.insert(
                TestResult(
                    subjectId: subject.id, topicId: topic?.id, label: label, sourceName: "Okul fasikülü",
                    takenAt: takenAt, correct: correct, wrong: wrong, blank: blank),
                now: takenAt)
        }
        if mathTopics.count >= 3 {
            add(math, mathTopics[0], daysAgo: 6, 8, 5, 2, label: "Test 1")
            add(math, mathTopics[0], daysAgo: 4, 10, 4, 1, label: "Test 2")
            add(math, mathTopics[0], daysAgo: 1, 12, 3, 0, label: "Test 3")
            add(math, mathTopics[1], daysAgo: 3, 14, 2, 4, label: "Test 7")
            add(math, mathTopics[2], daysAgo: 2, 6, 8, 6, label: "Test 5")
            add(math, nil, daysAgo: 5, 20, 10, 10, label: "Deneme 1")
        }
        if turkishTopics.count >= 2 {
            add(turkish, turkishTopics[0], daysAgo: 2, 17, 2, 1, label: "Test 4")
            add(turkish, turkishTopics[1], daysAgo: 1, 15, 3, 2, label: "Test 6")
        }
        try? store.save()
        #endif
    }

    /// Örnek denemeler: TYT'de üç, AYT'de iki deneme (net trendi ve önceki denemeye göre fark için).
    @MainActor
    private static func seedMockExams(context: ModelContext, now: Date) {
        #if DEBUG
        guard (try? EntityStore<MockExam>(context: context).all().isEmpty) == true else { return }
        let repository = MockExamRepository(context: context)
        let calendar = Calendar.current

        func add(
            _ exam: ExamType, daysAgo: Int, title: String, publisher: String?, _ scores: [(String, Int, Int)],
            nationalRank: Int? = nil
        ) {
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: now) else { return }
            let sections = scores.compactMap { key, correct, wrong -> MockExamForm.SectionInput? in
                guard let test = ExamTestCatalog.test(forKey: key) else { return nil }
                return MockExamForm.SectionInput(
                    testKey: key, correct: correct, wrong: wrong, blank: test.questionCount - correct - wrong)
            }
            let input = MockExamForm.Input(
                exam: exam, field: .say, title: title, publisherName: publisher, date: date, sections: sections,
                nationalRank: nationalRank)
            _ = try? repository.add(input, now: date, calendar: calendar)
        }
        add(
            .tyt, daysAgo: 21, title: "TYT-3", publisher: "Çap Yayınları",
            [("tyt-turkce", 24, 10), ("tyt-sosyal-bilimler", 12, 4), ("tyt-temel-matematik", 18, 12), ("tyt-fen-bilimleri", 9, 6)])
        add(
            .tyt, daysAgo: 14, title: "TYT-4", publisher: "Çap Yayınları",
            [("tyt-turkce", 26, 9), ("tyt-sosyal-bilimler", 13, 5), ("tyt-temel-matematik", 21, 12), ("tyt-fen-bilimleri", 9, 7)])
        add(
            .tyt, daysAgo: 7, title: "TYT-5", publisher: "Çap Yayınları",
            [("tyt-turkce", 30, 6), ("tyt-sosyal-bilimler", 13, 5), ("tyt-temel-matematik", 20, 14), ("tyt-fen-bilimleri", 11, 5)],
            nationalRank: 1240)
        add(
            .ayt, daysAgo: 10, title: "AYT-1", publisher: "Bilgi Sarmal",
            [("ayt-matematik", 20, 12), ("ayt-fen-bilimleri", 16, 8)])
        add(
            .ayt, daysAgo: 3, title: "AYT-2", publisher: "Bilgi Sarmal",
            [("ayt-matematik", 24, 4), ("ayt-fen-bilimleri", 18, 2)])
        #endif
    }
}
