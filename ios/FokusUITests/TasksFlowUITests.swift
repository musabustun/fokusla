import XCTest

/// Görevler modülü duman testi: rutin ve ödev ekle → Bugün listesinde gör → tamamla → ayrıntı.
@MainActor
final class TasksFlowUITests: FokusUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
    }

    private func openTasks() {
        open(tab: "Görevler", screen: "tasks")
    }

    private func addTask(title: String, kind: String? = nil) {
        tap("tasks.add")
        waitFor("task.form.title")
        if let kind { element("task.form.kind").buttons[kind].tap() }
        type(title, into: "task.form.title")
        tap("task.form.save")
        waitFor("task.check.\(title)")
    }

    private func isDone(_ title: String) -> Bool {
        (element("task.check.\(title)").value as? String) == "Tamamlandı"
    }

    func testAddRoutineAndAssignmentThenComplete() {
        openTasks()
        // Boş durum
        waitFor("tasks.empty.add")

        addTask(title: "Paragraf sorusu")
        addTask(title: "Fizik föyü", kind: "Ödev")

        // Bugün listesinde ikisi de açık
        XCTAssertFalse(isDone("Paragraf sorusu"))
        XCTAssertFalse(isDone("Fizik föyü"))
        XCTAssertTrue(app.staticTexts["0/2"].exists)

        element("task.check.Paragraf sorusu").tap()
        element("task.check.Fizik föyü").tap()
        XCTAssertTrue(waitUntil { isDone("Paragraf sorusu") && isDone("Fizik föyü") })
        XCTAssertTrue(app.staticTexts["2/2"].waitForExistence(timeout: 3))

        // Geri al
        element("task.check.Fizik föyü").tap()
        XCTAssertTrue(waitUntil { !isDone("Fizik föyü") })
        XCTAssertTrue(app.staticTexts["1/2"].waitForExistence(timeout: 3))

        // Ayrıntı: rutin istatistiği ve geri al
        element("task.open.Paragraf sorusu").tap()
        waitFor("task.detail")
        XCTAssertTrue(element("task.detail.stats").exists)
        XCTAssertTrue(app.buttons["Geri al"].exists)
    }

    func testDeleteTask() {
        openTasks()
        addTask(title: "Silinecek")
        element("task.open.Silinecek").tap()
        tap("task.detail.delete")
        tap("task.detail.confirmDelete")
        waitFor("tasks.empty.add")
        XCTAssertFalse(element("task.check.Silinecek").exists)
    }

    /// Görsel inceleme: yalnızca `FOKUS_SHOTS_DIR` verildiğinde çalışır.
    func testReviewScreenshots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FOKUS_SHOTS_DIR"] != nil)
        openTasks()
        attachScreenshot("tasks-empty", export: true)

        addTask(title: "50 paragraf sorusu")
        addTask(title: "Fizik ödev föyü 3", kind: "Ödev")
        element("task.check.50 paragraf sorusu").tap()
        attachScreenshot("tasks-today", export: true)

        element("tasks.mode").buttons["Tümü"].tap()
        attachScreenshot("tasks-all", export: true)
        element("tasks.mode").buttons["Bugün"].tap()

        element("task.open.50 paragraf sorusu").tap()
        waitFor("task.detail")
        attachScreenshot("tasks-detail", export: true)
        if element("task.detail.close").exists { element("task.detail.close").tap() }

        tap("tasks.add")
        waitFor("task.form.title")
        element("task.form.frequency").buttons["Belirli günler"].tap()
        element("task.form.weekday.1").tap()
        element("task.form.weekday.3").tap()
        attachScreenshot("tasks-form-routine", export: true)

        // iPad yatay: liste + yan ayrıntı paneli
        element("task.form.cancel").tap()
        if isPad {
            XCUIDevice.shared.orientation = .landscapeLeft
            waitFor("tasks.add")
            element("task.open.50 paragraf sorusu").tap()
            waitFor("task.detail")
            XCTAssertFalse(element("task.detail.close").exists, "Yatay iPad'de ayrıntı sheet değil yan panel olmalı")
            waitForStableFrame(of: element("task.detail"))  // döndürme bitsin
            attachScreenshot("tasks-split-landscape", fullScreen: true, export: true)
            XCUIDevice.shared.orientation = .portrait
        }
    }
}
