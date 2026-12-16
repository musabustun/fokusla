import FokusData
import FokusDesign
import FokusDomain
import SwiftUI

/// Deneme ayrıntısı: toplam net, önceki denemeye göre fark, test tablosu, sıralamalar ve not.
struct MockExamDetailView: View {
    let exam: MockExam
    let summary: MockExamSummary
    let mockData: MockExamData

    @Environment(\.analysisActions) private var actions

    var body: some View {
        let previous = mockData.previous(of: summary)
        let changes = previous.map { MockExamCalc.netChanges(from: $0, to: summary) } ?? [:]
        ScrollView {
            VStack(alignment: .leading, spacing: FokusSpacing.xl) {
                ScreenHeader(
                    MockExamText.title(exam, exam: summary.exam), eyebrow: summary.exam.rawValue,
                    subtitle: MockExamText.subtitle(exam, takenAt: summary.takenAt)
                ) {
                    Button("Düzenle") { actions.editMockExam(exam) }
                        .buttonStyle(.fokusSecondary)
                        .fixedSize()
                        .accessibilityIdentifier("mockExam.edit")
                }
                totalSection(previous: previous)
                testsSection(changes: changes, hasPrevious: previous != nil)
                MockExamNetLossSection(summary: summary)
                MockExamInsightRows(
                    title: "Bu denemeden çıkanlar", insights: examInsights,
                    identifier: "analysis.mockExam.insights")
                if exam.nationalRank != nil || exam.provinceRank != nil {
                    rankSection
                }
                if let note = exam.note, !note.isEmpty {
                    VStack(alignment: .leading, spacing: FokusSpacing.sm) {
                        Text("NOT").fokusTextStyle(.eyebrow).foregroundStyle(.fkSecondaryLabel)
                        Text(note).fokusTextStyle(.body).foregroundStyle(.fkLabel)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, FokusSpacing.screenHorizontal)
            .padding(.vertical, FokusSpacing.lg)
        }
        .background(.fkBackground)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.analysis.mockExam")
    }

    /// Bu denemeye kadarki özetlerle (en yeni üstte sıra korunur) içgörüler.
    private var examInsights: [MockExamInsight] {
        MockExamInsights.insights(Array(mockData.summaries.drop(while: { $0.id != summary.id })), exam: summary.exam)
    }

    private func totalSection(previous: MockExamSummary?) -> some View {
        VStack(alignment: .leading, spacing: FokusSpacing.md) {
            Metric(label: "Toplam net", value: AnalysisFormat.formatNet(summary.net), size: .xl, tone: .accent)
                .accessibilityIdentifier("mockExam.totalNet")
            if let previous {
                HStack(spacing: FokusSpacing.xs) {
                    Text("Önceki \(summary.exam.rawValue) denemesine göre")
                        .fokusTextStyle(.footnote)
                        .foregroundStyle(.fkSecondaryLabel)
                    ChangeText(change: summary.net - previous.net)
                }
                .accessibilityElement(children: .combine)
            }
            Text(
                MockExamDetailText.counts(
                    correct: summary.correct, wrong: summary.wrong, blank: summary.blank)
            )
                .fokusTextStyle(.subheadline)
                .foregroundStyle(.fkSecondaryLabel)
        }
    }

    private func testsSection(changes: [String: Double], hasPrevious: Bool) -> some View {
        LineSection("Testler") {
            ForEach(summary.tests, id: \.testKey) { score in
                MockExamTestRow(
                    name: ExamTestCatalog.test(forKey: score.testKey)?.shortName ?? score.testKey,
                    score: score, change: hasPrevious ? changes[score.testKey] : nil)
            }
        }
    }

    private var rankSection: some View {
        LineSection(
            "Sıralama",
            footer: "Sıralamalar yayının kendi sıralamasıdır; genel YKS sıralaması değildir."
        ) {
            if let rank = exam.nationalRank {
                LineRow("Türkiye sıralaması (yayın içi)", value: AnalysisFormat.formatCount(rank))
            }
            if let rank = exam.provinceRank {
                LineRow("İl sıralaması (yayın içi)", value: AnalysisFormat.formatCount(rank))
            }
        }
    }
}

/// İşaretli net farkı; işaret metinde olduğu için renge bağımlı değildir (artı: başarı, eksi: tehlike).
struct ChangeText: View {
    let change: Double

    var body: some View {
        Text(AnalysisFormat.formatNetChange(change))
            .fokusTextStyle(.numeralSM)
            .foregroundStyle(color)
    }

    private var color: FokusColor {
        let text = AnalysisFormat.formatNetChange(change)
        if text.hasPrefix("+") { return .fkSuccess }
        if text.hasPrefix("\u{2212}") { return .fkDanger }
        return .fkSecondaryLabel
    }
}

/// Test tablosu satırı: kısa ad + D/Y/B, sağda net ve önceki denemeye göre fark.
private struct MockExamTestRow: View {
    let name: String
    let score: MockExamTestScore
    let change: Double?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: FokusSpacing.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).fokusTextStyle(.body).foregroundStyle(.fkLabel)
                    Text(
                        MockExamDetailText.counts(
                            correct: score.correct, wrong: score.wrong, blank: score.blank)
                    )
                    .fokusTextStyle(.subheadline)
                    .foregroundStyle(.fkSecondaryLabel)
                }
                Spacer(minLength: FokusSpacing.sm)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(AnalysisFormat.formatNet(score.net))
                        .fokusTextStyle(.numeralSM)
                        .foregroundStyle(.fkLabel)
                    if let change { ChangeText(change: change) }
                }
            }
            .frame(minHeight: fokusMinTapTarget)
            .padding(.vertical, FokusSpacing.md)
            Divider().overlay(.fkSeparator)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mockExam.test.\(score.testKey)")
    }
}

