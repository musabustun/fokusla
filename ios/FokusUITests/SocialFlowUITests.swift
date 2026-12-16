import XCTest

/// Sosyal duman testleri: GERÇEK `CloudSocialService` + bellek içi sahte sunucu (`SocialDemoWorld`). Örnek kişiler:
/// `zeynep2027` bana istek gönderir, `elif.say` isteğimi kabul eder ve "Sabah kampı" odasının sahibidir.
@MainActor
final class SocialFlowUITests: FokusUITestCase {
    private static let demoTimeout: TimeInterval = 15

    // MARK: Yardımcılar

    private func launchSocial(signedIn: Bool = true, theme: String? = nil) {
        launch(theme: theme, extraArguments: signedIn ? ["-FokusUITestSocialSignedIn"] : [])
        open(tab: "Sosyal", screen: "social", shortcut: "today.shortcut.social")
    }

    private func chooseUsername(_ username: String = "ben.yks") {
        waitFor("social.username", timeout: 10)
        typeAndSubmit(username, into: "social.username.field")
        waitFor("social.home", timeout: 10)
    }

    private func befriendElif() {
        tap("social.friends.add")
        waitFor("social.addFriend")
        typeAndSubmit("elif.say", into: "social.addFriend.field")
        waitForAbsence("social.addFriend", timeout: 10)
        waitFor("social.friend.elif.say", timeout: Self.demoTimeout)
    }

    // MARK: Testler

    func testGateExplainsSignIn() {
        launchSocial(signedIn: false)
        waitFor("social.gate.signIn")
        XCTAssertTrue(app.staticTexts["Birlikte çalışmak için giriş yap"].exists)
        XCTAssertFalse(element("social.gate.preview").exists)
        attachScreenshot("social-gate", fullScreen: true)
    }

    func testUsernameValidationThenHomeAndIncomingRequest() {
        launchSocial()
        waitFor("social.username", timeout: 10)
        typeAndSubmit("1ab", into: "social.username.field")
        waitFor("social.username.field.error")
        XCTAssertFalse(element("social.home").exists)
        // Alınmış ad.
        let field = element("social.username.field")
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        field.typeText("elif.say\n")
        waitFor("social.username.field.error")
        XCTAssertFalse(element("social.home").exists)
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        field.typeText("ben.yks\n")
        waitFor("social.home", timeout: 10)

        // Gelen isteği kabul et → arkadaş listesine girer.
        tap("social.request.accept.zeynep2027", timeout: Self.demoTimeout)
        waitFor("social.friend.zeynep2027", timeout: Self.demoTimeout)
        waitForAbsence("social.request.accept.zeynep2027", timeout: 10)
        attachScreenshot("social-home", fullScreen: true)
    }

    func testRequestByUsernameThenJoinFriendRoomAndLeaveThenRemove() {
        launchSocial()
        chooseUsername()
        befriendElif()

        // Arkadaşın odasına katıl ve çık.
        XCTAssertTrue(app.staticTexts["Sabah kampı"].waitForExistence(timeout: Self.demoTimeout))
        let join = app.buttons["Sabah kampı odasına katıl"]
        XCTAssertTrue(join.waitForExistence(timeout: 5))
        join.tap()
        waitFor("social.room", timeout: 10)
        XCTAssertEqual(element("social.room.title").label, "Sabah kampı")
        waitFor("social.member.elif.say")
        waitFor("social.member.ben.yks")
        XCTAssertTrue(element("social.member.elif.say").label.contains("ev sahibi"))
        XCTAssertTrue(element("social.member.ben.yks").label.contains("(sen)"))
        attachScreenshot("social-room", fullScreen: true)
        tap("social.room.leave")
        waitFor("social.lobby", timeout: 10)

        tap("social.friend.elif.say")
        waitFor("social.friendSheet")
        tap("social.friendSheet.remove")
        waitForAbsence("social.friend.elif.say", timeout: 10)
    }

    func testUnknownUsernameAndInviteLink() {
        launchSocial()
        chooseUsername()
        tap("social.friends.add")
        waitFor("social.addFriend")
        typeAndSubmit("kimse_yok", into: "social.addFriend.field")
        waitFor("social.addFriend.field.error")

        app.buttons["Bağlantı"].tap()
        tap("social.addFriend.createInvite")
        waitFor("social.addFriend.invite.share", timeout: 10)
        attachScreenshot("social-invite-link", fullScreen: true)

        app.buttons["Davetim var"].tap()
        typeAndSubmit("https://example.com/share/x", into: "social.pasteInvite.field")
        waitFor("social.pasteInvite.field.error")
        tap("social.addFriend.cancel")

        // Kullanılmamış bağlantı geri çekilebilir.
        tap("social.invite.cancel", timeout: 10)
        waitForAbsence("social.invite.cancel", timeout: 10)
    }

    func testCreateRoomShareAndClose() {
        launchSocial(theme: "dark")
        chooseUsername()
        tap("social.room.create")
        waitFor("social.createRoom")
        tap("social.room.submit")
        waitForAbsence("social.createRoom")
        waitFor("social.room")
        XCTAssertEqual(element("social.room.title").label, "Birlikte çalışalım")
        tap("social.room.share")
        waitFor("social.room.invite.share")
        attachScreenshot("social-room-share-dark", fullScreen: true)
        tap("social.roomShare.cancel")
        tap("social.room.leave")
        waitFor("social.lobby", timeout: 10)
    }

    func testDeleteSocialProfileReturnsToUsername() {
        launchSocial()
        chooseUsername()
        tap("social.profile.delete")
        let confirm = app.buttons["Kalıcı olarak sil"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        waitFor("social.username", timeout: 10)
    }
}
