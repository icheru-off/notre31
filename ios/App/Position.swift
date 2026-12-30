import AVFoundation
import CoreLocation
import CoreMotion
import Foundation

/// Position en continu pendant le guidage, même écran verrouillé. Rien ne quitte le téléphone.
@MainActor final class LocationService: NSObject, CLLocationManagerDelegate {
    enum Need { case table, walk, ride }
    private let m = CLLocationManager()
    var fix: CLLocation?
    var onFix: ((CLLocation) -> Void)?
    var onHeading: ((Double) -> Void)?
    private(set) var running = false
    private var asked = false
    override init() { super.init(); m.delegate = self; m.pausesLocationUpdatesAutomatically = false; m.headingFilter = 4; tune() }
    var status: CLAuthorizationStatus { m.authorizationStatus }
    var allowed: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    var blurred: Bool { allowed && m.accuracyAuthorization == .reducedAccuracy }
    var background = false { didSet { if background != oldValue { configure() } } }
    /// À table on économise ; dehors, tous les capteurs ; dans le métro, on accepte les antennes et le Wi-Fi des stations.
    var need: Need = .walk { didSet { if need != oldValue { tune() } } }
    private func tune() {
        m.activityType = need == .walk ? .fitness : .otherNavigation
        m.desiredAccuracy = need == .table ? kCLLocationAccuracyNearestTenMeters : need == .walk ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest
        m.distanceFilter = need == .table ? 12 : kCLDistanceFilterNone
    }
    private func configure() { m.allowsBackgroundLocationUpdates = background && allowed; m.showsBackgroundLocationIndicator = false }
    func start() {
        if status == .notDetermined { m.requestWhenInUseAuthorization(); return }
        guard allowed else { return }
        configure(); m.startUpdatingLocation(); if CLLocationManager.headingAvailable() { m.startUpdatingHeading() }; running = true
        if blurred, !asked { sharpen() }
    }
    /// Position approximative choisie dans Réglages : on demande la position exacte pour ce soir.
    func sharpen() { asked = true; m.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "guidage") { _ in } }
    func stop() { m.stopUpdatingLocation(); m.stopUpdatingHeading(); running = false }
    func compass(_ on: Bool) { guard running, CLLocationManager.headingAvailable() else { return }; if on { m.startUpdatingHeading() } else { m.stopUpdatingHeading() } }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { MainActor.assumeIsolated { if allowed { start() } } }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        MainActor.assumeIsolated { for x in l where x.horizontalAccuracy >= 0 && x.horizontalAccuracy < 3000 && abs(x.timestamp.timeIntervalSinceNow) < 12 { fix = x; onFix?(x) } }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading h: CLHeading) { guard h.headingAccuracy >= 0 else { return }; MainActor.assumeIsolated { onHeading?(h.trueHeading >= 0 ? h.trueHeading : h.magneticHeading) } }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { /* tunnel : on garde le dernier point */ }
}

/// Podomètre et reconnaissance du métro. Sans autorisation, tout continue avec le GPS seul.
@MainActor final class MotionService {
    private let steps = CMPedometer(), kind = CMMotionActivityManager()
    var onSteps: ((Double) -> Void)?
    private var total = 0.0, lastStep = Date.now, since: Date?, on = false, heard = false
    /// Secondes sans un pas, ou nil si le podomètre ne répond pas.
    var still: Double? { heard ? Date.now.timeIntervalSince(lastStep) : nil }
    var vehicle: Double { since.map { Date.now.timeIntervalSince($0) } ?? 0 }
    func start() {
        guard !on else { return }; on = true; total = 0; lastStep = .now
        if CMPedometer.isDistanceAvailable() {
            steps.startUpdates(from: .now) { [weak self] d, _ in
                guard let m = d?.distance?.doubleValue else { return }
                Task { @MainActor in guard let self else { return }; let x = m - self.total; self.total = m; self.heard = true; if x > 0 { self.lastStep = .now; self.onSteps?(x) } }
            }
        }
        if CMMotionActivityManager.isActivityAvailable() {
            kind.startActivityUpdates(to: .main) { [weak self] a in
                guard let a else { return }; let car = a.automotive, foot = a.walking || a.running
                MainActor.assumeIsolated { if car { self?.since = self?.since ?? .now } else if foot { self?.since = nil } }
            }
        }
    }
    func stop() { guard on else { return }; on = false; heard = false; since = nil; steps.stopUpdates(); kind.stopActivityUpdates() }
}

/// Consignes à voix haute, par-dessus la musique, même téléphone en poche.
@MainActor final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private let s = AVSpeechSynthesizer()
    private var last = "", lastAt = Date.distantPast
    private lazy var voice: AVSpeechSynthesisVoice? = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "fr-FR" }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "fr-FR")
    override init() { super.init(); s.delegate = self }
    func say(_ t: String) {
        guard !t.isEmpty, t != last || Date.now.timeIntervalSince(lastAt) > 45 else { return }
        last = t; lastAt = .now
        let a = AVAudioSession.sharedInstance(); try? a.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]); try? a.setActive(true)
        let u = AVSpeechUtterance(string: t.replacingOccurrences(of: " m,", with: " mètres,")); u.voice = voice; u.rate = 0.5; s.speak(u)
    }
    func stop() { s.stopSpeaking(at: .immediate) }
    nonisolated func speechSynthesizer(_ x: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { Task { @MainActor in if !self.s.isSpeaking { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } } }
}
