import FokusDomain
import Foundation
import SwiftData

/// Denemelerin yazma işlemleri. Sahibi: analysis modülü. Okuma için ekranlar `@Query` + `MockExamData`.
///
/// Form testlerin TOPLAM satırlarını (`subjectId == nil`) yazar. Düzenlemede formda olmayan testlerin
/// satırları ve tüm ders kırılımı satırları silinir (form yalnızca toplamları bilir); mevcut satırlar
/// yerinde güncellenir ki senkronda gereksiz kayıt oluşmasın.
@MainActor
public struct MockExamRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    private var exams: EntityStore<MockExam> { EntityStore(context: context) }
    private var sections: EntityStore<MockExamSection> { EntityStore(context: context) }

    /// Yeni deneme ve test satırlarını ekler. `takenAt`: bugünse şu an, değilse seçilen günün yerel öğlesi.
    @discardableResult
    public func add(
        _ input: MockExamForm.Input, now: Date = .now, calendar: Calendar = .current
    ) throws -> MockExam {
        let exam = MockExam(
            exam: input.exam, field: input.field, title: input.title, publisherName: input.publisherName,
            takenAt: TestResultForm.takenAt(for: input.date, now: now, calendar: calendar),
            nationalRank: input.nationalRank, provinceRank: input.provinceRank, note: input.note)
        exams.insert(exam, now: now)
        for section in input.sections {
            sections.insert(
                MockExamSection(
                    examId: exam.id, testKey: section.testKey, correct: section.correct, wrong: section.wrong,
                    blank: section.blank),
                now: now)
        }
        try commit()
        return exam
    }

    /// Denemeyi ve test satırlarını günceller; gün değişmediyse `takenAt` korunur.
    public func update(
        _ exam: MockExam, with input: MockExamForm.Input, now: Date = .now, calendar: Calendar = .current
    ) throws {
        exam.exam = input.exam
        exam.field = input.field
        exam.title = input.title
        exam.publisherName = input.publisherName
        exam.nationalRank = input.nationalRank
        exam.provinceRank = input.provinceRank
        exam.note = input.note
        exam.takenAt = TestResultForm.takenAt(
            for: input.date, existing: exam.takenAt, now: now, calendar: calendar)
        exams.touch(exam, now: now)

        var existing: [String: MockExamSection] = [:]
        for row in try sections(of: exam.id) {
            if row.subjectId != nil || existing[row.testKey] != nil {
                sections.softDelete(row, now: now)
            } else {
                existing[row.testKey] = row
            }
        }
        for section in input.sections {
            if let row = existing.removeValue(forKey: section.testKey) {
                row.correct = section.correct
                row.wrong = section.wrong
                row.blank = section.blank
                sections.touch(row, now: now)
            } else {
                sections.insert(
                    MockExamSection(
                        examId: exam.id, testKey: section.testKey, correct: section.correct,
                        wrong: section.wrong, blank: section.blank),
                    now: now)
            }
        }
        for row in existing.values { sections.softDelete(row, now: now) }
        try commit()
    }

    /// Denemeyi ve satırlarını siler (tombstone).
    public func delete(_ exam: MockExam, now: Date = .now) throws {
        for row in try sections(of: exam.id) { sections.softDelete(row, now: now) }
        exams.softDelete(exam, now: now)
        try commit()
    }

    /// Kaydeder; başarısızsa bekleyen değişiklikler geri alınır ki tekrar denemede kopya deneme oluşmasın.
    private func commit() throws {
        do {
            try exams.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Denemenin canlı satırları (tekilleştirilmiş).
    private func sections(of examId: UUID) throws -> [MockExamSection] {
        try sections.all().filter { $0.examId == examId }
    }
}
