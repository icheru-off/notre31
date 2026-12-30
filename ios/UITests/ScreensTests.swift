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
        for (i, m) in ["-262", "-170", "-122", "-95", "-70", "-30", "4", "28", "60", "92"].enumerated() { app = launch(["-n31preview", m]); sleep(3); snap(String(format: "03-%02d-etape", i)) }
        for t in ["spot", "home", "info"] { app = launch(["-n31preview", t == "spot" ? "-105" : "12", "-n31tab", t]); sleep(4); snap("04-\(t)"); app.swipeUp(); sleep(1); snap("04-\(t)-bas") }
        XCTAssertTrue(app.exists)
    }
    func test2Troubles() {
        let app = launch(["-n31preview", "26"]); sleep(2); app.swipeUp(); let b = app.buttons["trouble"]; XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap(); sleep(1); snap("05-imprevu"); let c = app.buttons["t-closed"]; XCTAssertTrue(c.waitForExistence(timeout: 3)); c.tap(); sleep(1); snap("05-solution"); app.buttons["close"].tap(); sleep(1); XCTAssertTrue(app.exists)
    }
    /// Vraie soirée avec horloge décalée : Live Activity, Dynamic Island, écran verrouillé.
    func test3LiveActivity() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for (i, x) in [("-170", "48.87007,2.28410"), ("-126", "48.86950,2.28640"), ("-28", "48.8714,2.30235"), ("22", "48.86990,2.30090"), ("55", "48.8784,2.3200")].enumerated() {
            let app = launch(["-n31now", x.0, "-n31pos", x.1]); alerts(); let s = app.buttons["start"]; XCTAssertTrue(s.waitForExistence(timeout: 8)); s.tap(); sleep(1); alerts(); sleep(3); snap("06-\(i)-app")
            if x.0 == "55" { app.swipeUp(); if app.buttons["main"].exists { app.buttons["main"].tap() }; sleep(1) }
            XCUIDevice.shared.press(.home); sleep(3); snap("06-\(i)-ile")
            sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.028)).press(forDuration: 1.3); sleep(2); snap("06-\(i)-ile-ouverte")
            XCUIDevice.shared.press(.home); sleep(1)
            if i == 0 || i == 1 || i == 3 { XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2); XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2); if i == 0 { snap("06-0-demande") }; for t in ["Autoriser", "Allow", "Toujours autoriser", "Always Allow"] where sb.buttons[t].exists { sb.buttons[t].tap(); sleep(2); break }; snap("06-\(i)-verrouille"); XCUIDevice.shared.press(.home); sleep(1) }
            app.activate(); sleep(1); XCTAssertEqual(app.state, .runningForeground); app.terminate(); sleep(1)
        }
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
