import Foundation

/// ÖSYM cevap kâğıdındaki bir TEST (ör. Temel Matematik Testi). Web `curriculum/structure.ts` `ExamTest`.
///
/// Katalog dersleri öğrencinin takip ettiği birimlerdir; bazıları ÖSYM'de tek bir testin parçasıdır
/// (Temel Matematik Testi = `tyt-matematik` + `tyt-geometri`). Dikkat: test anahtarı `ayt-matematik`
/// ile ders `catalogKey`'i `ayt-matematik` aynı yazılır ama farklı şeylerdir (test = matematik + geometri);
/// deneme kayıtlarında ikisi ayrı alanlarda tutulur (`testKey` ve `subjectId`).
public struct ExamTest: Sendable, Hashable, Identifiable {
    /// Kalıcı anahtar (`MockExamSection.testKey`); asla değiştirilmez.
    public let key: String
    /// ÖSYM'deki resmî test adı.
    public let name: String
    /// Dar alanlar (tablo, form satırı) için kısa ad.
    public let shortName: String
    public let exam: ExamType
    /// Resmî soru sayısı.
    public let questionCount: Int
    /// Bu teste ait katalog ders anahtarları (kitapçık sırasıyla).
    public let subjectKeys: [String]

    public var id: String { key }
}

/// YKS test yapısı (2026-YKS Kılavuzu, Tablo 1A ve 1B). Web `YKS_TESTS` ile birebir aynı anahtarlar
/// ve soru sayıları; yeni sınav yılında kılavuz değişirse yalnızca soru sayıları güncellenir.
public enum ExamTestCatalog {
    public static let all: [ExamTest] = [
        ExamTest(
            key: "tyt-turkce", name: "Türkçe Testi", shortName: "Türkçe", exam: .tyt, questionCount: 40,
            subjectKeys: ["tyt-turkce"]),
        ExamTest(
            key: "tyt-sosyal-bilimler", name: "Sosyal Bilimler Testi", shortName: "Sosyal", exam: .tyt,
            questionCount: 20, subjectKeys: ["tyt-tarih", "tyt-cografya", "tyt-felsefe", "tyt-din"]),
        ExamTest(
            key: "tyt-temel-matematik", name: "Temel Matematik Testi", shortName: "Matematik", exam: .tyt,
            questionCount: 40, subjectKeys: ["tyt-matematik", "tyt-geometri"]),
        ExamTest(
            key: "tyt-fen-bilimleri", name: "Fen Bilimleri Testi", shortName: "Fen", exam: .tyt,
            questionCount: 20, subjectKeys: ["tyt-fizik", "tyt-kimya", "tyt-biyoloji"]),
        ExamTest(
            key: "ayt-tde-sosyal-1", name: "Türk Dili ve Edebiyatı-Sosyal Bilimler-1 Testi",
            shortName: "Edebiyat-Sosyal 1", exam: .ayt, questionCount: 40,
            subjectKeys: ["ayt-edebiyat", "ayt-tarih-1", "ayt-cografya-1"]),
        ExamTest(
            key: "ayt-sosyal-2", name: "Sosyal Bilimler-2 Testi", shortName: "Sosyal 2", exam: .ayt,
            questionCount: 40, subjectKeys: ["ayt-tarih-2", "ayt-cografya-2", "ayt-felsefe-grubu", "ayt-din"]),
        ExamTest(
            key: "ayt-matematik", name: "Matematik Testi", shortName: "Matematik", exam: .ayt, questionCount: 40,
            subjectKeys: ["ayt-matematik", "ayt-geometri"]),
        ExamTest(
            key: "ayt-fen-bilimleri", name: "Fen Bilimleri Testi", shortName: "Fen", exam: .ayt,
            questionCount: 40, subjectKeys: ["ayt-fizik", "ayt-kimya", "ayt-biyoloji"]),
        ExamTest(
            key: "ydt-yabanci-dil", name: "Yabancı Dil Testi", shortName: "Yabancı Dil", exam: .ydt,
            questionCount: 80, subjectKeys: ["ydt-yabanci-dil"]),
    ]

    /// Oturum başına toplam soru sayısı (Kılavuz Tablo 1B).
    public static let questionTotals: [ExamType: Int] = [.tyt: 120, .ayt: 160, .ydt: 80]

    private static let byKey: [String: ExamTest] = Dictionary(
        uniqueKeysWithValues: all.map { ($0.key, $0) })

    /// AYT'de alana göre çözülen testler (puan türünü oluşturan testler).
    private static let aytTestKeys: [YksField: [String]] = [
        .say: ["ayt-matematik", "ayt-fen-bilimleri"],
        .ea: ["ayt-tde-sosyal-1", "ayt-matematik"],
        .soz: ["ayt-tde-sosyal-1", "ayt-sosyal-2"],
    ]

    /// Anahtardan test; bilinmiyorsa `nil`.
    public static func test(forKey key: String) -> ExamTest? { byKey[key] }

    /// Bir oturumun TÜM testleri, kitapçık sırasıyla.
    public static func tests(for exam: ExamType) -> [ExamTest] {
        all.filter { $0.exam == exam }
    }

    /// Alandaki öğrencinin o oturumda çözdüğü testler. TYT ve YDT alandan bağımsızdır; AYT'de alanın
    /// iki testi döner. Alan AYT'ye girmiyorsa (DİL) ya da alan yoksa AYT'nin tüm testleri döner.
    public static func tests(for exam: ExamType, field: YksField?) -> [ExamTest] {
        guard exam == .ayt, let field, let keys = aytTestKeys[field] else { return tests(for: exam) }
        return tests(for: exam).filter { keys.contains($0.key) }
    }

    /// Alanın girdiği oturumlar: herkes TYT; SAY/EA/SÖZ AYT, DİL YDT.
    public static func exams(for field: YksField) -> [ExamType] {
        field == .dil ? [.tyt, .ydt] : [.tyt, .ayt]
    }

    /// Kitapçık sırası (bilinmeyen anahtarlar sona); tablo sıralaması için.
    public static func order(ofKey key: String) -> Int {
        all.firstIndex { $0.key == key } ?? all.count
    }
}
