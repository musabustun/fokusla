import Charts
import FokusDesign
import FokusDomain
import SwiftUI

/// Bir oturum türünün deneme başına toplam net trendi (`NetTrendSection` stili): çizgi + nokta, sıfır çizgisi.
struct MockExamTrendChart: View {
    let points: [MockExamTrendPoint]
    /// Son denemelerin ortalama neti; verilirse kesikli yatay çizgi olarak çizilir.
    var recentAverage: Double?

    @Environment(\.fokusPalette) private var palette
    @Environment(\.calendar) private var calendar

    var body: some View {
        let accent = FokusColor.color(.accentInk, palette: palette)
        let separator = FokusColor.color(.separator, palette: palette)
        let secondary = FokusColor.color(.secondaryLabel, palette: palette)
        VStack(alignment: .leading, spacing: FokusSpacing.sm) {
            Text("NET TRENDİ")
                .fokusTextStyle(.eyebrow)
                .foregroundStyle(.fkSecondaryLabel)
                .accessibilityHidden(true)
            Chart {
                RuleMark(y: .value("Sıfır", 0))
                    .foregroundStyle(separator)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                if let recentAverage {
                    RuleMark(y: .value("Son ortalama", recentAverage))
                        .foregroundStyle(secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    LineMark(x: .value("Deneme", index), y: .value("Net", point.net))
                        .foregroundStyle(accent)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Deneme", index), y: .value("Net", point.net))
                        .foregroundStyle(accent)
                        .symbolSize(36)
                }
            }
            .chartXScale(domain: -0.4...(Double(max(points.count - 1, 0)) + 0.4))
            .chartYScale(domain: yDomain)
            .chartXAxis {
                AxisMarks(values: labelIndices) { value in
                    AxisValueLabel {
                        if let index = value.as(Int.self), points.indices.contains(index) {
                            Text(AnalysisFormat.formatShortDate(points[index].takenAt, calendar: calendar))
                                .fokusTextStyle(.caption)
                                .foregroundStyle(secondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(separator)
                    if let net = value.as(Double.self) {
                        AxisValueLabel {
                            Text(AnalysisFormat.formatNet(net))
                                .fokusTextStyle(.caption)
                                .foregroundStyle(secondary)
                        }
                    }
                }
            }
            .frame(height: 160)
            if let recentAverage {
                Text("Kesikli çizgi: son \(MockExamCalc.recentLimit) deneme ortalaması (\(AnalysisFormat.formatNet(recentAverage)))")
                    .fokusTextStyle(.footnote)
                    .foregroundStyle(.fkSecondaryLabel)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Net trendi: \(points.count) deneme, son net \(AnalysisFormat.formatNet(points.last?.net ?? 0))"
            + (recentAverage.map { ", son \(MockExamCalc.recentLimit) ortalama \(AnalysisFormat.formatNet($0))" } ?? "")
        )
        .accessibilityIdentifier("analysis.mockExam.trend")
    }

    /// En çok 4 etiket: ilk, son ve arası.
    private var labelIndices: [Int] {
        let last = points.count - 1
        guard last > 0 else { return [0] }
        if points.count <= 4 { return Array(0...last) }
        let step = Double(last) / 3
        return Array(Set((0...3).map { Int((Double($0) * step).rounded()) })).sorted()
    }

    private var yDomain: ClosedRange<Double> {
        let nets = points.map(\.net) + [0] + (recentAverage.map { [$0] } ?? [])
        let low = nets.min() ?? 0
        let high = nets.max() ?? 0
        let pad = Swift.max((high - low) * 0.12, 1)
        return (low - pad)...(high + pad)
    }
}
