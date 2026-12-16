import XCTest

/// Odak testlerinin ortak tabanı (açılış + Odak sekmesi, tam ekran yardımcıları). Tam ekran testleri de kullanır.
@MainActor
class FocusUITestCase: FokusUITestCase {
    // MARK: Başlatma

    /// Uygulamayı karşılamasız açar ve Odak sekmesine geçer.
    /// - Parameters:
    ///   - seed: `-FokusUITestFocusSeed` (`running|longbreak|resumed|history`).
    ///   - immersivePage: tam ekranın açılacağı sayfa (`stopwatch|ring|night|summary|sound|clock|music`).
    ///   - extraArguments: ek başlatma argümanları.
    func launchFocus(
        seed: String? = nil, theme: String? = nil, immersivePage: String? = nil, extraArguments: [String] = []
    ) {
        var arguments: [String] = []
        if let seed { arguments += ["-FokusUITestFocusSeed", seed] }
        if let immersivePage { arguments += ["-FokusUITestImmersivePage", immersivePage] }
        launch(theme: theme, extraArguments: arguments + extraArguments)
        openFocus()
    }

    /// Odak sekmesine geçer. Açık oturumlu tohumda (running/longbreak) tam ekran kapağı hemen açılır; ikisinden biri yeter.
    func openFocus() {
        selectTab("Odak")
        let opened = waitUntil(timeout: 10) { element("screen.focus").exists || element("immersive.root").exists }
        XCTAssertTrue(opened, "Odak ekranı açılmadı")
    }

    var phase: String { element("focus.phase").label }

    // MARK: Tam ekran yardımcıları

    var pageIndicator: XCUIElement { element("immersive.pageIndicator") }
    var indicatorValue: String { pageIndicator.exists ? (pageIndicator.value as? String ?? "") : "" }

    /// Tam ekranda kontrolleri gösterir (dokununca belirir; UI testinde kendiliğinden kaybolmaz).
    func revealImmersiveControls(expecting identifier: String = "immersive.minimize") {
        let root = element("immersive.root")
        XCTAssertTrue(root.waitForExistence(timeout: 8), "immersive.root yok")
        waitForImmersivePresented()
        if element(identifier).exists { return }
        root.tap()
        XCTAssertTrue(element(identifier).waitForExistence(timeout: 5), "\(identifier) görünmedi")
    }

    func tapImmersive(_ identifier: String) {
        revealImmersiveControls(expecting: identifier)
        element(identifier).tap()
    }

    /// Tam ekran kapağının sunum geçişi bitene dek bekler: kök pencereyi tam kaplar ve çerçevesi iki ardışık
    /// ölçümde aynıdır. Geçiş sürerken UIKit dokunuşları yok sayar; uygulama saniyelik `TimelineView`
    /// yüzünden hiç "boşta" olmadığından XCUITest'in kendi beklemesi geçişi kapsamaz ve yüklü simülatörde
    /// dokunuş (Küçült, kontrolleri gösterme) kaybolurdu.
    func waitForImmersivePresented(timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) {
        let root = element("immersive.root")
        let window = app.windows.firstMatch
        var previous: CGRect?
        let settled = waitUntil(timeout: timeout, interval: 0.1) {
            guard root.exists else { return false }
            let frame = root.frame
            let covers = abs(frame.minY - window.frame.minY) < 1 && abs(frame.height - window.frame.height) < 1
            defer { previous = frame }
            return covers && frame == previous
        }
        if !settled {
            XCTFail("Tam ekran sunumu oturmadı (kök: \(root.frame), pencere: \(window.frame))", file: file, line: line)
        }
    }

    /// Küçült → normal Odak ekranı.
    func minimizeImmersive() {
        tapImmersive("immersive.minimize")
        XCTAssertTrue(element("screen.focus").waitForExistence(timeout: 8), "Normal Odak ekranına dönülmedi")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.root")), "Tam ekran kapanmadı")
    }

    /// Yatay/dikey döndürür ve pencere ölçüleri yön ile eşleşip tam ekran yerleşimi oturana dek bekler.
    func rotate(to orientation: UIDeviceOrientation, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.orientation = orientation
        let wantsLandscape = orientation.isLandscape
        let window = app.windows.firstMatch
        let rotated = waitUntil(timeout: 8) {
            let frame = window.frame
            return wantsLandscape ? frame.width > frame.height : frame.height > frame.width
        }
        XCTAssertTrue(rotated, "Pencere \(orientation.rawValue) yönüne dönmedi", file: file, line: line)
        waitForStableFrame(of: element("immersive.root"))
    }

    /// Sayfayı yatay kaydırır (`left`: sonraki sayfa). Sayfa göstergesi değişene dek bekler; uçta sayfa değişmezse
    /// süre dolar ve çağıran kendi doğrulamasını yapar.
    func swipePage(left: Bool) {
        // Sunum geçişi sürerken kaydırma yok sayılır (açılıştan hemen sonraki ilk kaydırma kayboluyordu).
        waitForImmersivePresented()
        // Orta yükseklikten kaydır: kenar hareketlerine (geri/ana ekran) takılmaz.
        let root = element("immersive.root")
        let start = root.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.85 : 0.15, dy: 0.4))
        let end = root.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.15 : 0.85, dy: 0.4))
        let before = indicatorValue
        start.press(forDuration: 0.05, thenDragTo: end)
        waitUntil(timeout: 4) { indicatorValue != before }
    }

    func waitForIndicator(suffix: String, timeout: TimeInterval = 20) -> Bool {
        waitUntil(timeout: timeout) { pageIndicator.exists && indicatorValue.hasSuffix(suffix) }
    }
}

