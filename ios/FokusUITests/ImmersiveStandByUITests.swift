import XCTest

/// StandBy tarzı tam ekran: düzenleme modu (uzun basma / "Özelleştir"), kalıcı tercihler, sayfa
/// açma-kapama, müzik sayfası + yerinde açılan köşe çipi + müzik widget'ı (sahte Spotify) ve görsel kontrol ekran görüntüleri.
@MainActor
final class ImmersiveStandByUITests: FocusUITestCase {
    private static let spotifyConnected = ["-FokusUITestSpotify", "connected"]
    private static let spotifyDisconnected = ["-FokusUITestSpotify", "disconnected"]

    // MARK: Düzenleyici + kalıcılık

    /// Uzun bas → düzenleyici; yazı `thin`, renk `matcha`, zemin `aura`; Bitti; yeniden başlatınca korunur.
    func testEditorPersistsClockStyleAccentAndBackdrop() {
        launchFocus(seed: "running", immersivePage: "stopwatch")
        openEditorByLongPress()
        // Sekmeler arası geçiş.
        tap("immersive.editor.tab.clock")
        tap("immersive.editor.clock.thin")
        tap("immersive.editor.tab.color")
        tap("immersive.editor.accent.matcha")
        tap("immersive.editor.tab.backdrop")
        tap("immersive.editor.backdrop.aura")
        // Canlı tercih: seçili döşemeler `isSelected`.
        XCTAssertTrue(waitSelected("immersive.editor.backdrop.aura"))
        tap("immersive.editor.done")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.editor")))
        waitFor("immersive.page.stopwatch")

        // Yeniden başlat: tercihler (App Group defaults) korunur.
        relaunch(extraArguments: ["-FokusUITestKeepImmersivePage", "-FokusUITestFocusSeed", "running"])
        openFocus()
        openEditorByLongPress()
        tap("immersive.editor.tab.clock")
        XCTAssertTrue(waitSelected("immersive.editor.clock.thin"), "Yazı stili korunmadı")
        tap("immersive.editor.tab.color")
        XCTAssertTrue(waitSelected("immersive.editor.accent.matcha"), "Renk korunmadı")
        tap("immersive.editor.tab.backdrop")
        XCTAssertTrue(waitSelected("immersive.editor.backdrop.aura"), "Zemin korunmadı")
        // Sonraki testlere sızmasın: varsayılana dön.
        tap("immersive.editor.reset")
        tap("immersive.editor.done")
    }

    /// "Özelleştir" düğmesi (VoiceOver yolu) düzenleyiciyi açar; saat sayfası kapatılınca göstergede "x / 5" olur ve
    /// kaydırmadan çıkar; düzenleyiciden (uzun basma) dönünce sayfa korunur (kronometreye atlamaz).
    func testCustomizeButtonOpensEditorDisablingClockPageKeepsCurrentPage() {
        launchFocus(seed: "running", immersivePage: "stopwatch")
        XCTAssertTrue(waitForIndicator(suffix: "1 / 6"))
        revealImmersiveControls(expecting: "immersive.customize")
        element("immersive.customize").tap()
        waitFor("immersive.editor")
        // Düzenlemede kontroller ve sayfa kaydırma kapalı; oturum sürer.
        XCTAssertFalse(element("immersive.pause").exists)
        XCTAssertFalse(element("immersive.minimize").exists)
        tap("immersive.editor.tab.pages")
        tap("immersive.editor.page.clock")
        tap("immersive.editor.done")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.editor")))
        waitFor("immersive.clock")
        XCTAssertTrue(waitForIndicator(suffix: "1 / 5"), "Gösterge: \(indicatorValue)")

        swipePage(left: true)
        waitFor("immersive.page.ring")
        XCTAssertFalse(element("immersive.page.clock").exists)
        XCTAssertTrue(indicatorValue.hasSuffix("2 / 5"), "Gösterge: \(indicatorValue)")

        openEditorByLongPress()
        tap("immersive.editor.done")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.editor")))
        waitFor("immersive.page.ring")
    }

    // MARK: Sayaç anlamı

    /// Moladan dönülmüş oturumda büyük sayaç "son devamdan beri"dir; ikincil satır oturum TOPLAMINI söyler.
    func testStopwatchSecondaryLineShowsSessionTotalAfterBreak() {
        launchFocus(seed: "resumed", immersivePage: "stopwatch")
        waitFor("immersive.secondary")
        XCTAssertEqual(element("immersive.secondary").label, "Toplam")
        XCTAssertTrue(
            (element("immersive.secondary").value as? String ?? "").contains("dk"), "Toplam süre yok")
    }

    // MARK: Müzik

