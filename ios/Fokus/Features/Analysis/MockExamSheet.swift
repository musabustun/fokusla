import FokusData
import FokusDesign
import FokusDomain
import SwiftData
import SwiftUI

/// Deneme ekle/düzenle/sil. Her test için yalnızca doğru ve yanlış girilir; boş ve net otomatik.
struct MockExamSheet: View {
    let field: YksField
    let editing: MockExam?
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar

    @State private var values: MockExamForm.Values
    @State private var isSubmitted = false
    @State private var saveError: String?
    @State private var showsDeleteConfirm = false

    private let today: Date
    private let examOptions: [ExamType]

    init(field: YksField, mockData: MockExamData, editing: MockExam?, onClose: @escaping () -> Void) {
        let now = Date.now
        let examField = editing.flatMap(\.field) ?? field
        self.field = examField
        self.editing = editing
        self.onClose = onClose
        today = now
        var options = ExamTestCatalog.exams(for: examField)
        if let editing, !options.contains(editing.exam) { options.append(editing.exam) }
        examOptions = options
        _values = State(
            initialValue: editing.map {
                MockExamForm.values(
                    exam: $0.exam, field: examField, title: $0.title, publisherName: $0.publisherName,
                    takenAt: $0.takenAt, scores: mockData.summary(for: $0.id)?.tests ?? [],
                    nationalRank: $0.nationalRank, provinceRank: $0.provinceRank, note: $0.note)
            } ?? MockExamForm.emptyValues(today: now, field: examField))
    }

    private var validation: MockExamForm.Validation {
        MockExamForm.validate(values, today: today, calendar: calendar)
    }

    private var errors: [MockExamForm.Field: String] {
        guard isSubmitted, case .invalid(let errors) = validation else { return [:] }
        return errors
    }