enum MockExamDetailText {
    /// "30D 6Y 4B · İsabet %83" (hiç işaretleme yoksa isabet yazılmaz).
    static func counts(correct: Int, wrong: Int, blank: Int) -> String {
        let base = AnalysisFormat.formatAnswerCounts(correct: correct, wrong: wrong, blank: blank)
        guard let accuracy = MockExamInsights.accuracy(correct: correct, wrong: wrong) else { return base }
        return "\(base) · İsabet \(AnalysisFormat.formatPercent(accuracy))"
    }
}

/// "Net kaybı": her test için soru sayısı kadar yatay yığılmış çubuk (net, yanlış kaybı, boş kaybı).
private struct MockExamNetLossSection: View {
    let summary: MockExamSummary

    var body: some View {
        let total = MockExamInsights.netLoss(summary)
        LineSection(
            "Net kaybı",
            footer: "Her yanlış 1,25, her boş 1 net kaybettirir."
        ) {
            ForEach(summary.tests, id: \.testKey) { score in
                MockExamNetLossRow(score: score)
            }
            VStack(alignment: .leading, spacing: FokusSpacing.sm) {
                Text(
                    "Yanlışlar \(AnalysisFormat.formatNet(total.lostToWrong)) net, boşlar \(AnalysisFormat.formatNet(total.lostToBlank)) net kaybettirdi."
                )
                .fokusTextStyle(.subheadline)
                .foregroundStyle(.fkLabel)
                legend
            }
            .padding(.vertical, FokusSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("analysis.mockExam.netLoss")
    }

    private var legend: some View {
        HStack(spacing: FokusSpacing.md) {
            legendItem("Net", fill: .fkAccent)
            legendItem("Yanlış kaybı", fill: .fkDanger)
            legendItem("Boş kaybı", fill: .fkSeparatorStrong)
        }
    }

    private func legendItem(_ title: String, fill: FokusColor) -> some View {
        HStack(spacing: FokusSpacing.xs) {
            RoundedRectangle(cornerRadius: 2).fill(fill).frame(width: 10, height: 10)
            Text(title).fokusTextStyle(.caption).foregroundStyle(.fkSecondaryLabel)
        }
    }
}

private struct MockExamNetLossRow: View {
    let score: MockExamTestScore

    var body: some View {
        let loss = MockExamInsights.netLoss(score)
        let name = ExamTestCatalog.test(forKey: score.testKey)?.shortName ?? score.testKey
        let net = max(loss.net, 0)
        let total = net + loss.lostToWrong + loss.lostToBlank
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: FokusSpacing.sm) {
                HStack {
                    Text(name).fokusTextStyle(.subheadline).foregroundStyle(.fkLabel)
                    Spacer(minLength: FokusSpacing.sm)
                    Text(
                        "Yanlış \(AnalysisFormat.formatNet(loss.lostToWrong)) · Boş \(AnalysisFormat.formatNet(loss.lostToBlank))"
                    )
                    .fokusTextStyle(.caption)
                    .foregroundStyle(.fkSecondaryLabel)
                }
                GeometryReader { proxy in
                    HStack(spacing: 1) {
                        segment(.fkAccent, value: net, total: total, width: proxy.size.width)
                        segment(.fkDanger, value: loss.lostToWrong, total: total, width: proxy.size.width)
                        segment(.fkSeparatorStrong, value: loss.lostToBlank, total: total, width: proxy.size.width)
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 10)
            }
            .padding(.vertical, FokusSpacing.md)
            Divider().overlay(.fkSeparator)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(name): net \(AnalysisFormat.formatNet(loss.net)), yanlışlar \(AnalysisFormat.formatNet(loss.lostToWrong)) net, boşlar \(AnalysisFormat.formatNet(loss.lostToBlank)) net kaybettirdi"
        )
    }

    @ViewBuilder
    private func segment(_ fill: FokusColor, value: Double, total: Double, width: CGFloat) -> some View {
        if value > 0, total > 0 {
            Rectangle().fill(fill).frame(width: max(0, (width - 2) * value / total))
        }
    }
}
