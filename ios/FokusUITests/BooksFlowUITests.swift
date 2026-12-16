import XCTest

/// Kitaplar modülü duman testleri: kitap ekle → ilerleme gir → yüzde güncellenir; geçersiz girdi;
/// arşivle / sil; ayrıca açık/koyu temada ekran görüntüleri (`-FokusUITestBooksSeed demo`).
@MainActor
final class BooksFlowUITests: FokusUITestCase {
    // MARK: Yardımcılar

    private func launchBooks(seed: Bool = false, theme: String? = "dark") {
        launch(theme: theme, extraArguments: seed ? ["-FokusUITestBooksSeed", "demo"] : [])
        open(tab: "Kitaplar", screen: "books", shortcut: "today.shortcut.books")
    }

    /// iPad (kenar çubuğu var) mı, iPhone mu?

    /// Başlığı içeren kitap satırı.
    private func row(titled title: String) -> XCUIElement {
        app.buttons.matching(identifier: "book.row").matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    /// iPhone'da listeden satıra dokunup detayı açar; iPad'de satır seçilir (yan panel).
    private func openDetail(ofRow row: XCUIElement) {
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        waitFor("book.detail.percent")
    }

    /// iPhone'da itilmiş detaydan listeye döner (iPad'de gerekmez).
    private func backToListIfNeeded() {
        // iPad dikeyde kenar çubuğu olsa da kitap detayı yığına itilir: karar liste görünürlüğüne göre verilir.
        if element("books.tab").waitForExistence(timeout: 1) { return }
        let back = app.navigationBars.buttons["BackButton"]
        (back.exists ? back : app.navigationBars.buttons.element(boundBy: 0)).tap()
        waitFor("books.tab")
    }

    /// Hata satırı formun sonunda; iPad'de liste tembel olduğundan görünene dek kaydırır.
    private func revealFormError() {
        let error = element("book.form.error")
        for _ in 0..<4 where !error.exists { element("book.form").swipeUp() }
    }

    // MARK: Testler

    func testAddBookEnterProgressUpdatesPercent() {
        launchBooks()

        tap("books.addFirst")
        type("UI Test Kitabı", into: "book.form.title")
        type("100", into: "book.form.total")
        attachScreenshot("form", fullScreen: true)
        tapUntilClosed("book.form.save", closing: "book.form")

        // iPad'de yeni kitap otomatik seçilir; iPhone'da listeden açılır.
        if !element("book.detail.percent").waitForExistence(timeout: 3) {
            openDetail(ofRow: row(titled: "UI Test Kitabı"))
        }
        waitForLabel("book.detail.percent", equals: "%0")

        tap("book.detail.addProgress")
        type("40", into: "book.progress.reached")
        attachScreenshot("progress-sheet", fullScreen: true)
        tapUntilClosed("book.progress.save", closing: "book.progress")

        waitForLabel("book.detail.percent", equals: "%40")
        waitForLabel("book.detail.position", equals: "Test 40")

        // Toplamı aşan ilerleme (150 / 100): yüzde %100'de sınırlanır, kitap tamamlandı olur.
        tap("book.detail.addProgress")
        let reached = waitFor("book.progress.reached")
        reached.tap()
        reached.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "150")
        tapUntilClosed("book.progress.save", closing: "book.progress")
        waitForLabel("book.detail.percent", equals: "%100")
    }

    func testInvalidInputShowsErrors() {
        launchBooks()

        tap("books.addFirst")
        tap("book.form.save")
        revealFormError()
        waitForLabel("book.form.error", equals: "Kitap adı boş olamaz.")
        // Hata satırına kaydırılmış formda alanlara geri dönmek iPad'de odak kaybettiriyor: formu yeniden aç.
        tap("book.form.cancel")
        tap("books.addFirst")

        type("Hatalı Toplam", into: "book.form.title")
        type("0", into: "book.form.total")
        // iPad'de klavye tuş önizlemesi ilk dokunuşu yutabilir: hata metni değişene dek en çok 3 deneme.
        let expected = "Toplam pozitif bir tam sayı olmalı."
        let error = element("book.form.error")
        for _ in 1...3 where !(error.exists && error.label == expected) {
            tap("book.form.save")
            revealFormError()
            waitUntil(timeout: 2) { error.exists && error.label == expected }
        }
        waitForLabel("book.form.error", equals: expected)

        tap("book.form.cancel")
        XCTAssertFalse(element("book.row").waitForExistence(timeout: 1), "iptal kitap eklememeli")
    }

    func testArchiveMovesBookToFinished() {
        launchBooks(seed: true)
        let title = "TYT Matematik Soru Bankası"

        openDetail(ofRow: row(titled: title))
        tap("book.detail.archive")
        backToListIfNeeded()

        // Arşivlenen kitap "Devam eden"den çıkar, "Biten"de görünür.
        XCTAssertTrue(row(titled: title).waitForNonExistence(timeout: 3))
        // iPad'de segment, `books.tab` altında düğme olarak görünmeyebilir: başlığa göre ara.
        let finishedTab = element("books.tab").buttons["Biten"].exists ? element("books.tab").buttons["Biten"] : app.buttons["Biten"].firstMatch
        XCTAssertTrue(finishedTab.waitForExistence(timeout: 5), "Biten sekmesi yok")
        finishedTab.tap()
        XCTAssertTrue(row(titled: title).waitForExistence(timeout: 5))
    }

    func testDeleteBookRemovesItFromList() {
        launchBooks(seed: true)
        let title = "Kimya Soru Bankası"

        openDetail(ofRow: row(titled: title))
        tap("book.detail.delete")
        let confirm = app.buttons["Sil"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()

        // iPhone'da silinen kitabın ekranı kendiliğinden kapanır (listeye döner); iPad'de panel boşalır.
        waitFor("books.tab")
        XCTAssertTrue(row(titled: title).waitForNonExistence(timeout: 3))
    }

    func testScreenshotsDark() { captureScreenshots(theme: "dark") }
    func testScreenshotsLight() { captureScreenshots(theme: "light") }

    private func captureScreenshots(theme: String) {
        launchBooks(seed: true, theme: theme)
        XCTAssertTrue(app.buttons.matching(identifier: "book.row").firstMatch.waitForExistence(timeout: 5))
        attachScreenshot("\(theme)-list", fullScreen: true)

        openDetail(ofRow: row(titled: "TYT Matematik Soru Bankası"))
        attachScreenshot("\(theme)-detail", fullScreen: true)
        app.swipeUp()
        attachScreenshot("\(theme)-detail-scrolled", fullScreen: true)
    }
}