    /// Çipe dokunmak AYRI müzik sayfasına GİTMEZ: kart yerinde açılır, kontroller çalışır, başlığa dokununca daralır;
    /// kart açıkken dışarıya dokunmak da kartı kapatır; sayfa hep aynı kalır.
    func testChipExpandsInPlaceWithoutLeavingPageAndCollapsesOnOutsideTap() {
        launchFocus(seed: "running", immersivePage: "stopwatch", extraArguments: Self.spotifyConnected)
        XCTAssertTrue(waitForIndicator(suffix: "1 / 7"), "Gösterge: \(indicatorValue)")
        waitFor("immersive.nowPlayingChip")
        attachScreenshot("music-chip-collapsed-portrait")
        element("immersive.nowPlayingChip").tap()
        waitFor("immersive.nowPlayingChip.expanded")
        // Sayfa değişmedi; müzik sayfasına gidilmedi.
        XCTAssertTrue(element("immersive.page.stopwatch").exists, "Kronometre sayfası kaybolmamalı")
        XCTAssertFalse(element("immersive.page.music").exists, "Çip müzik sayfasına götürmemeli")
        XCTAssertTrue(indicatorValue.hasSuffix("1 / 7"), "Gösterge: \(indicatorValue)")
        waitForStableFrame(of: element("immersive.nowPlayingChip.expanded"))
        attachScreenshot("music-chip-expanded-portrait")

        let playPause = waitFor("immersive.nowPlayingChip.playPause", timeout: 3)
        XCTAssertEqual(playPause.label, "Duraklat")
        XCTAssertGreaterThanOrEqual(playPause.frame.width, 44)
        playPause.tap()
        waitForLabel("immersive.nowPlayingChip.playPause", equals: "Oynat")
        element("immersive.nowPlayingChip.playPause").tap()
        waitForLabel("immersive.nowPlayingChip.playPause", equals: "Duraklat")
        XCTAssertTrue(element("immersive.nowPlayingChip.previous").exists)
        XCTAssertTrue(element("immersive.nowPlayingChip.next").exists)

        // Başlığa dokununca çipe daralır.
        element("immersive.nowPlayingChip.collapse").tap()
        waitFor("immersive.nowPlayingChip")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.nowPlayingChip.expanded")))
        XCTAssertTrue(element("immersive.page.stopwatch").exists)

        // Dışarıya dokunmak da kartı kapatır.
        element("immersive.nowPlayingChip").tap()
        waitFor("immersive.nowPlayingChip.expanded")
        element("immersive.root").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
        XCTAssertTrue(waitForDisappearance(of: element("immersive.nowPlayingChip.expanded")))
        waitFor("immersive.nowPlayingChip")
        XCTAssertTrue(element("immersive.page.stopwatch").exists)
    }

    /// Ayrı müzik sayfası StandBy sayfası olarak kalır (büyük kapak + kontroller); çip kaydırarak ulaşılan müzik
    /// sayfasında gizlidir. Açık temada çip, müzik sayfası ve (iPhone) yatay görüntüler.
    func testDedicatedMusicPageAndMusicScreenshots() {
        defer { XCUIDevice.shared.orientation = .portrait }
        launchFocus(seed: "running", theme: "light", immersivePage: "stopwatch", extraArguments: Self.spotifyConnected)
        waitFor("immersive.nowPlayingChip")
        attachScreenshot("standby-chip-stopwatch-light")
        element("immersive.nowPlayingChip").tap()
        waitFor("immersive.nowPlayingChip.expanded")
        waitForStableFrame(of: element("immersive.nowPlayingChip.expanded"))
        attachScreenshot("standby-chip-expanded-light")
        element("immersive.nowPlayingChip.collapse").tap()
        XCTAssertTrue(waitForDisappearance(of: element("immersive.nowPlayingChip.expanded")))
        // Ayrı müzik sayfası: kaydırarak.
        for _ in 0..<3 { swipePage(left: true) }
        for _ in 0..<3 where !element("immersive.page.music").exists { swipePage(left: true) }
        waitFor("immersive.page.music")
        XCTAssertFalse(element("immersive.nowPlayingChip").exists, "Çip müzik sayfasında gizli olmalı")
        XCTAssertEqual(element("immersive.nowPlaying.title").label, "Odak Müziği — Sakin Piyano")
        XCTAssertEqual(element("immersive.nowPlaying.artist").label, "Fokus Sessions")
        attachScreenshot("standby-music-portrait-light")

        let playPause = element("immersive.nowPlaying.playPause")
        XCTAssertEqual(playPause.label, "Duraklat")
        playPause.tap()
        waitForLabel("immersive.nowPlaying.playPause", equals: "Oynat")
        element("immersive.nowPlaying.playPause").tap()
        waitForLabel("immersive.nowPlaying.playPause", equals: "Duraklat")

        if !isPad {
            rotate(to: .landscapeLeft)
            attachScreenshot("standby-music-landscape-light")
        }
    }

