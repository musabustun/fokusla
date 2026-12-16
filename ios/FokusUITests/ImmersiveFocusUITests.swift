import XCTest

/// Odak tam ekran (StandBy benzeri) görünümü: açılış, sayfalar, kontroller, küçült/yeniden aç, bitir,
/// uzun mola uyarısı ve görsel kontrol matrisi.
@MainActor
final class ImmersiveFocusUITests: FocusUITestCase {
    /// Varsayılan görünür sayfalar (müzik bağlı değilken): `StandByPreferences.defaultPages` eksi `music`.
    private static let pages = ["stopwatch", "clock", "ring", "summary", "night", "sound"]

    // MARK: Akış

    /// Başlat → tam ekran → mola → devam → küçült → "Tam ekran" → yeniden aç → bitir → özet.
    /// Sonra küçültülmüş durumun yeni oturumda sıfırlandığı: yeni oturum → küçült → bitir → yine tam ekran açar.
    func testImmersiveFlowStartPauseResumeMinimizeReopenFinish() {
        launchFocus(immersivePage: "stopwatch")
        tap("focus.start")
        waitFor("immersive.root")
        waitFor("immersive.page.stopwatch")
        XCTAssertEqual(element("immersive.phase").label.lowercased(), "odak")
        // Kronometre gerçek zamanda akar: 00:00'dan çıkmasını beklemek zorunlu.
        XCTAssertTrue(
            waitUntil(timeout: 6) { element("immersive.clock").value as? String != "00:00" }, "Kronometre ilerlemedi")
        attachScreenshot("immersive-running")

        tapImmersive("immersive.pause")
        waitFor("immersive.resume")
        XCTAssertEqual(element("immersive.phase").label.lowercased(), "mola")
        attachScreenshot("immersive-break")

        tapImmersive("immersive.resume")
        waitFor("immersive.pause")
        XCTAssertEqual(element("immersive.phase").label.lowercased(), "odak")

        minimizeImmersive()
        XCTAssertEqual(phase.lowercased(), "odak", "Küçültünce oturum sürmeli")
        tap("focus.immersive.open")
        waitFor("immersive.root")

        tapImmersive("immersive.finish")
        waitFor("focus.summary")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.root")))
        XCTAssertTrue(element("focus.summary.focus").exists)
        attachScreenshot("immersive-summary-sheet")
        tap("focus.summary.done")
        waitFor("focus.start")
        XCTAssertEqual(phase.lowercased(), "hazır")
        XCTAssertFalse(element("focus.immersive.open").exists)

        // Küçültülmüş durum yeni oturumda sıfırlanır: yeni oturum yine tam ekran açar.
        tap("focus.start")
        waitFor("immersive.root")
        minimizeImmersive()
        tap("focus.finish")
        waitFor("focus.summary")
        tap("focus.summary.done")
        tap("focus.start")
        waitFor("immersive.root")
    }

    // MARK: Sayfalar

    /// Tüm sayfaları gezer; halka ve gece sayfalarının içeriğini sınar; son sayfa yeniden başlatınca hatırlanır.
    func testSwipesThroughAllPagesAndRemembersLastPage() {
        launchFocus(seed: "running", immersivePage: "stopwatch", extraArguments: ["-FokusUITestKeepImmersivePage"])
        waitFor("immersive.root")
        for (index, page) in Self.pages.enumerated() {
            waitFor("immersive.page.\(page)")
            XCTAssertTrue(
                indicatorValue.hasSuffix("\(index + 1) / \(Self.pages.count)"), "Gösterge: \(indicatorValue)")
            switch page {
            case "summary":
                // Tohumdaki açık oturum 20 dk önce başladı: gece yarısından sonraki ilk 20 dk'da "bugün" sayılmaz.
                let startedToday = Calendar.current.isDateInToday(Date().addingTimeInterval(-20 * 60))
                waitForValue("immersive.summary.count", equals: startedToday ? "1" : "0")
                if startedToday {
                    XCTAssertTrue(waitUntil { (element("immersive.summary.today").value as? String ?? "").contains("dk") })
                }
            case "ring":
                waitFor("immersive.todayTotal")
                if Calendar.current.isDateInToday(Date().addingTimeInterval(-20 * 60)) {
                    XCTAssertTrue(waitUntil { (element("immersive.todayTotal").value as? String ?? "").contains("dk") })
                }
                XCTAssertNotEqual(element("immersive.clock").value as? String, "00:00")
            case "night":
                // Gece sayfasında ek öğe yok: bugünkü toplam/özet satırları ve (dokunulmadıkça) kontroller görünmez.
                XCTAssertTrue(element("immersive.clock").exists)
                XCTAssertNotEqual(element("immersive.clock").value as? String, "00:00")
                XCTAssertFalse(element("immersive.todayTotal").exists)
                XCTAssertFalse(element("immersive.summary.today").exists)
                XCTAssertFalse(element("immersive.pause").exists)
            default:
                break
            }
            if index < Self.pages.count - 1 { swipePage(left: true) }
        }
        // Son sayfada (ses): yatay kaydırma geri döner (uçta ilk kaydırma kaçabilir: bir kez daha dene).
        swipePage(left: false)
        if !element("immersive.page.night").waitForExistence(timeout: 2) { swipePage(left: false) }
        waitFor("immersive.page.night")
        // Gece sayfasında dokununca kontroller belirir.
        revealImmersiveControls(expecting: "immersive.pause")
        attachScreenshot("immersive-night-controls")
        swipePage(left: true)
        waitFor("immersive.page.sound")
        attachScreenshot("immersive-page-sound")

        // Yeniden başlatınca son seçilen sayfa (argüman olmadan) hatırlanır.
        relaunch(extraArguments: ["-FokusUITestKeepImmersivePage", "-FokusUITestFocusSeed", "running"])
        openFocus()
        waitFor("immersive.page.sound")
        // Sonraki testlere sızmasın: başa dön.
        for _ in 0..<(Self.pages.count - 1) { swipePage(left: false) }
        waitFor("immersive.page.stopwatch")
    }

