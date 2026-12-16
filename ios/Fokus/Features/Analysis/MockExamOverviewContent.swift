import FokusData
import FokusDesign
import FokusDomain
import SwiftUI

/// Analiz → Denemeler: oturum türü başına istatistik ve trend, ardından deneme listesi.
struct MockExamOverviewContent: View {
    let mockData: MockExamData

    @Environment(\.analysisActions) private var actions

    var body: some View {
        ScreenHeader("Analiz", eyebrow: "Denemeler", subtitle: "Tam deneme sonuçların") {
            Button("Deneme ekle") { actions.addMockExam() }
                .buttonStyle(.fokusSecondary)
                .fixedSize()
                .accessibilityIdentifier("analysis.addMockExam")
        }
        if mockData.isEmpty {
            EmptyStateView(
                "Henüz deneme kaydın yok", systemImage: "doc.text",
                message:
                    "Her test için yalnızca doğru ve yanlış sayılarını gir; boş ve net (D − Y/4) otomatik hesaplanır."
            ) {
                Button("İlk denemeni ekle") { actions.addMockExam() }
                    .buttonStyle(.fokusSecondary)
                    .accessibilityIdentifier("analysis.addFirstMockExam")
            }
        } else {
            ForEach(mockData.examTypes, id: \.self) { exam in
                MockExamStatsSection(exam: exam, summaries: mockData.summaries)
            }
            MockExamListSection(summaries: mockData.summaries, mockData: mockData)
        }
    }
}

/// "Denemeler" listesi: en yeni üstte.
private struct MockExamListSection: View {
    let summaries: [MockExamSummary]
    let mockData: MockExamData

    var body: some View {
        LineSection("Denemeler") {
            ForEach(summaries) { summary in
                NavigationLink(value: AnalysisRoute.mockExam(summary.id)) {
                    LineRow(
                        MockExamText.title(mockData.examsById[summary.id], exam: summary.exam),
                        subtitle: MockExamText.subtitle(mockData.examsById[summary.id], takenAt: summary.takenAt),
                        value: AnalysisFormat.formatNet(summary.net), showsChevron: true)
                }
                .buttonStyle(.fokusRow)
                .accessibilityIdentifier("analysis.mockExam.row.\(summary.id.uuidString)")
            }
        }
    }
}

/// Deneme satırı/başlığı metinleri.
enum MockExamText {
    /// Kullanıcının verdiği ad; yoksa "TYT denemesi".
    static func title(_ exam: MockExam?, exam type: ExamType) -> String {
        if let title = exam?.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return title }
        return "\(type.rawValue) denemesi"
    }

    /// "Yayın · 19 Kas 2026" (yayın yoksa yalnızca tarih).
    static func subtitle(_ exam: MockExam?, takenAt: Date) -> String {
        let date = AnalysisFormat.formatDate(takenAt)
        if let publisher = exam?.publisherName?.trimmingCharacters(in: .whitespacesAndNewlines), !publisher.isEmpty {
            return "\(publisher) · \(date)"
        }
        return date
    }
}
