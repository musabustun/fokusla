import XCTest

final class AnalysisFlowUITests: FokusUITestCase {
    private func launchAnalysis(seed: Bool = false, theme: String? = nil) {
        launch(theme: theme, extraArguments: seed ? ["-FokusUITestAnalysisSeed", "1"] : [])
        open(tab: "Analiz", screen: "analysis")
        XCTAssertTrue(first(prefix: "analysis.subject.").waitForExistence(timeout: 10))
    }

    private func hasText(_ fragment: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch
    }

    // MARK: - Testler

    /// Konu sayfasından test ekle → konu analizinde net görünür (D 12, Y 4 → net 11,00).
    func testAddTestShowsNetInTopicAnalysis() {
        launchAnalysis()

        first(prefix: "analysis.subject.").tap()
        let topicRow = first(prefix: "analysis.topic.")
        XCTAssertTrue(topicRow.waitForExistence(timeout: 5))
        topicRow.tap()

        tap("analysis.addFirstTest")
        waitFor("analysis.testSheet")

        type("20", into: "analysis.field.questionCount")
        type("12", into: "analysis.field.correct")
        type("4", into: "analysis.field.wrong")
        // Boş otomatik: 20 − 12 − 4 = 4; önizleme neti gösterir.
        XCTAssertTrue(hasText("Net: 11,00").waitForExistence(timeout: 5))
        app.buttons["analysis.save"].tap()
        // Tek dokunuş kaydetmeli ve sayfayı kapatmalı (klavye açıkken de).
        XCTAssertTrue(
            element("analysis.testSheet").waitForNonExistence(timeout: 5), "Kaydet tek dokunuşla sayfayı kapatmalı")

        waitFor("analysis.summary.net")
        XCTAssertTrue(hasText("11,00").waitForExistence(timeout: 5), "Net 11,00 görünmeli")
        XCTAssertTrue(hasText("12D 4Y 4B").waitForExistence(timeout: 5), "Test satırı görünmeli")
        let rows = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'analysis.result.'"))
        XCTAssertEqual(rows.count, 1, "Tek kayıt oluşmalı (çift kaydetme yok)")
    }

    /// Geçersiz form kaydedilmez ve hata gösterir.
    func testInvalidFormShowsErrorAndDoesNotSave() {
        launchAnalysis()
        tap("analysis.addFirstTest")
        waitFor("analysis.testSheet")
        app.buttons["analysis.save"].tap()
        XCTAssertTrue(hasText("Ders seçmelisin.").waitForExistence(timeout: 5))
        XCTAssertTrue(element("analysis.testSheet").exists)
    }

    /// Kullanıcı dersi ekle → listede görünür.
    func testAddCustomSubject() {
        launchAnalysis()
        tap("analysis.addSubject")
        waitFor("analysis.subjectSheet")
        type("Problemler", into: "analysis.field.name")
        app.buttons["analysis.save"].tap()
        waitForAbsence("analysis.subjectSheet", timeout: 5)
        XCTAssertTrue(app.staticTexts["Problemler"].waitForExistence(timeout: 5))
    }

    /// Denemeler: ekle (47,00) → ayrıntı (Türkçe 28,00) → düzenle (48,00) → sil (liste boşalır).
    func testMockExamAddEditDeleteFlow() {
        launchAnalysis()

        element("analysis.mode").buttons["Denemeler"].tap()
        tap("analysis.addFirstMockExam")
        waitFor("mockExam.sheet")

        type("30", into: "mockExam.correct.tyt-turkce")
        type("8", into: "mockExam.wrong.tyt-turkce")
        reveal("mockExam.correct.tyt-temel-matematik", in: "mockExam.sheet")
        type("20", into: "mockExam.correct.tyt-temel-matematik")
        type("4", into: "mockExam.wrong.tyt-temel-matematik")
        // Form tembeldir: alttaki toplam ekran dışında olabilir; son girilen testin canlı önizlemesine bak.
        let mathPreview = waitFor("mockExam.preview.tyt-temel-matematik")
        XCTAssertTrue(mathPreview.label.contains("Net 19,00"), "Matematik önizlemesi: \(mathPreview.label)")
        tapUntilClosed("mockExam.save", closing: "mockExam.sheet")

        let row = first(prefix: "analysis.mockExam.row.")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("47,00"), "Listede net 47,00 olmalı: \(row.label)")
        XCTAssertTrue(element("analysis.mockExam.stats.TYT").exists)
        XCTAssertTrue(element("analysis.mockExam.tests.TYT").exists, "Testlere göre bölümü görünmeli")
        XCTAssertTrue(element("analysis.mockExam.insights.TYT").exists, "Öne çıkanlar görünmeli")
        row.tap()