    // MARK: Müzik widget'ı (iki bölgeli düzen)

    /// Saat sayfasında (varsayılan widget) müzik içeriğin üstüne binmez: dikeyde widget saatin ALTINDA, yatayda sağ
    /// sütunda; kontroller çalışır ve çip çıkmaz. Sonra düzenleyiciden sayfa başına widget: halka sayfasında aç → iki
    /// bölge; saatte kapat → widget gider, çip gelir.
    func testClockPageMusicWidgetLayoutAndPerPageToggle() {
        defer { XCUIDevice.shared.orientation = .portrait }
        launchFocus(seed: "running", theme: "dark", immersivePage: "clock", extraArguments: Self.spotifyConnected)
        waitFor("immersive.page.clock")
        waitFor("immersive.musicWidget")
        XCTAssertFalse(element("immersive.nowPlayingChip").exists, "Widget varken köşe çipi çıkmamalı")
        waitForStableFrame(of: element("immersive.musicWidget"))
        attachScreenshot("music-widget-clock-portrait-dark")

        let clock = element("immersive.clock").frame
        let widget = element("immersive.musicWidget").frame
        XCTAssertFalse(clock.intersects(widget), "Odak sayacı müzik widget'ıyla çakışıyor: \(clock) / \(widget)")
        XCTAssertLessThanOrEqual(clock.maxY, widget.minY + 1, "Dikeyde widget altta olmalı")
        let screen = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(widget.maxY, screen.maxY - 8, "Widget güvenli alanın içinde kalmalı")

        let playPause = element("immersive.musicWidget.playPause")
        XCTAssertGreaterThanOrEqual(playPause.frame.width, 44)
        XCTAssertGreaterThanOrEqual(playPause.frame.height, 44)
        XCTAssertEqual(playPause.label, "Duraklat")
        playPause.tap()
        waitForLabel("immersive.musicWidget.playPause", equals: "Oynat")
        element("immersive.musicWidget.playPause").tap()
        waitForLabel("immersive.musicWidget.playPause", equals: "Duraklat")

        // Yatay iPhone / iPad: sol = saat + odak süresi, sağ = müzik kontrolleri; çakışma yok, sütunlar yan yana.
        rotate(to: isPad ? .landscapeRight : .landscapeLeft)
        waitFor("immersive.musicWidget")
        waitForStableFrame(of: element("immersive.musicWidget"))
        attachScreenshot("music-widget-clock-landscape-dark")
        let landscapeClock = element("immersive.clock").frame
        let landscapeWidget = element("immersive.musicWidget").frame
        XCTAssertFalse(landscapeClock.intersects(landscapeWidget), "Çakışma: \(landscapeClock) / \(landscapeWidget)")
        XCTAssertLessThanOrEqual(landscapeClock.maxX, landscapeWidget.minX + 1, "Yatayda widget sağ sütunda olmalı")
        XCTAssertTrue(element("immersive.secondary").exists)
        XCTAssertFalse(element("immersive.secondary").frame.intersects(landscapeWidget))
        for id in ["previous", "playPause", "next"] {
            let button = element("immersive.musicWidget.\(id)").frame
            XCTAssertGreaterThanOrEqual(button.width, 44, id)
            XCTAssertGreaterThanOrEqual(button.height, 44, id)
        }
        element("immersive.musicWidget.playPause").tap()
        waitForLabel("immersive.musicWidget.playPause", equals: "Oynat")
        rotate(to: .portrait)

        // Sayfa başına widget: halka sayfasında kapalı (çip var) → düzenleyiciden aç; saatte kapat.
        swipePage(left: true)
        waitFor("immersive.page.ring")
        XCTAssertFalse(element("immersive.musicWidget").exists)
        waitFor("immersive.nowPlayingChip")
        openEditorByLongPress()
        tap("immersive.editor.tab.pages")
        tap("immersive.editor.musicWidget.ring")
        waitForValue("immersive.editor.musicWidget.ring", equals: "Açık")
        tap("immersive.editor.musicWidget.clock")
        waitForValue("immersive.editor.musicWidget.clock", equals: "Kapalı")
        tap("immersive.editor.done")
        XCTAssertTrue(waitForDisappearance(of: element("immersive.editor")))
        waitFor("immersive.musicWidget")
        XCTAssertFalse(element("immersive.nowPlayingChip").exists, "Halka sayfasında widget varken çip çıkmamalı")
        attachScreenshot("music-widget-ring-portrait-dark")
        XCTAssertFalse(element("immersive.todayTotal").frame.intersects(element("immersive.musicWidget").frame))
        // Sonraki testlere sızmasın.
        openEditorByLongPress()
        tap("immersive.editor.reset")
        tap("immersive.editor.done")
    }

