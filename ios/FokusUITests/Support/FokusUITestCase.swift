import XCTest

/// Tüm UI testlerinin ortak tabanı: hızlı başlatma (karşılama atlanır, animasyonlar kapalı), öğe bulma,
/// koşul beklemeleri ve gezinme yardımcıları.
///
/// - Varsayılan `launch()` karşılama akışını UI'dan GEÇMEZ (`-FokusUITestOnboarded`, uygulamada DEBUG). Karşılama
///   akışının kendisini yalnızca `OnboardingFlowUITests` dokunarak sınar (`launch(onboarded: false)`).
/// - `Thread.sleep` yerine koşul beklemesi kullan (`waitUntil`, `waitFor`, `waitForDisappearance`, `waitForLabel`).
@MainActor
class FokusUITestCase: XCTestCase {
    var app: XCUIApplication!

    /// iPad mi (kenar çubuğu düzeni)? Aygıt ailesinden okunur; ilk açılıştan önce de güvenilirdir.
    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Başlatma

    /// Uygulamayı başlatır; `onboarded` ise `screen.today`, değilse `onboarding.start` görünene dek bekler.
    /// - Parameters:
    ///   - onboarded: karşılama atlanır, profil hazırdır.
    ///   - field: YKS alanı (`SAY|EA|SOZ|DIL`); yalnızca `onboarded` iken geçerli, varsayılan SAY.
    ///   - theme: `-fokus.theme` (`light|dark`).
    ///   - animations: `true` ise UIKit animasyonları açık kalır (varsayılan: kapalı, testler hızlanır).
    ///   - extraArguments: ek başlatma argümanları (tohumlar, sahte servisler).
    func launch(
        onboarded: Bool = true, field: String? = nil, theme: String? = nil, animations: Bool = false,
        extraArguments: [String] = [], file: StaticString = #filePath, line: UInt = #line
    ) {
        app = XCUIApplication()
        var arguments = ["-FokusUITestMode"]
        if !animations { arguments.append("-FokusUITestDisableAnimations") }
        if onboarded { arguments.append("-FokusUITestOnboarded") }
        if onboarded, let field { arguments += ["-FokusUITestField", field] }
        if let theme { arguments += ["-fokus.theme", theme] }
        app.launchArguments = arguments + extraArguments
        app.launch()
        // Açık oturumlu tohumlarda tam ekran kapağı Bugün'ün önüne geçmiş olabilir; ikisinden biri yeter.
        let isReady = waitUntil(timeout: 15) {
            onboarded
                ? element("screen.today").exists || element("immersive.root").exists
                : element("onboarding.start").exists
        }
        XCTAssertTrue(isReady, "Uygulama açılmadı", file: file, line: line)
    }

    /// Çalışan uygulamayı kapatıp aynı argümanlarla (ör. yeniden başlatmada kalıcılığı sınamak için) başlatır.
    func relaunch(
        extraArguments: [String], onboarded: Bool = true, file: StaticString = #filePath, line: UInt = #line
    ) {
        app.terminate()
        launch(onboarded: onboarded, extraArguments: extraArguments, file: file, line: line)
    }

    /// Karşılamayı UI'dan geçer (`launch(onboarded: false)` sonrası): başla → SAY → devam → devam → atla.
    func completeOnboardingViaUI() {
        tap("onboarding.start")
        tap("onboarding.field.SAY")
        tap("onboarding.continue")
        waitFor("palette.coffee")
        tap("onboarding.continue")
        tap("onboarding.skip")
        waitFor("screen.today", timeout: 10)
    }

    // MARK: Öğeler

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Kimliği `prefix` ile başlayan ilk öğe (ör. `book.row`, `social.friend.`).
    func first(prefix: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
    }

    // MARK: Beklemeler

