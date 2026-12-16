import XCTest

/// Bugün modülü duman testi: boş durum, görev tamamlama, "Odak başlat" ile Odak'a geçiş.
@MainActor
final class TodayFlowUITests: FokusUITestCase {
    private func launchToday(seed: String? = nil) {
        launch(extraArguments: seed.map { ["-FokusUITestTodaySeed", $0] } ?? [])
    }

    private func isDone(_ title: String) -> Bool {
        (element("today.task.\(title)").value as? String) == "Tamamlandı"
    }

    /// Boş durum + "Odak başlat" aynı açılışta: ikisi de boş profille başlar.
    func testEmptyStateShowsMotivatingPromptsAndStartFocusOpensFocusScreen() {
        launchToday()
        XCTAssertTrue(element("today.focus.start").exists)
        XCTAssertTrue(element("today.focus.total").exists)
        XCTAssertTrue(element("today.focus.goalHint").exists)
        XCTAssertTrue(element("today.tasks.empty").exists)
        XCTAssertTrue(element("today.tests.empty").exists)
        XCTAssertTrue(element("today.books.empty").exists)
        XCTAssertFalse(element("today.focus.active").exists)

        tap("today.focus.start")
        waitFor("screen.focus")
    }

    func testCompleteAndUndoTask() {
        launchToday(seed: "tasks")
        let routine = waitFor("today.task.Paragraf 20 soru")
        scrollIntoView(routine)
        XCTAssertTrue(routine.isHittable, "görev ekrana getirilemedi")
        XCTAssertFalse(isDone("Paragraf 20 soru"))
        XCTAssertEqual(element("today.tasks.progress").label, "1 görevin 0 tanesi tamamlandı")

        routine.tap()
        XCTAssertTrue(waitUntil { isDone("Paragraf 20 soru") })
        XCTAssertEqual(element("today.tasks.progress").label, "1 görevin 1 tanesi tamamlandı")
        XCTAssertTrue(element("today.tasks.allDone").exists)

        routine.tap()
        XCTAssertTrue(waitUntil { !isDone("Paragraf 20 soru") })
        XCTAssertFalse(element("today.tasks.allDone").exists)
    }

    /// Görsel inceleme: yalnızca `FOKUS_SHOTS_DIR` verildiğinde çalışır.
    func testReviewScreenshots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FOKUS_SHOTS_DIR"] != nil)
        launchToday(seed: "full")
        waitFor("today.tasks")
        attachScreenshot("today-full-1", export: true)
        app.swipeUp()
        attachScreenshot("today-full-2", export: true)
        app.swipeUp()
        attachScreenshot("today-full-3", export: true)
    }

    func testReviewEmptyScreenshots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FOKUS_SHOTS_DIR"] != nil)
        launchToday()
        attachScreenshot("today-empty-1", export: true)
        app.swipeUp()
        attachScreenshot("today-empty-2", export: true)
        app.swipeUp()
        attachScreenshot("today-empty-3", export: true)
    }
}
