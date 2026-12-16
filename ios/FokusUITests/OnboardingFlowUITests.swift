import XCTest

/// Karşılama akışını UI'dan geçen TEK test sınıfı (diğer tüm testler `launch()` ile karşılamayı atlar).
@MainActor
final class OnboardingFlowUITests: FokusUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch(onboarded: false)
    }

    private func goToAccountStep() {
        tap("onboarding.start")
        tap("onboarding.field.SAY")
        tap("onboarding.continue")
        // Temanı seç: varsayılan palet (Kahve) seçili gelir; Devam.
        waitFor("palette.coffee")
        tap("onboarding.continue")
    }

    func testOnboardingThenShell() {
        goToAccountStep()
        tap("onboarding.skip")
        waitFor("screen.today", timeout: 10)
        attachScreenshot("shell-today")

        let sidebar = element("sidebar")
        if sidebar.waitForExistence(timeout: 3) {
            for label in ["Bugün", "Odak", "Analiz", "Kitaplar", "Görevler", "Sosyal", "Ayarlar"] {
                XCTAssertTrue(
                    sidebar.staticTexts[label].exists || sidebar.buttons[label].exists,
                    "Kenar çubuğunda \(label) yok"
                )
            }
        } else {
            for label in ["Bugün", "Odak", "Analiz", "Görevler", "Ayarlar"] {
                XCTAssertTrue(app.tabBars.buttons[label].exists, "Tab bar'da \(label) yok")
            }
            XCTAssertFalse(app.tabBars.buttons["Kitaplar"].exists)
            tap("today.shortcut.books")
            waitFor("screen.books")
        }
    }

    func testContinueDisabledUntilFieldChosen() {
        tap("onboarding.start")
        waitFor("onboarding.continue")
        XCTAssertFalse(element("onboarding.continue").isEnabled)
        tap("onboarding.field.EA")
        XCTAssertTrue(element("onboarding.continue").isEnabled)
    }

    /// Tema adımı + son adım (Apple ile Giriş düğmesi, "Şimdilik atla") aynı akışta sınanır.
    func testThemeStepListsAllPalettesAndSelectsThenAccountStep() {
        tap("onboarding.start")
        tap("onboarding.field.SAY")
        tap("onboarding.continue")
        for palette in ["coffee", "mono", "strawberry", "matcha", "blueberry", "lemonade"] {
            waitFor("palette.\(palette)")
        }
        tap("palette.matcha")
        XCTAssertTrue(element("palette.matcha").isSelected)
        XCTAssertFalse(element("palette.coffee").isSelected)

        tap("onboarding.continue")
        waitFor("onboarding.signInWithApple")
        XCTAssertTrue(element("onboarding.skip").exists)
    }
}