    /// Koşul doğru olana dek yoklar (varsayılan 0,1 sn aralık); doğru olursa `true`, süre dolarsa son bir okumadan sonra sonucu döner.
    @discardableResult
    func waitUntil(timeout: TimeInterval = 5, interval: TimeInterval = 0.1, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(interval))
        } while Date() < deadline
        return condition()
    }

    @discardableResult
    func waitFor(
        _ identifier: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "\(identifier) yok", file: file, line: line)
        return target
    }

    @discardableResult
    func waitForDisappearance(of target: XCUIElement, timeout: TimeInterval = 8) -> Bool {
        target.waitForNonExistence(timeout: timeout)
    }

    func waitForAbsence(
        _ identifier: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            element(identifier).waitForNonExistence(timeout: timeout), "\(identifier) hâlâ var", file: file, line: line)
    }

    /// Etiketi yoklayarak bekler. `XCTNSPredicateExpectation` yüklü simülatörde, değer çoktan doğruyken bile
    /// zaman aşımı verebildiği için karar her zaman tamamlanmış bir okumaya dayanır.
    @discardableResult
    func waitForLabel(
        _ identifier: String, equals expected: String, timeout: TimeInterval = 5,
        file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        let target = element(identifier)
        let matched = waitUntil(timeout: timeout) { target.exists && target.label == expected }
        XCTAssertTrue(
            matched, "\(identifier): beklenen '\(expected)', bulunan '\(target.exists ? target.label : "yok")'",
            file: file, line: line)
        return matched
    }

    /// `value` metni `expected` olana dek bekler.
    @discardableResult
    func waitForValue(
        _ identifier: String, equals expected: String, timeout: TimeInterval = 5,
        file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        let target = element(identifier)
        let matched = waitUntil(timeout: timeout) { target.exists && (target.value as? String) == expected }
        XCTAssertTrue(
            matched, "\(identifier): beklenen değer '\(expected)', bulunan '\((target.value as? String) ?? "yok")'",
            file: file, line: line)
        return matched
    }

    /// Öğenin çerçevesi iki ardışık okumada aynı olana dek bekler (geçiş/döndürme bitti).
    func waitForStableFrame(of target: XCUIElement, timeout: TimeInterval = 5) {
        var previous: CGRect?
        waitUntil(timeout: timeout, interval: 0.15) {
            guard target.exists else { return false }
            defer { previous = target.frame }
            return target.frame == previous
        }
    }

    // MARK: Etkileşim

    /// Öğeyi bekler, dokunulabilir değilse (listede aşağıda) en çok 6 kez yukarı kaydırır, sonra dokunur.
    func tap(
        _ identifier: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line
    ) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "\(identifier) yok", file: file, line: line)
        scrollIntoView(target)
        target.tap()
    }

    /// Öğe dokunulabilir olana dek yukarı kaydırır (en çok `attempts` kez).
    func scrollIntoView(_ target: XCUIElement, attempts: Int = 6) {
        var remaining = attempts
        while target.exists, !target.isHittable, remaining > 0 {
            app.swipeUp()
            remaining -= 1
        }
    }

    /// Tembel listede (Form/List) henüz oluşturulmamış öğe için: öğe var ve dokunulabilir olana dek `container`
    /// üzerinde (yoksa uygulamada) yukarı kaydırır. Öğeyi döner; bulunamazsa testi düşürür.
    @discardableResult
    func reveal(
        _ identifier: String, in container: String? = nil, attempts: Int = 8,
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let target = element(identifier)
        let surface: XCUIElement = container.map { element($0) } ?? app
        var remaining = attempts
        while !(target.waitForExistence(timeout: 1) && target.isHittable), remaining > 0 {
            surface.swipeUp()
            remaining -= 1
        }
        XCTAssertTrue(target.exists && target.isHittable, "\(identifier) görünür olmadı", file: file, line: line)
        return target
    }

    /// Alana yazar. Dokunuş klavye odağını almadıysa (yüklü simülatörde ilk dokunuş kaçabilir; iPad'de tuş
    /// önizlemesi yutabilir) öğeyi görünür kılıp en çok 3 kez yeniden dener.
    func type(
        _ text: String, into identifier: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let field = element(identifier)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "\(identifier) yok", file: file, line: line)
        for attempt in 1...3 {
            scrollIntoView(field)
            field.tap()
            if waitUntil(timeout: 1.5, { hasKeyboardFocus(field) }) { break }
            if attempt == 3 { XCTFail("\(identifier) klavye odağı almadı", file: file, line: line) }
        }
        field.typeText(text)
    }

    /// `type` + klavyede "Git"/Return.
    func typeAndSubmit(
        _ text: String, into identifier: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        type(text + "\n", into: identifier, file: file, line: line)
    }

    /// Kaydet benzeri düğmeye dokunur; `closing` sayfası kapanmazsa (iPad'de klavye tuş önizlemesi ilk dokunuşu yutar)
    /// en çok 3 kez dener.
    func tapUntilClosed(
        _ identifier: String, closing sheetIdentifier: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        for attempt in 1...3 {
            tap(identifier, file: file, line: line)
            if element(sheetIdentifier).waitForNonExistence(timeout: 3) { return }
            if attempt == 3 { XCTFail("\(sheetIdentifier) kapanmadı", file: file, line: line) }
        }
    }

    /// Alt gezinmede/kenar çubuğunda `tab` başlıklı öğeyi seçer (ekranın açılmasını beklemez).
    /// iPhone tab bar'ında olmayan ekranlar (Kitaplar, Sosyal) için `shortcut` (Bugün kısayolu kimliği) ver.
    func selectTab(
        _ tab: String, shortcut: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        let sidebar = element("sidebar")
        if isPad, sidebar.waitForExistence(timeout: 5) {
            let row = sidebar.staticTexts[tab].exists ? sidebar.staticTexts[tab] : sidebar.buttons[tab]
            row.tap()
        } else if app.tabBars.buttons[tab].exists {
            app.tabBars.buttons[tab].tap()
        } else if let shortcut {
            tap(shortcut, file: file, line: line)
        } else {
            XCTFail("\(tab) için gezinme öğesi yok", file: file, line: line)
        }
    }

    /// `selectTab` + `screen.<screen>` görünene dek bekler.
    func open(
        tab: String, screen: String, shortcut: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        selectTab(tab, shortcut: shortcut, file: file, line: line)
        XCTAssertTrue(
            element("screen.\(screen)").waitForExistence(timeout: 8), "screen.\(screen) açılmadı", file: file, line: line)
    }

    /// Ekran görüntüsünü sonuca ekler (görsel kontrol). `fullScreen` sheet/klavye dahil tüm ekranı alır;
    /// `export` ve `FOKUS_SHOTS_DIR` verilirse PNG olarak da yazar.
    func attachScreenshot(_ name: String, fullScreen: Bool = false, export: Bool = false) {
        let screenshot = fullScreen ? XCUIScreen.main.screenshot() : app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if export, let directory = ProcessInfo.processInfo.environment["FOKUS_SHOTS_DIR"] {
            let suffix = ProcessInfo.processInfo.environment["FOKUS_SHOTS_SUFFIX"] ?? ""
            let url = URL(fileURLWithPath: directory).appendingPathComponent("\(name)\(suffix).png")
            try? screenshot.pngRepresentation.write(to: url)
        }
    }

    // MARK: Özel

    private func hasKeyboardFocus(_ field: XCUIElement) -> Bool {
        (field.value(forKey: "hasKeyboardFocus") as? Bool) ?? true
    }
}
