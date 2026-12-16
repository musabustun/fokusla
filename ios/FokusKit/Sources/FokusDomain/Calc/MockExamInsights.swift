import Foundation

/// Bir testte (ya da denemenin tamamında) kaybedilen net: soru sayısı = net + yanlış kaybı + boş kaybı.
/// Her yanlış 1,25 net kaybettirir (doğru olsaydı +1, yanlış olduğu için −0,25); her boş 1 net.
public struct MockExamNetLoss: Sendable, Equatable {
    /// `nil` → denemenin tamamı.
    public var testKey: String?
    public var net: Double
    public var lostToWrong: Double
    public var lostToBlank: Double

    public init(testKey: String?, net: Double, lostToWrong: Double, lostToBlank: Double) {
        self.testKey = testKey
        self.net = net
        self.lostToWrong = lostToWrong
        self.lostToBlank = lostToBlank
    }

    /// Kaybedilen toplam net (= soru − net).
    public var totalLost: Double { lostToWrong + lostToBlank }
}

/// Bir testin denemeler boyunca seyri (aynı oturum türü).
public struct MockExamTestTrend: Sendable, Equatable {
    public struct Point: Sendable, Equatable {
        public var examId: UUID
        public var takenAt: Date
        public var net: Double

        public init(examId: UUID, takenAt: Date, net: Double) {
            self.examId = examId
            self.takenAt = takenAt
            self.net = net
        }
    }

    public var testKey: String
    /// ESKİDEN YENİYE.
    public var points: [Point]
    /// Son `MockExamInsights.recentWindow` denemenin ortalama neti.
    public var recentAverageNet: Double
    public var bestNet: Double
    /// Son iki denemenin farkı; tek nokta varsa `nil`.
    public var lastChange: Double?
    /// Son denemelerdeki ortalama net / soru sayısı (−0,25…1).
    public var recentNetRatio: Double

    public init(
        testKey: String, points: [Point], recentAverageNet: Double, bestNet: Double, lastChange: Double?,
        recentNetRatio: Double
    ) {
        self.testKey = testKey
        self.points = points
        self.recentAverageNet = recentAverageNet
        self.bestNet = bestNet
        self.lastChange = lastChange
        self.recentNetRatio = recentNetRatio
    }
}

/// Deneme verisinden çıkarılan, açıklaması olan gözlemler. Her biri yalnızca hesaplanmış sayılara dayanır.
public enum MockExamInsight: Sendable, Equatable {
    /// En yeni deneme, o türdeki en iyi toplam net (en az 2 deneme varken).
    case personalBest(exam: ExamType, net: Double)
    /// Son denemelerde deneme başına ortalama net değişimi (eğim) belirgin biçimde artıda / eksideyse.
    case trend(exam: ExamType, perExam: Double, examCount: Int)
    /// Son denemelerde soru başına en düşük net oranı olan test.
    case weakestTest(testKey: String, netRatio: Double)
    /// Son denemede boşlar yanlışlardan belirgin biçimde çok net kaybettirdi ve isabet yüksek.
    case attemptMore(blank: Int, accuracy: Double)
    /// Son denemede yanlışlar boşlardan belirgin biçimde çok net kaybettirdi.
    case wrongsCostMost(lostToWrong: Double, lostToBlank: Double)
}

/// Deneme içgörüleri — SAF hesaplar. Girdi `MockExamCalc.summaries` çıktısıdır (EN YENİ ÜSTTE).
///
/// Neden "isabetin düşük, boş bırak" denmez: YKS'de 5 şık ve 4 yanlış 1 doğruyu götürür; rastgele
/// işaretlemenin beklenen neti 0'dır (0,2 − 0,8 × 0,25), tek şık elemek bile beklenen neti artıya çevirir.
/// Bu yüzden isabet düşük diye boş bırakmayı önermek yanıltıcı olur.
public enum MockExamInsights {
    /// İstatistik penceresi: ortalama, eğim ve zayıf test için son kaç deneme.
    public static let recentWindow = MockExamCalc.recentLimit
    /// Eğim için en az deneme sayısı.
    public static let minExamsForTrend = 3
    /// "Belirgin" eğim eşiği (deneme başına net).
    public static let trendThreshold = 0.5
    /// "Daha çok soruya gir" için en az isabet (D / (D + Y)).
    public static let attemptMoreMinAccuracy = 0.75
    /// "Daha çok soruya gir" için boşların soru sayısına en az oranı.
    public static let attemptMoreMinBlankShare = 0.15
    /// Kayıplardan biri diğerinin en az bu katıysa "belirgin".
    public static let dominantLossFactor = 1.5
    /// Gösterilen en fazla içgörü.
    public static let maxInsights = 3

