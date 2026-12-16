import FokusDomain
import Foundation
import SwiftData

/// Tam deneme oturumu (TYT, AYT ya da YDT). Testlerin D/Y/B'si `MockExamSection` satırlarındadır;
/// net ve toplamlar saklanmaz (`MockExamCalc`). CloudKit kayıt tipi `CD_MockExam`.
///
/// Sıralamalar yalnızca kullanıcı girerse vardır ve yayının kendi sıralamasıdır ("yayın içi"); uygulama
/// sıralama ya da puan tahmin etmez.
@Model
public final class MockExam: SyncedEntity {
    public var id: UUID = UUID()
    public var createdAt: Date = Date.now
    public var updatedAt: Date = Date.now
    public var deletedAt: Date?

    public var examRaw: String = "TYT"
    /// Denemeye girerken öğrencinin alanı (AYT'de hangi testlerin çözüldüğünü belirler).
    public var fieldRaw: String?
    /// Kullanıcının verdiği ad (ör. "TYT-5").
    public var title: String?
    public var publisherName: String?
    public var takenAt: Date = Date.now
    public var nationalRank: Int?
    public var provinceRank: Int?
    public var note: String?

    public init(
        id: UUID = UUID(), exam: ExamType, field: YksField?, title: String? = nil, publisherName: String? = nil,
        takenAt: Date = .now, nationalRank: Int? = nil, provinceRank: Int? = nil, note: String? = nil
    ) {
        self.id = id
        self.examRaw = exam.rawValue
        self.fieldRaw = field?.rawValue
        self.title = title
        self.publisherName = publisherName
        self.takenAt = takenAt
        self.nationalRank = nationalRank
        self.provinceRank = provinceRank
        self.note = note
    }

    public var exam: ExamType {
        get { ExamType(rawValue: examRaw) ?? .tyt }
        set { examRaw = newValue.rawValue }
    }

    /// Bilinmeyen raw value → `nil`.
    public var field: YksField? {
        get { fieldRaw.flatMap(YksField.init(rawValue:)) }
        set { fieldRaw = newValue?.rawValue }
    }

    /// Saf hesaplar (`MockExamCalc`) için değer tipi.
    public var snapshot: MockExamSnapshot {
        MockExamSnapshot(id: id, exam: exam, field: field, takenAt: takenAt, deletedAt: deletedAt)
    }
}

/// Bir denemenin bir testindeki D/Y/B. `subjectId == nil` → testin toplam satırı; dolu → testin bir
/// dersinin kırılımı (ör. Temel Matematik → Geometri). Kırılım satırları varsa test sonucu onların
/// toplamıdır (`MockExamCalc.testScores`). CloudKit kayıt tipi `CD_MockExamSection`.
@Model
public final class MockExamSection: SyncedEntity {
    public var id: UUID = UUID()
    public var createdAt: Date = Date.now
    public var updatedAt: Date = Date.now
    public var deletedAt: Date?

    public var examId: UUID?
    /// `ExamTestCatalog` anahtarı (ör. `tyt-temel-matematik`).
    public var testKey: String = ""
    public var subjectId: UUID?
    public var correct: Int = 0
    public var wrong: Int = 0
    /// Saklanır: branş denemelerinde soru sayısı resmî sayıdan farklı olabilir.
    public var blank: Int = 0

    public init(
        id: UUID = UUID(), examId: UUID?, testKey: String, subjectId: UUID? = nil, correct: Int, wrong: Int,
        blank: Int
    ) {
        self.id = id
        self.examId = examId
        self.testKey = testKey
        self.subjectId = subjectId
        self.correct = correct
        self.wrong = wrong
        self.blank = blank
    }

    /// Saf hesaplar (`MockExamCalc`) için değer tipi.
    public var snapshot: MockExamSectionSnapshot {
        MockExamSectionSnapshot(
            id: id, examId: examId, testKey: testKey, subjectId: subjectId, correct: correct, wrong: wrong,
            blank: blank, updatedAt: updatedAt, deletedAt: deletedAt)
    }
}
