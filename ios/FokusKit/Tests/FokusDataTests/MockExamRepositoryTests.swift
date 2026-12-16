import FokusDomain
import Foundation
import SwiftData
import Testing

@testable import FokusData

@MainActor
struct MockExamRepositoryTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func make() throws -> (MockExamRepository, ModelContext) {
        let context = ModelContext(try FokusStore.makeInMemoryContainer())
        return (MockExamRepository(context: context), context)
    }

    private func section(_ key: String, _ c: Int, _ w: Int, _ b: Int) -> MockExamForm.SectionInput {
        MockExamForm.SectionInput(testKey: key, correct: c, wrong: w, blank: b)
    }

    private func input(
        exam: ExamType = .tyt, title: String? = "TYT-1", date: Date, sections: [MockExamForm.SectionInput],
        rank: Int? = nil
    ) -> MockExamForm.Input {
        MockExamForm.Input(
            exam: exam, field: .say, title: title, publisherName: "Yayın", date: date, sections: sections,
            nationalRank: rank, provinceRank: nil, note: "not")
    }

    private func allSections(_ context: ModelContext) throws -> [MockExamSection] {
        try context.fetch(FetchDescriptor<MockExamSection>())
    }

    private func data(_ context: ModelContext) throws -> MockExamData {
        MockExamData.build(
            exams: try context.fetch(FetchDescriptor<MockExam>()), sections: try allSections(context))
    }

    @Test func addStoresExamAndSections() throws {
        let (repo, context) = try make()
        let exam = try repo.add(
            input(
                date: t0, sections: [section("tyt-turkce", 30, 8, 2), section("tyt-fen-bilimleri", 10, 4, 6)],
                rank: 1500),
            now: t0, calendar: calendar)
        #expect(exam.exam == .tyt && exam.field == .say)
        #expect(exam.title == "TYT-1" && exam.publisherName == "Yayın" && exam.note == "not")
        #expect(exam.nationalRank == 1500 && exam.provinceRank == nil)
        #expect(exam.takenAt == t0 && exam.createdAt == t0)
        let sections = try allSections(context)
        #expect(sections.count == 2)
        #expect(sections.allSatisfy { $0.examId == exam.id && $0.subjectId == nil && $0.createdAt == t0 })
        let summary = try #require(try data(context).summary(for: exam.id))
        #expect(summary.net == 37)
        #expect(summary.tests.map(\.testKey) == ["tyt-turkce", "tyt-fen-bilimleri"])
    }

    @Test func addOnPastDayUsesLocalNoon() throws {
        let (repo, _) = try make()
        let past = t0.addingTimeInterval(-3 * 86_400)
        let exam = try repo.add(
            input(date: past, sections: [section("tyt-turkce", 1, 0, 39)]), now: t0, calendar: calendar)
        #expect(calendar.component(.hour, from: exam.takenAt) == 12)
        #expect(
            Identifiers.isoDate(exam.takenAt, calendar: calendar) == Identifiers.isoDate(past, calendar: calendar))
    }

    @Test func updateEditsInPlaceInsertsAndRemovesSections() throws {
        let (repo, context) = try make()
        let exam = try repo.add(
            input(date: t0, sections: [section("tyt-turkce", 30, 8, 2), section("tyt-fen-bilimleri", 10, 4, 6)]),
            now: t0, calendar: calendar)
        let turkceId = try #require(try allSections(context).first { $0.testKey == "tyt-turkce" }?.id)
        let t1 = t0.addingTimeInterval(60)

        try repo.update(
            exam,
            with: input(
                title: nil, date: t0,
                sections: [section("tyt-turkce", 32, 4, 4), section("tyt-temel-matematik", 20, 8, 12)]),
            now: t1, calendar: calendar)

        #expect(exam.title == nil && exam.updatedAt == t1 && exam.takenAt == t0)
        let sections = try allSections(context)
        let turkce = try #require(sections.first { $0.id == turkceId })
        #expect(turkce.correct == 32 && turkce.wrong == 4 && turkce.blank == 4 && turkce.updatedAt == t1)
        #expect(sections.first { $0.testKey == "tyt-fen-bilimleri" }?.deletedAt == t1)
        #expect(sections.first { $0.testKey == "tyt-temel-matematik" }?.createdAt == t1)
        let summary = try #require(try data(context).summary(for: exam.id))
        #expect(summary.tests.map(\.testKey) == ["tyt-turkce", "tyt-temel-matematik"])
        #expect(summary.net == 49)
    }

    @Test func updateRemovesSubjectBreakdownAndDuplicateRows() throws {
        let (repo, context) = try make()
        let exam = try repo.add(input(date: t0, sections: [section("tyt-temel-matematik", 20, 4, 16)]), now: t0)
        context.insert(
            MockExamSection(
                examId: exam.id, testKey: "tyt-temel-matematik", subjectId: UUID(), correct: 5, wrong: 0, blank: 5))
        context.insert(MockExamSection(examId: exam.id, testKey: "tyt-temel-matematik", correct: 1, wrong: 0, blank: 39))
        try context.save()
        let t1 = t0.addingTimeInterval(60)

        try repo.update(exam, with: input(date: t0, sections: [section("tyt-temel-matematik", 25, 5, 10)]), now: t1)

        let live = try allSections(context).filter(\.isLive)
        #expect(live.count == 1)
        #expect(live.first?.subjectId == nil && live.first?.correct == 25)
        let net = try data(context).summary(for: exam.id)?.net
        #expect(net == 23.75)
    }

    @Test func deleteTombstonesExamAndSectionsOnly() throws {
        let (repo, context) = try make()
        let keep = try repo.add(input(date: t0, sections: [section("tyt-turkce", 10, 0, 30)]), now: t0)
        let gone = try repo.add(input(date: t0, sections: [section("tyt-turkce", 20, 0, 20)]), now: t0)
        let t1 = t0.addingTimeInterval(60)

        try repo.delete(gone, now: t1)

        #expect(gone.deletedAt == t1)
        let sections = try allSections(context)
        #expect(sections.filter { $0.examId == gone.id }.allSatisfy { $0.deletedAt == t1 })
        #expect(sections.filter { $0.examId == keep.id }.allSatisfy { $0.isLive })
        let built = try data(context)
        #expect(built.summaries.map(\.id) == [keep.id])
        #expect(built.examsById[gone.id] == nil)
    }

    @Test func dataDeduplicatesAndListsExamTypes() throws {
        let (repo, context) = try make()
        let ayt = try repo.add(
            input(exam: .ayt, date: t0, sections: [section("ayt-matematik", 30, 4, 6)]), now: t0,
            calendar: calendar)
        _ = try repo.add(
            input(date: t0.addingTimeInterval(-86_400), sections: [section("tyt-turkce", 30, 0, 10)]), now: t0)
        let copy = MockExam(id: ayt.id, exam: .ayt, field: .say, takenAt: t0)
        context.insert(copy)
        copy.createdAt = t0.addingTimeInterval(10)
        try context.save()

        let built = try data(context)
        #expect(built.summaries.count == 2)
        #expect(built.examTypes == [.tyt, .ayt])
        #expect(built.examsById[ayt.id] === ayt)
        let aytSummary = try #require(built.summary(for: ayt.id))
        #expect(built.previous(of: aytSummary) == nil)
        #expect(!built.isEmpty)
    }
}