    // MARK: - Temel ölçüler

    /// İsabet = D / (D + Y): işaretlenen soruların doğru oranı. Hiç işaretleme yoksa `nil`.
    public static func accuracy(correct: Int, wrong: Int) -> Double? {
        correct + wrong == 0 ? nil : Double(correct) / Double(correct + wrong)
    }

    /// Testin kayıp dökümü.
    public static func netLoss(_ score: MockExamTestScore) -> MockExamNetLoss {
        MockExamNetLoss(
            testKey: score.testKey, net: score.net,
            lostToWrong: Double(score.wrong) * (1 + TestsCalc.wrongAnswerPenalty), lostToBlank: Double(score.blank))
    }

    /// Denemenin tamamının kayıp dökümü.
    public static func netLoss(_ summary: MockExamSummary) -> MockExamNetLoss {
        MockExamNetLoss(
            testKey: nil, net: summary.net,
            lostToWrong: Double(summary.wrong) * (1 + TestsCalc.wrongAnswerPenalty),
            lostToBlank: Double(summary.blank))
    }

    /// Testin soru sayısı: resmî sayı; bilinmiyorsa D + Y + B.
    static func questionCount(_ score: MockExamTestScore) -> Int {
        ExamTestCatalog.test(forKey: score.testKey)?.questionCount ?? (score.correct + score.wrong + score.blank)
    }

    /// En küçük kareler eğimi (ardışık noktalar arası x = 1); 2'den az nokta → `nil`.
    public static func slope(_ values: [Double]) -> Double? {
        guard values.count >= 2 else { return nil }
        let n = Double(values.count)
        let meanX = (n - 1) / 2
        let meanY = values.reduce(0, +) / n
        var numerator = 0.0
        var denominator = 0.0
        for (index, value) in values.enumerated() {
            let dx = Double(index) - meanX
            numerator += dx * (value - meanY)
            denominator += dx * dx
        }
        return numerator / denominator
    }

    /// Standart sapma (popülasyon); 2'den az değer → `nil`. İstikrar göstergesi: küçük = istikrarlı.
    public static func standardDeviation(_ values: [Double]) -> Double? {
        guard values.count >= 2 else { return nil }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return variance.squareRoot()
    }

    // MARK: - Test seyirleri

    /// Oturum türündeki her testin seyri, kitapçık sırasıyla. `summaries` EN YENİ ÜSTTE.
    public static func testTrends(
        _ summaries: [MockExamSummary], exam: ExamType, window: Int = recentWindow
    ) -> [MockExamTestTrend] {
        let oldestFirst = Array(summaries.filter { $0.exam == exam }.reversed())
        var pointsByKey: [String: [MockExamTestTrend.Point]] = [:]
        var ratiosByKey: [String: [Double]] = [:]
        for summary in oldestFirst {
            for score in summary.tests {
                pointsByKey[score.testKey, default: []].append(
                    .init(examId: summary.id, takenAt: summary.takenAt, net: score.net))
                let questions = questionCount(score)
                ratiosByKey[score.testKey, default: []].append(questions == 0 ? 0 : score.net / Double(questions))
            }
        }
        let size = Swift.max(1, window)
        return pointsByKey.keys.sorted(by: isBookletOrdered).compactMap { key in
            guard let points = pointsByKey[key], let last = points.last else { return nil }
            let recent = points.suffix(size).map(\.net)
            let ratios = (ratiosByKey[key] ?? []).suffix(size)
            return MockExamTestTrend(
                testKey: key, points: points,
                recentAverageNet: recent.reduce(0, +) / Double(recent.count),
                bestNet: points.map(\.net).max() ?? last.net,
                lastChange: points.count >= 2 ? last.net - points[points.count - 2].net : nil,
                recentNetRatio: ratios.reduce(0, +) / Double(ratios.count))
        }
    }

    private static func isBookletOrdered(_ a: String, _ b: String) -> Bool {
        let (oa, ob) = (ExamTestCatalog.order(ofKey: a), ExamTestCatalog.order(ofKey: b))
        return oa != ob ? oa < ob : a < b
    }