/// Odak modülü duman testleri: başlat → mola → devam → bitir, uzun mola uyarısı, geçmiş/istatistik.
/// Başlatınca tam ekran açılır; normal ekran davranışı önce "Küçült" ile sınanır (tam ekran akışları
/// `ImmersiveFocusUITests`'te).
@MainActor
final class FocusFlowUITests: FocusUITestCase {

    func testStartPauseResumeFinish() {
        launchFocus()
        XCTAssertEqual(phase.lowercased(), "hazır")
        XCTAssertEqual(element("focus.clock").value as? String, "00:00")
        XCTAssertTrue(app.staticTexts["Henüz tamamlanmış oturum yok"].exists)

        tap("focus.start")
        // Yeni oturum her zaman tam ekran açar; normal ekran davranışı için küçült.
        waitFor("immersive.root")
        minimizeImmersive()
        waitFor("focus.pause")
        XCTAssertFalse(element("focus.start").exists)
        waitFor("focus.immersive.open")
        XCTAssertEqual(phase.lowercased(), "odak")
        // Kronometre gerçek zamanda akar (saniyede bir): 00:00'dan çıkmasını beklemek zorunlu, koşul sağlanınca devam.
        XCTAssertTrue(waitUntil(timeout: 6) { element("focus.clock").value as? String != "00:00" }, "Kronometre ilerlemedi")
        attachScreenshot("focus-running")

        tap("focus.pause")
        waitFor("focus.resume")
        XCTAssertEqual(phase.lowercased(), "mola")
        waitFor("focus.sessionTotal")
        attachScreenshot("focus-break")

        tap("focus.resume")
        waitFor("focus.pause")
        XCTAssertEqual(phase.lowercased(), "odak")

        tap("focus.finish")
        waitFor("focus.summary")
        XCTAssertTrue(element("focus.summary.focus").exists)
        attachScreenshot("focus-summary")
        tap("focus.summary.done")
        waitFor("focus.start")
        XCTAssertEqual(phase.lowercased(), "hazır")
        XCTAssertEqual(element("focus.history.row").exists, true)
    }

    func testLongBreakAlertOffersResumeAndFinish() {
        launchFocus(seed: "longbreak")
        // Açık oturumlu açılış tam ekran açar (uzun mola uyarısı orada da görünür); normal ekrana küçült.
        waitFor("immersive.root")
        waitFor("immersive.longBreak")
        minimizeImmersive()
        waitFor("focus.longBreak")
        XCTAssertTrue(app.staticTexts["Molan uzadı"].exists)
        XCTAssertEqual(phase.lowercased(), "mola")
        attachScreenshot("focus-long-break")

        tap("focus.resume")
        waitFor("focus.pause")
        XCTAssertFalse(element("focus.longBreak").exists)
        XCTAssertEqual(phase.lowercased(), "odak")
    }

    /// Geçmiş/istatistik (koyu tema, geçmiş tohumu) + aynı açılışta başlat → tam ekran → küçült görünümü;
    /// ardından açık temada aynı ekranlar.
    func testHistoryStatsAndThemeScreenshots() {
        for theme in ["dark", "light"] {
            launchFocus(seed: "history", theme: theme)
            waitFor("focus.averageFocus")
            waitFor("focus.averageBreak")
            waitFor("focus.weekChart")
            waitFor("focus.history.row")
            XCTAssertNotEqual(element("focus.averageFocus").value as? String, "0 sn")
            XCTAssertEqual(element("focus.averageBreak").value as? String, "8 dk")
            attachScreenshot("focus-idle-\(theme)")
            tap("focus.start")
            waitFor("immersive.root")
            waitForImmersivePresented()
            attachScreenshot("focus-immersive-\(theme)")
            minimizeImmersive()
            waitFor("focus.pause")
            attachScreenshot("focus-running-\(theme)")
            app.terminate()
        }
    }

    /// iPad: yatayda kronometre ile istatistik yan yana, dikeyde (dar detay sütunu) alt alta.
    func testIPadLayoutAdaptsToOrientation() throws {
        try XCTSkipUnless(isPad, "Yalnızca iPad")
        defer { XCUIDevice.shared.orientation = .portrait }
        launchFocus(seed: "history", theme: "dark")
        waitFor("focus.start")
        XCUIDevice.shared.orientation = .landscapeLeft
        waitFor("focus.averageFocus")
        XCTAssertTrue(waitUntil {
            element("focus.averageFocus").frame.minX > element("focus.clock").frame.maxX
        }, "Yatayda istatistik kronometrenin yanında olmalı")
        attachScreenshot("focus-ipad-landscape")

        XCUIDevice.shared.orientation = .portrait
        waitFor("focus.start")
        XCTAssertTrue(waitUntil(timeout: 5) {
            element("focus.averageFocus").frame.minY > element("focus.start").frame.maxY
        }, "Dikeyde istatistik kronometrenin altında olmalı")
        attachScreenshot("focus-ipad-portrait")
    }
}
