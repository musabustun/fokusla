import Charts
import FokusData
import FokusDesign
import FokusDomain
import SwiftUI

/// Bir oturum türünün (TYT/AYT/YDT) deneme istatistikleri: son net, özet rakamlar, gidişat/istikrar,
/// öne çıkanlar, net trendi ve testlere göre döküm.
struct MockExamStatsSection: View {
    let exam: ExamType
    let summaries: [MockExamSummary]

    var body: some View {
        let stats = MockExamCalc.stats(summaries, exam: exam)
        let trend = MockExamCalc.trend(summaries, exam: exam)
        let recent = MockExamInsights.recentNets(summaries, exam: exam)
        if let stats {
            VStack(alignment: .leading, spacing: FokusSpacing.lg) {
                Text("\(exam.rawValue) DENEMELERİ")
                    .fokusTextStyle(.eyebrow)
                    .foregroundStyle(.fkSecondaryLabel)
                    .accessibilityAddTraits(.isHeader)
                Metric(
                    label: "Son net", value: AnalysisFormat.formatNet(stats.lastNet),
                    caption: stats.changeFromPrevious.map {
                        "Önceki \(exam.rawValue) denemesine göre \(AnalysisFormat.formatNetChange($0))"
                    }, size: .xl, tone: .accent)
                Divider().overlay(.fkSeparator)
                cells(
                    ("Son \(MockExamCalc.recentLimit) ort.", AnalysisFormat.formatNet(stats.recentAverageNet), nil),
                    ("En iyi net", AnalysisFormat.formatNet(stats.bestNet), nil),
                    ("Deneme", AnalysisFormat.formatCount(stats.count), nil))
                if recent.count >= MockExamInsights.minExamsForTrend,
                    let slope = MockExamInsights.slope(recent),
                    let deviation = MockExamInsights.standardDeviation(recent)
                {
                    cells(
                        ("Gidişat", AnalysisFormat.formatNetChange(slope), "deneme başına"),
                        ("İstikrar", "±\(AnalysisFormat.formatNet(deviation))", "net"),
                        nil)
                }
                MockExamInsightRows(
                    title: "Öne çıkanlar", insights: MockExamInsights.insights(summaries, exam: exam),
                    identifier: "analysis.mockExam.insights.\(exam.rawValue)")
                if trend.count >= 2 {
                    MockExamTrendChart(points: trend, recentAverage: stats.recentAverageNet)
                }
                MockExamTestStatsSection(exam: exam, summaries: summaries)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("analysis.mockExam.stats.\(exam.rawValue)")
        }
    }

    private typealias Cell = (label: String, value: String, caption: String?)

    /// En çok üç eşit sütunlu rakam satırı; boş sütun (`nil`) yer tutar.
    private func cells(_ first: Cell?, _ second: Cell?, _ third: Cell?) -> some View {
        HStack(alignment: .top, spacing: 0) {
            cell(first)
            Divider().overlay(.fkSeparator).padding(.horizontal, FokusSpacing.md)
            cell(second)
            Divider().overlay(.fkSeparator).padding(.horizontal, FokusSpacing.md)
            cell(third)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func cell(_ cell: Cell?) -> some View {
        if let cell {
            Metric(label: cell.label, value: cell.value, caption: cell.caption, size: .md)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }
}

/// "Öne çıkanlar": her içgörü bir simge ve bir cümle; içgörü yoksa hiçbir şey çizilmez.
struct MockExamInsightRows: View {
    let title: String
    let insights: [MockExamInsight]
    let identifier: String

    var body: some View {
        if !insights.isEmpty {
            LineSection(title) {
                ForEach(Array(insights.enumerated()), id: \.offset) { _, insight in
                    VStack(spacing: 0) {
                        HStack(alignment: .top, spacing: FokusSpacing.md) {
                            Image(systemName: Self.symbol(insight))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.fkAccentInk)
                                .frame(width: 24, height: 24)
                                .accessibilityHidden(true)
                            Text(MockExamInsights.message(insight))
                                .fokusTextStyle(.subheadline)
                                .foregroundStyle(.fkLabel)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: fokusMinTapTarget)
                        .padding(.vertical, FokusSpacing.md)
                        Divider().overlay(.fkSeparator)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(identifier)
        }
    }

    static func symbol(_ insight: MockExamInsight) -> String {
        switch insight {
        case .personalBest: "trophy"
        case .trend(_, let perExam, _): perExam >= 0 ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis"
        case .weakestTest: "target"
        case .attemptMore: "arrow.up.forward"
        case .wrongsCostMost: "exclamationmark.triangle"
        }
    }
}

/// "Testlere göre": her test için son ortalama, en iyi, son değişim, soru başına net oranı ve sparkline.
struct MockExamTestStatsSection: View {
    let exam: ExamType
    let summaries: [MockExamSummary]

    var body: some View {
        let trends = MockExamInsights.testTrends(summaries, exam: exam)
        if !trends.isEmpty {
            LineSection(
                "Testlere göre",
                footer: "Çubuk, son denemelerdeki net / soru oranını gösterir."
            ) {
                ForEach(trends, id: \.testKey) { trend in
                    MockExamTestStatRow(trend: trend)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("analysis.mockExam.tests.\(exam.rawValue)")
        }
    }
}

private struct MockExamTestStatRow: View {
    let trend: MockExamTestTrend

    var body: some View {
        let name = ExamTestCatalog.test(forKey: trend.testKey)?.shortName ?? trend.testKey
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: FokusSpacing.sm) {
                HStack(spacing: FokusSpacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).fokusTextStyle(.body).foregroundStyle(.fkLabel)
                        Text("En iyi \(AnalysisFormat.formatNet(trend.bestNet))")
                            .fokusTextStyle(.subheadline)
                            .foregroundStyle(.fkSecondaryLabel)
                    }
                    Spacer(minLength: FokusSpacing.sm)
                    if trend.points.count >= 2 {
                        MockExamSparkline(nets: trend.points.map(\.net))
                    }
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(AnalysisFormat.formatNet(trend.recentAverageNet))
                            .fokusTextStyle(.numeralSM)
                            .foregroundStyle(.fkLabel)
                        if let change = trend.lastChange { ChangeText(change: change) }
                    }
                    .frame(minWidth: 72, alignment: .trailing)
                }
                ProgressBar(value: trend.recentNetRatio)
            }
            .frame(minHeight: fokusMinTapTarget)
            .padding(.vertical, FokusSpacing.md)
            Divider().overlay(.fkSeparator)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(name), son ortalama net \(AnalysisFormat.formatNet(trend.recentAverageNet)), en iyi \(AnalysisFormat.formatNet(trend.bestNet)), net oranı \(AnalysisFormat.formatPercent(max(0, trend.recentNetRatio)))"
                + (trend.lastChange.map { ", son değişim \(AnalysisFormat.formatNetChange($0))" } ?? "")
        )
        .accessibilityIdentifier("analysis.mockExam.testStat.\(trend.testKey)")
    }
}

/// Eksensiz küçük çizgi (testin deneme başına neti).
private struct MockExamSparkline: View {
    let nets: [Double]

    @Environment(\.fokusPalette) private var palette

    var body: some View {
        let accent = FokusColor.color(.accentInk, palette: palette)
        Chart {
            ForEach(Array(nets.enumerated()), id: \.offset) { index, net in
                LineMark(x: .value("Deneme", index), y: .value("Net", net))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
        .frame(width: 64, height: 28)
        .accessibilityHidden(true)
    }
}