    /// Son denemelerin toplam netleri, ESKİDEN YENİYE (en fazla `window`).
    public static func recentNets(
        _ summaries: [MockExamSummary], exam: ExamType, window: Int = recentWindow
    ) -> [Double] {
        Array(summaries.filter { $0.exam == exam }.prefix(Swift.max(1, window)).reversed().map(\.net))
    }

    // MARK: - İçgörüler

    /// Oturum türü için en fazla `maxInsights` gözlem, önem sırasıyla:
    /// kişisel rekor → eğim → zayıf test → boş/yanlış kaybı. O türde deneme yoksa boş.
    public static func insights(_ summaries: [MockExamSummary], exam: ExamType) -> [MockExamInsight] {
        let ofExam = summaries.filter { $0.exam == exam }
        guard let latest = ofExam.first else { return [] }
        var found: [MockExamInsight] = []

        if ofExam.count >= 2, latest.net > (ofExam.dropFirst().map(\.net).max() ?? .infinity) {
            found.append(.personalBest(exam: exam, net: latest.net))
        }
        let nets = recentNets(summaries, exam: exam)
        if nets.count >= minExamsForTrend, let perExam = slope(nets), abs(perExam) >= trendThreshold {
            found.append(.trend(exam: exam, perExam: perExam, examCount: nets.count))
        }
        let trends = testTrends(summaries, exam: exam)
        if trends.count >= 2, let weakest = trends.min(by: isWeaker) {
            found.append(.weakestTest(testKey: weakest.testKey, netRatio: weakest.recentNetRatio))
        }
        if let lossInsight = lossInsight(latest) { found.append(lossInsight) }
        return Array(found.prefix(maxInsights))
    }

    // MARK: - Metin

    /// İçgörünün kullanıcıya gösterilen Türkçe cümlesi.
    public static func message(_ insight: MockExamInsight) -> String {
        switch insight {
        case .personalBest(let exam, let net):
            return "Rekor: Bu \(exam.rawValue) denemesi şimdiye kadarki en iyi netin (\(AnalysisFormat.formatNet(net)))."
        case .trend(let exam, let perExam, let count):
            let amount = AnalysisFormat.formatNet(abs(perExam))
            return perExam > 0
                ? "Son \(count) \(exam.rawValue) denemesinde netin deneme başına ortalama \(amount) artıyor."
                : "Son \(count) \(exam.rawValue) denemesinde netin deneme başına ortalama \(amount) düşüyor."
        case .weakestTest(let key, let ratio):
            let name = ExamTestCatalog.test(forKey: key)?.shortName ?? key
            return "Son denemelerde en çok zorlandığın test: \(name). Soru başına net oranı \(AnalysisFormat.formatPercent(ratio))."
        case .attemptMore(let blank, let accuracy):
            return
                "Son denemede isabetin \(AnalysisFormat.formatPercent(accuracy)), ama \(blank) soru boş kaldı. En az bir şıkkı eleyebildiğin her soruya girmek ortalamada net kazandırır."
        case .wrongsCostMost(let wrong, let blank):
            return
                "Son denemede yanlışlar \(AnalysisFormat.formatNet(wrong)) net, boşlar \(AnalysisFormat.formatNet(blank)) net kaybettirdi. Yanlışlarının nedenine bak: bilgi eksiği mi, dikkat mi?"
        }
    }

    private static func isWeaker(_ a: MockExamTestTrend, _ b: MockExamTestTrend) -> Bool {
        if a.recentNetRatio != b.recentNetRatio { return a.recentNetRatio < b.recentNetRatio }
        return isBookletOrdered(a.testKey, b.testKey)
    }

    private static func lossInsight(_ latest: MockExamSummary) -> MockExamInsight? {
        let loss = netLoss(latest)
        let questions = latest.tests.reduce(0) { $0 + questionCount($1) }
        if let accuracy = accuracy(correct: latest.correct, wrong: latest.wrong),
            accuracy >= attemptMoreMinAccuracy, questions > 0,
            Double(latest.blank) / Double(questions) >= attemptMoreMinBlankShare,
            loss.lostToBlank >= loss.lostToWrong * dominantLossFactor
        {
            return .attemptMore(blank: latest.blank, accuracy: accuracy)
        }
        if loss.lostToWrong > 0, loss.lostToWrong >= loss.lostToBlank * dominantLossFactor {
            return .wrongsCostMost(lostToWrong: loss.lostToWrong, lostToBlank: loss.lostToBlank)
        }
        return nil
    }
}