    // MARK: Uzun mola

    func testLongBreakAlertIsShownFullScreenOnEveryPage() {
        launchFocus(seed: "longbreak", immersivePage: "stopwatch")
        waitFor("immersive.root")
        for (index, page) in ["stopwatch", "clock", "ring", "summary", "night"].enumerated() {
            if index > 0 { swipePage(left: true) }
            waitFor("immersive.page.\(page)")
            waitFor("immersive.longBreak")
            XCTAssertTrue(app.staticTexts["Molan uzadı"].exists)
            // Uzun molada kontroller kaybolmaz: dokunmadan "Devam et" erişilebilir.
            waitFor("immersive.resume")
        }
        attachScreenshot("immersive-long-break")
        tap("immersive.resume")
        waitFor("immersive.pause")
        XCTAssertFalse(element("immersive.longBreak").exists)
    }

    // MARK: Yön

    func testPhoneRotatesToLandscapeOnlyInImmersive() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "Yön kilidi yalnızca iPhone")
        defer { XCUIDevice.shared.orientation = .portrait }
        launchFocus(immersivePage: "stopwatch")
        tap("focus.start")
        waitFor("immersive.root")
        rotate(to: .landscapeLeft)
        attachScreenshot("immersive-landscape")

        // Küçültünce uygulama yeniden dikeye döner.
        XCUIDevice.shared.orientation = .portrait
        minimizeImmersive()
        XCTAssertTrue(
            waitUntil(timeout: 6) {
                let frame = app.windows.firstMatch.frame
                return frame.height > frame.width
            }, "Küçültünce dikeye dönmedi")
    }

    // MARK: Görsel kontrol matrisi

    /// 6 sayfa × (dikey, yatay) × (koyu, açık) ekran görüntüsü. Her tema için YALNIZCA iki açılış ve bir döndürme turu:
    /// kronometre sayfası (kontroller dahil) ve kalan sayfalar kaydırılarak gezilir (eskiden her sayfa ayrı açılıştı).
    /// iPad'de yalnızca iki sayfa (kronometre, saat) yatayda, iki temada alınır.
    func testScreenshotMatrix() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        for theme in ["dark", "light"] {
            // 1) Kronometre: dikey, yatay, sonra kontroller görünürken yatay ve dikey.
            launchFocus(seed: "running", theme: theme, immersivePage: "stopwatch")
            waitFor("immersive.page.stopwatch")
            waitForImmersivePresented()
            if !isPad { attachScreenshot("matrix-stopwatch-portrait-\(theme)") }
            rotate(to: .landscapeLeft)
            attachScreenshot("matrix-stopwatch-landscape-\(theme)")
            revealImmersiveControls(expecting: "immersive.pause")
            attachScreenshot("matrix-stopwatch-landscape-\(theme)-controls")
            if !isPad {
                rotate(to: .portrait)
                attachScreenshot("matrix-stopwatch-portrait-\(theme)-controls")
            }
            XCUIDevice.shared.orientation = .portrait
            app.terminate()

            // 2) Kalan sayfalar: dikeyde ileri, yatayda geri kaydırarak.
            let rest = isPad ? ["clock"] : Array(Self.pages.dropFirst())
            launchFocus(seed: "running", theme: theme, immersivePage: rest[0])
            if !isPad {
                for (index, page) in rest.enumerated() {
                    waitFor("immersive.page.\(page)")
                    attachScreenshot("matrix-\(page)-portrait-\(theme)")
                    if index < rest.count - 1 { swipePage(left: true) }
                }
            }
            rotate(to: .landscapeLeft)
            for (index, page) in rest.reversed().enumerated() {
                waitFor("immersive.page.\(page)")
                attachScreenshot("matrix-\(page)-landscape-\(theme)")
                if index < rest.count - 1 { swipePage(left: false) }
            }
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
    }
}