    /// Spotify bağlı değilken müzik sayfası, çip ve saat sayfasındaki widget bölgesi YOK (tek bölgeli düzen korunur).
    func testNoMusicPageChipOrWidgetWhenSpotifyDisconnected() {
        launchFocus(seed: "running", immersivePage: "stopwatch", extraArguments: Self.spotifyDisconnected)
        XCTAssertTrue(waitForIndicator(suffix: "1 / 6"), "Gösterge: \(indicatorValue)")
        XCTAssertFalse(element("immersive.nowPlayingChip").exists)
        XCTAssertFalse(element("immersive.page.music").exists)

        swipePage(left: true)
        waitFor("immersive.page.clock")
        XCTAssertFalse(element("immersive.musicWidget").exists)
        XCTAssertFalse(element("immersive.nowPlayingChip").exists)
        waitFor("immersive.clock")
    }

    /// Ses sayfasında içerik sayfa göstergesinin altına kaymaz: en alta kaydırınca "Bağlan" göstergenin üstünde.
    func testSoundPageContentStaysAbovePageIndicator() {
        launchFocus(seed: "running", immersivePage: "sound", extraArguments: Self.spotifyDisconnected)
        waitFor("immersive.page.sound")
        let connect = waitFor("music.spotify.connect")
        let root = element("immersive.root")
        for _ in 0..<3 {
            root.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                .press(forDuration: 0.05, thenDragTo: root.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)))
        }
        waitForStableFrame(of: connect)
        attachScreenshot("sound-page-scrolled-portrait")
        XCTAssertTrue(connect.exists)
        XCTAssertLessThanOrEqual(
            connect.frame.maxY, pageIndicator.frame.minY, "Bağlan düğmesi sayfa göstergesiyle çakışıyor")
    }

    // MARK: Ekran görüntüleri

    /// Düzenleyicinin her sekmesi (koyu) + birkaçı açık temada.
    func testEditorScreenshots() {
        for theme in ["dark", "light"] {
            launchFocus(seed: "running", theme: theme, immersivePage: "clock")
            openEditorByLongPress()
            for tab in theme == "dark" ? ["pages", "clock", "color", "backdrop"] : ["pages", "clock"] {
                tap("immersive.editor.tab.\(tab)")
                waitFor("immersive.editor.tab.\(tab)")
                attachScreenshot("standby-editor-\(tab)-\(theme)")
            }
            app.terminate()
        }
    }

    /// Gece kırmızısı (zorla açık): kronometre ve gece sayfası; açık temada kronometre.
    func testNightRedScreenshots() {
        launchFocus(
            seed: "running", theme: "dark", immersivePage: "stopwatch",
            extraArguments: ["-FokusUITestStandBy", #"{"nightMode":"on"}"#])
        waitFor("immersive.page.stopwatch")
        attachScreenshot("standby-night-red-stopwatch-dark")
        revealImmersiveControls(expecting: "immersive.pause")
        attachScreenshot("standby-night-red-controls-dark")
        app.terminate()

        launchFocus(
            seed: "running", theme: "dark", immersivePage: "night",
            extraArguments: ["-FokusUITestStandBy", #"{"nightMode":"on"}"#])
        waitFor("immersive.page.night")
        attachScreenshot("standby-night-red-night-dark")
        app.terminate()

        launchFocus(
            seed: "running", theme: "light", immersivePage: "stopwatch",
            extraArguments: ["-FokusUITestStandBy", #"{"clockStyle":"thin","backdrop":"aura","tintedDigits":true}"#])
        waitFor("immersive.page.stopwatch")
        attachScreenshot("standby-thin-aura-stopwatch-light")
    }

    // MARK: Yardımcılar

    private func openEditorByLongPress() {
        let root = element("immersive.root")
        XCTAssertTrue(root.waitForExistence(timeout: 8), "immersive.root yok")
        // Sayfa kökü pencereden geniş olabilir (sayfalayıcı): çerçeve oturana dek bekle, pencereyle kıyaslama.
        waitForStableFrame(of: root)
        root.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 1.2)
        waitFor("immersive.editor")
    }

    private func waitSelected(_ identifier: String, timeout: TimeInterval = 5) -> Bool {
        let target = element(identifier)
        guard target.waitForExistence(timeout: timeout) else { return false }
        return waitUntil(timeout: timeout) { target.isSelected }
    }
}
