import CoreLocation
import XCTest

final class ScreensTests: XCTestCase {
    override func setUp() { continueAfterFailure = true; XCUIDevice.shared.orientation = .portrait }
    private func snap(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func alerts() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<4 { var hit = false; for t in ["Allow While Using App", "Autoriser lorsque l’app est active", "Autoriser lorsque l'app est active", "Allow", "Autoriser", "Always Allow", "Toujours autoriser"] where sb.buttons[t].waitForExistence(timeout: 0.6) { sb.buttons[t].tap(); hit = true; break }; if !hit { break } }
    }
    private func launch(_ a: [String]) -> XCUIApplication { let x = XCUIApplication(); x.launchArguments = ["-n31reset"] + a + ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]; x.launch(); return x }

    func test1Previews() {
        var app = launch([]); sleep(3); snap("01-accueil"); if app.buttons["skip"].exists { app.buttons["skip"].tap(); sleep(3) }; snap("02-apercu")
        for (i, m) in ["-262", "-248", "-122", "-95", "4", "28", "60"].enumerated() { app = launch(["-n31preview", m]); sleep(3); snap(String(format: "03-%02d-etape", i)) }
        for t in ["spot", "home", "info"] { app = launch(["-n31preview", t == "spot" ? "-105" : "12", "-n31tab", t]); sleep(4); snap("04-\(t)"); app.swipeUp(); sleep(1); snap("04-\(t)-bas") }
        app = launch(["-n31preview", "-5", "-n31duo"]); alerts(); sleep(4); snap("05-duo"); app = launch(["-n31preview", "95"]); sleep(3); snap("03-07-etape")
        XCTAssertTrue(app.exists)
    }
    func test2Troubles() {
        let app = launch(["-n31preview", "26"]); sleep(2); let b = app.buttons["trouble"].firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap(); sleep(1); snap("05-imprevu"); let c = app.buttons["t-closed"]; XCTAssertTrue(c.waitForExistence(timeout: 3)); c.tap(); sleep(1); snap("05-solution"); app.buttons["close"].tap(); sleep(1); XCTAssertTrue(app.exists)
    }
    /// Vraie soirée avec horloge décalée : Live Activity, Dynamic Island, écran verrouillé.
    func test3LiveActivity() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for (i, x) in [("-170", "48.87007,2.28410"), ("-126", "48.86950,2.28640"), ("22", "48.86990,2.30090")].enumerated() {
            let app = launch(["-n31now", x.0, "-n31pos", x.1]); alerts(); let s = app.buttons["start"]; XCTAssertTrue(s.waitForExistence(timeout: 8)); s.tap(); sleep(1); alerts(); sleep(3); snap("06-\(i)-app")
            XCUIDevice.shared.press(.home); sleep(3); snap("06-\(i)-ile")
            sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.028)).press(forDuration: 1.3); sleep(2); snap("06-\(i)-ile-ouverte")
            let want = ["avant de partir", "au contrôle", "à "][i]; XCTAssertTrue(sb.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", want)).firstMatch.waitForExistence(timeout: 25), "îlot vide : \(want)"); snap("06-\(i)-ile-ouverte2")
            XCUIDevice.shared.press(.home); sleep(1)
            if i < 2 { XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2); XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2); if i == 0 { snap("06-0-demande") }; for t in ["Autoriser", "Allow", "Toujours autoriser", "Always Allow"] where sb.buttons[t].exists { sb.buttons[t].tap(); sleep(2); break }; snap("06-\(i)-verrouille"); XCUIDevice.shared.press(.home); sleep(1) }
            app.activate(); sleep(1); XCTAssertEqual(app.state, .runningForeground); app.terminate(); sleep(1)
        }
    }
    private func at(_ la: Double, _ lo: Double, _ acc: Double = 8) { XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: .init(latitude: la, longitude: lo), altitude: 40, horizontalAccuracy: acc, verticalAccuracy: 8, timestamp: Date())) }
    /// Le bouton en haut à droite doit centrer sur la vraie position, même en aperçu et même loin de Paris.
    func test7Recenter() {
        for (i, p) in [(48.8462, 2.4094), (48.3830, 2.8990)].enumerated() {
            at(p.0, p.1); let app = launch(["-n31preview", "-170"]); alerts(); at(p.0, p.1); sleep(3); snap("10-\(i)-avant"); let m = app.buttons["map"]; XCTAssertTrue(m.waitForExistence(timeout: 5)); m.tap(); sleep(2)
            let b = app.buttons["recenter"]; XCTAssertTrue(b.waitForExistence(timeout: 5)); XCTAssertTrue(b.isHittable, "bouton recouvert"); b.tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Vous êtes ici'")).firstMatch.waitForExistence(timeout: 3)); sleep(3); snap("10-\(i)-centre")
            b.tap(); sleep(2); snap("10-\(i)-trajet"); app.buttons["mapClose"].tap(); sleep(1); XCTAssertTrue(app.buttons["main"].isHittable); app.terminate()
        }
    }
    /// Le 31 après 19:10, ouvrir l'app suffit.
    func test8AutoStart() { at(48.8752, 2.3893); let app = launch(["-n31now", "-272", "-n31auto"]); alerts(); sleep(4); snap("11-depart"); XCTAssertFalse(app.buttons["start"].exists); XCTAssertTrue(app.buttons["main"].waitForExistence(timeout: 3)) }
    /// Dans le métro, positions floues des stations : montée et arrêts sans aucun appui.
    func test9Metro() {
        at(48.8721, 2.3771); let app = launch(["-n31now", "-256"]); alerts(); let s = app.buttons["start"]; XCTAssertTrue(s.waitForExistence(timeout: 8)); s.tap(); sleep(1); alerts(); sleep(3); snap("12-0-quai")
        for (i, p) in [(48.8777, 2.3706), (48.8820, 2.3703), (48.8844, 2.3602), (48.8837, 2.3495)].enumerated() { at(p.0, p.1, 120); sleep(9); snap("12-\(i + 1)-metro") }
        XCTAssertTrue(app.descendants(matching: .any)["prochain"].exists); XCUIDevice.shared.press(.home); sleep(2); snap("12-6-ile")
        XCUIApplication(bundleIdentifier: "com.apple.springboard").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.028)).press(forDuration: 1.3); sleep(2); snap("12-7-ile-ouverte"); XCTAssertTrue(XCUIApplication(bundleIdentifier: "com.apple.springboard").staticTexts.matching(NSPredicate(format: "label CONTAINS 'avant Victor Hugo'")).firstMatch.waitForExistence(timeout: 25), "îlot vide dans le métro"); snap("12-8-ile-ouverte2")
    }
    /// Téléphone rangé : la position continue d'arriver et l'île se met à jour toute seule.
    func test6Background() {
        let path = [(48.86960, 2.28619), (48.86949, 2.28716), (48.86937, 2.28814), (48.86925, 2.28911), (48.86914, 2.29005), (48.86900, 2.29127)]
        func go(_ p: (Double, Double)) { XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: .init(latitude: p.0, longitude: p.1), altitude: 40, horizontalAccuracy: 8, verticalAccuracy: 8, timestamp: Date())) }
        go(path[0]); let app = launch(["-n31now", "-127"]); alerts(); let s = app.buttons["start"]; XCTAssertTrue(s.waitForExistence(timeout: 8)); s.tap(); sleep(1); alerts(); go(path[0]); sleep(4); snap("09-0-app")
        XCUIDevice.shared.press(.home); sleep(2)
        for (i, p) in path.enumerated().dropFirst() { go(p); sleep(9); snap("09-\(i)-fond") }
        app.activate(); sleep(2); snap("09-9-retour"); XCTAssertEqual(app.state, .runningForeground)
    }
    func test4Play() { let app = launch(["-n31preview", "-268"]); sleep(1); app.buttons["Jouer la soirée"].tap(); sleep(6); snap("07-lecture"); sleep(8); snap("07-lecture2"); XCTAssertEqual(app.state, .runningForeground) }
    func test5IslandTest() { let app = launch(["-n31tab", "info", "-n31preview", "-130"]); alerts(); let b = app.buttons["testIsland"]; XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap(); sleep(1); XCUIDevice.shared.press(.home); sleep(5); snap("08-essai-1"); sleep(6); snap("08-essai-2"); app.activate(); sleep(1); XCTAssertEqual(app.state, .runningForeground) }
}