    var body: some View {
        NavigationStack {
            Form {
                infoSection
                ForEach(values.visibleTests) { test in testSection(test) }
                totalSection
                rankSection
                if editing != nil { deleteSection }
            }
            .analysisFormStyle()
            .navigationTitle(editing == nil ? "Deneme ekle" : "Denemeyi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç", action: onClose).accessibilityIdentifier("mockExam.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("mockExam.save")
                }
            }
        }
        .presentationDetents([.large])
        .accessibilityIdentifier("mockExam.sheet")
        .confirmationDialog(
            AnalysisSheetText.deleteConfirmTitle, isPresented: $showsDeleteConfirm, titleVisibility: .visible
        ) {
            Button("Sil", role: .destructive, action: delete)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(AnalysisSheetText.mockExamDeleteMessage)
        }
    }

    // MARK: Bölümler

    private var infoSection: some View {
        Section {
            Picker("Oturum", selection: $values.exam) {
                ForEach(examOptions, id: \.self) { Text($0.rawValue).tag($0) }
            }
            // Düzenlemede tür değişmez: diğer türün testleri görünmediği için kayıtlı test satırları silinirdi.
            .disabled(editing != nil)
            .accessibilityIdentifier("mockExam.exam")
            LabeledContent("Deneme adı") {
                TextField("Deneme adı", text: $values.title, prompt: Text("ör. TYT-5"))
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("mockExam.title")
            }
            FieldErrorText(text: errors[.title])
            LabeledContent("Yayın") {
                TextField("Yayın", text: $values.publisherName, prompt: Text("ör. Çap Yayınları"))
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("mockExam.publisher")
            }
            FieldErrorText(text: errors[.publisherName])
            DatePicker("Tarih", selection: $values.date, in: ...today, displayedComponents: .date)
                .environment(\.locale, AnalysisFormat.locale)
                .accessibilityIdentifier("mockExam.date")
            FieldErrorText(text: errors[.date])
        }
        .analysisRows()
    }

    private func testSection(_ test: ExamTest) -> some View {
        Section {
            HStack(spacing: FokusSpacing.lg) {
                countField("Doğru", id: "mockExam.correct.\(test.key)", text: countBinding(test.key, \.correct))
                countField("Yanlış", id: "mockExam.wrong.\(test.key)", text: countBinding(test.key, \.wrong))
            }
            FieldErrorText(text: errors[.correct(testKey: test.key)])
            FieldErrorText(text: errors[.wrong(testKey: test.key)])
            FieldErrorText(text: errors[.total(testKey: test.key)])
            Text(previewText(test))
                .fokusTextStyle(.numeralSM)
                .foregroundStyle(.fkSecondaryLabel)
                .accessibilityIdentifier("mockExam.preview.\(test.key)")
        } header: {
            Text("\(test.shortName) (\(AnalysisFormat.formatQuestionCount(test.questionCount)))")
        }
        .analysisRows()
    }

    private var totalSection: some View {
        Section {
            Text(totalText)
                .fokusTextStyle(.numeralSM)
                .foregroundStyle(.fkLabel)
                .accessibilityIdentifier("mockExam.previewNet")
            FieldErrorText(text: errors[.tests])
            FieldErrorText(text: saveError)
        }
        .analysisRows()
    }

    private var rankSection: some View {
        Section {
            LabeledContent("Türkiye sıralaması") {
                TextField("Türkiye sıralaması", text: $values.nationalRank, prompt: Text("İsteğe bağlı"))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("mockExam.nationalRank")
            }
            FieldErrorText(text: errors[.nationalRank])
            LabeledContent("İl sıralaması") {
                TextField("İl sıralaması", text: $values.provinceRank, prompt: Text("İsteğe bağlı"))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("mockExam.provinceRank")
            }
            FieldErrorText(text: errors[.provinceRank])
            TextField("Not", text: $values.note, prompt: Text("Not (isteğe bağlı)"), axis: .vertical)
                .lineLimit(1...4)
                .accessibilityIdentifier("mockExam.note")
            FieldErrorText(text: errors[.note])
        } header: {
            Text("İsteğe bağlı")
        } footer: {
            Text("Sıralamalar yayının kendi sıralamasıdır (yayın içi).")
        }
        .analysisRows()
    }

    private var deleteSection: some View {
        Section {
            Button("Denemeyi sil", role: .destructive) { showsDeleteConfirm = true }
                .accessibilityIdentifier("mockExam.delete")
        }
        .analysisRows()
    }

    private func countField(_ title: String, id: String, text: Binding<String>) -> some View {
        HStack {
            Text(title).foregroundStyle(.fkLabel)
            TextField(title, text: text, prompt: Text("0"))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .fokusTextStyle(.numeralSM)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, minHeight: fokusMinTapTarget)
    }

    // MARK: Bağlamalar ve türetilmiş değerler

    private func countBinding(_ key: String, _ keyPath: WritableKeyPath<MockExamForm.CountValues, String>)
        -> Binding<String>
    {
        Binding(
            get: { values.counts(for: key)[keyPath: keyPath] },
            set: { newValue in
                var counts = values.counts(for: key)
                counts[keyPath: keyPath] = newValue
                values.counts[key] = counts
            })
    }

    private func previewText(_ test: ExamTest) -> String {
        guard let score = MockExamForm.previewScore(values, test: test) else { return "Boş — · Net —" }
        return "Boş \(AnalysisFormat.formatCount(score.blank)) · Net \(AnalysisFormat.formatNet(score.net))"
    }

    private var totalText: String {
        MockExamForm.previewNet(values).map { "Toplam net: \(AnalysisFormat.formatNet($0))" } ?? "Toplam net: —"
    }

    // MARK: Eylemler

    private func save() {
        isSubmitted = true
        guard case .valid(let input) = validation else { return }
        do {
            let repository = MockExamRepository(context: modelContext)
            if let editing {
                try repository.update(editing, with: input, calendar: calendar)
            } else {
                try repository.add(input, calendar: calendar)
            }
            onClose()
        } catch {
            saveError = AnalysisSheetText.saveFailed
        }
    }

    private func delete() {
        guard let editing else { return }
        do {
            try MockExamRepository(context: modelContext).delete(editing)
            onClose()
        } catch {
            saveError = AnalysisSheetText.saveFailed
        }
    }
}
