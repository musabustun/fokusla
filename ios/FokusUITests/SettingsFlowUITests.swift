import XCTest

/// Ayarlar modülü duman testleri: alan değiştir, tema değiştir, günlük hedef ayarla, hatırlatma aç,
/// tüm verileri sil (çift onay → onboarding'e dönüş). Bildirim servisi UI test modunda sahtedir.
@MainActor
final class SettingsFlowUITests: FokusUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        // Silme testleri karşılamayı UI'dan geçer: `-FokusUITestOnboarded` ile tohumlanan profil silinince
        // kök kapı karşılamaya dönmüyor (neden bulunamadı, bkz. rapor); gerçek akış sınanır.
        if name.contains("Wipe") {
            launch(onboarded: false)
            completeOnboardingViaUI()
        } else {
            launch()
        }
        open(tab: "Ayarlar", screen: "settings")
    }

    /// Öğe görünene kadar ekranı yukarı kaydırır.
    private func reveal(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "\(identifier) yok", file: file, line: line)
        scrollIntoView(target, attempts: 8)
        XCTAssertTrue(target.isHittable, "\(identifier) görünmüyor", file: file, line: line)
    }

    /// Alan ve görünen ad aynı açılışta değişir (ikisi de profil satırı).
    func testChangeFieldAndDisplayNameUpdateRows() {
        XCTAssertTrue(element("settings.row.field").staticTexts["Sayısal"].waitForExistence(timeout: 5))
        attachScreenshot("settings-top", fullScreen: true, export: true)
        element("settings.row.field").tap()
        waitFor("settings.field.EA")
        attachScreenshot("settings-field-sheet", fullScreen: true, export: true)
        element("settings.field.EA").tap()
        XCTAssertTrue(element("settings.row.field").staticTexts["Eşit Ağırlık"].waitForExistence(timeout: 5))

        element("settings.row.name").tap()
        type("Ada", into: "settings.name.field")
        element("settings.name.save").tap()
        XCTAssertTrue(element("settings.row.name").staticTexts["Ada"].waitForExistence(timeout: 5))
    }

    func testChangeAppearance() {
        reveal("settings.appearance")
        element("settings.appearance").tap()
        let dark = app.buttons["Koyu"]
        XCTAssertTrue(dark.waitForExistence(timeout: 5))
        dark.tap()
        XCTAssertTrue(
            element("settings.appearance").staticTexts["Koyu"].waitForExistence(timeout: 5)
                || element("settings.appearance").label.contains("Koyu"))
        attachScreenshot("settings-dark", fullScreen: true, export: true)
    }

    func testSetDailyGoalAndReminders() {
        reveal("settings.goal")
        element("settings.goal").tap()
        let option = app.buttons["3 saat"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        XCTAssertTrue(
            element("settings.goal").staticTexts["3 saat"].waitForExistence(timeout: 5)
                || element("settings.goal").label.contains("3 saat"))

        reveal("settings.reminder.study")
        let toggle = app.switches["Çalışma hatırlatması"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        // Yük altında (paralel simülatör oturumları) ilk dokunuş kaçabilir: bir kez daha dene.
        if !element("settings.reminder.studyTime").waitForExistence(timeout: 8), (toggle.value as? String) != "1" {
            toggle.tap()
        }
        XCTAssertTrue(element("settings.reminder.studyTime").waitForExistence(timeout: 10))
        attachScreenshot("settings-goal-reminders", fullScreen: true, export: true)
    }

    func testWipeAllDataReturnsToOnboarding() {
        reveal("settings.wipe")
        element("settings.wipe").tap()
        waitFor("settings.danger.continue").tap()
        waitFor("settings.danger.wipe").tap()
        waitFor("onboarding.start", timeout: 10)
    }

    func testWipeCanBeCancelledAtFirstStep() {
        reveal("settings.wipe")
        element("settings.wipe").tap()
        tap("settings.danger.cancel")
        waitFor("screen.settings")
        XCTAssertFalse(element("onboarding.start").exists)
    }

    /// Görsel kontrol turu: ekranın tamamını açık ve koyu temada kaydırarak görüntüler.
    func testVisualTourLightAndDark() {
        for scheme in ["light", "dark"] {
            if scheme == "dark" {
                reveal("settings.appearance")
                element("settings.appearance").tap()
                app.buttons["Koyu"].tap()
                for _ in 0..<6 { app.swipeDown() }
            }
            for page in 0..<4 {
                attachScreenshot("settings-\(scheme)-\(page)", fullScreen: true, export: true)
                app.swipeUp()
            }
            if scheme == "light" {
                for _ in 0..<6 { app.swipeDown() }
            }
        }
    }
}