        waitFor("screen.analysis.mockExam")
        let turkish = waitFor("mockExam.test.tyt-turkce")
        XCTAssertTrue(turkish.label.contains("28,00"), "Türkçe neti 28,00 olmalı: \(turkish.label)")

        tap("mockExam.edit")
        waitFor("mockExam.sheet")
        let wrong = app.textFields["mockExam.wrong.tyt-turkce"]
        XCTAssertTrue(wrong.waitForExistence(timeout: 5))
        // Çift dokunuş mevcut sayıyı seçer; yazılan değer onun yerine geçer.
        wrong.doubleTap()
        wrong.typeText("4")
        let turkishPreview = waitFor("mockExam.preview.tyt-turkce")
        XCTAssertTrue(
            waitUntil { turkishPreview.label.contains("Net 29,00") }, "Türkçe önizlemesi: \(turkishPreview.label)")
        tapUntilClosed("mockExam.save", closing: "mockExam.sheet")
        XCTAssertTrue(element("mockExam.totalNet").label.contains("48,00"), "Toplam net 48,00 olmalı")

        tap("mockExam.edit")
        waitFor("mockExam.sheet")
        reveal("mockExam.delete", in: "mockExam.sheet").tap()
        let confirm = app.buttons["Sil"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Silme onayı görünmeli")
        confirm.tap()
        waitForAbsence("mockExam.sheet", timeout: 5)
        XCTAssertTrue(element("analysis.addFirstMockExam").waitForExistence(timeout: 5), "Silince liste boşalmalı")
        XCTAssertFalse(first(prefix: "analysis.mockExam.row.").exists)
    }

    /// iPad yatayda ders listesi ve ayrıntı yan yana; ders seçimi ayrıntıyı açar. (iPhone'da atlanır.)
    func testIPadLandscapeShowsSplitView() throws {
        try XCTSkipUnless(isPad, "Yalnızca iPad")
        launchAnalysis(seed: true, theme: "dark")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(element("analysis.sidebar").waitForExistence(timeout: 10), "Yatayda ders listesi yan panelde olmalı")
        first(prefix: "analysis.subject.").tap()
        waitFor("analysis.subjectDetail")
        XCTAssertTrue(element("analysis.sidebar").exists, "Ders seçilince liste yan yana kalmalı")
        attachScreenshot("analysis-ipad-split-dark", fullScreen: true)
        XCUIDevice.shared.orientation = .portrait
    }

    /// Örnek veriyle: gidişat ve en zayıf konular görünür; ders → konu → test formu açılır (ekran görüntüleriyle).
    func testSeededOverviewAndNavigation() {
        launchAnalysis(seed: true, theme: "light")
        waitFor("analysis.trend")
        XCTAssertTrue(first(prefix: "analysis.weak.").waitForExistence(timeout: 5), "En zayıf konu görünmeli")
        attachScreenshot("analysis-overview", fullScreen: true)

        first(prefix: "analysis.subject.").tap()
        waitFor("analysis.subjectDetail")
        let topicRow = first(prefix: "analysis.topic.")
        XCTAssertTrue(topicRow.waitForExistence(timeout: 5))
        topicRow.tap()
        waitFor("analysis.topicDetail")
        tap("analysis.addTest")
        waitFor("analysis.testSheet")
        attachScreenshot("analysis-sheet", fullScreen: true)
    }
}
