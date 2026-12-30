import MultipeerConnectivity
import NearbyInteraction
import Observation
import SwiftUI

/// Relie directement les deux iPhone (Bluetooth et Wi-Fi, sans réseau ni serveur) pour se retrouver dans la foule.
/// Chaque téléphone n'accepte que celui avec lequel il a été relié une première fois.
@MainActor @Observable final class Duo: NSObject {
    static let shared = Duo()
    struct Spot: Codable, Equatable { let p: [Double]; let acc: Double; let at: Double }
    enum State { case off, searching, linked }

    private(set) var state: State = .off
    private(set) var spot: Spot? = Duo.saved
    private(set) var meters: Double?          // mesure directe entre les deux téléphones (puce UWB)
    private(set) var angle: Double?           // degrés, 0 = devant
    private(set) var paired = UserDefaults.standard.string(forKey: "duo")
    private(set) var pairing = false

    @ObservationIgnored private let me: String
    @ObservationIgnored private let peer: MCPeerID
    @ObservationIgnored private var session: MCSession?
    @ObservationIgnored private var adv: MCNearbyServiceAdvertiser?
    @ObservationIgnored private var browser: MCNearbyServiceBrowser?
    @ObservationIgnored private var ids: [MCPeerID: String] = [:]
    @ObservationIgnored private var ni: NISession?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var measured = Date.distantPast
    @ObservationIgnored var position: (() -> (p: [Double], acc: Double)?)?

    private static var saved: Spot? { UserDefaults.standard.data(forKey: "duoSpot").flatMap { try? JSONDecoder().decode(Spot.self, from: $0) }.flatMap { Date.now.timeIntervalSince1970 - $0.at < 43200 ? $0 : nil } }

    override init() {
        let d = UserDefaults.standard; let id = d.string(forKey: "duoMe") ?? String(UUID().uuidString.prefix(8)); d.set(id, forKey: "duoMe")
        me = id; peer = MCPeerID(displayName: "31-" + id); super.init()
    }

    func start(pairing p: Bool = false) {
        if p { pairing = true }
        guard state == .off || p else { return }
        guard paired != nil || pairing else { return }
        halt()
        let s = MCSession(peer: peer, securityIdentity: nil, encryptionPreference: .required); s.delegate = self; session = s
        let info = ["id": me, "new": pairing ? "1" : "0"]
        adv = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: info, serviceType: "n31-duo"); adv?.delegate = self; adv?.startAdvertisingPeer()
        browser = MCNearbyServiceBrowser(peer: peer, serviceType: "n31-duo"); browser?.delegate = self; browser?.startBrowsingForPeers()
        state = .searching; note("recherche, relié avec \(paired ?? "personne")")
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.beat() } }; RunLoop.main.add(t, forMode: .common); timer = t
    }
    func stop() { pairing = false; halt() }
    func forget() { stop(); paired = nil; spot = nil; UserDefaults.standard.removeObject(forKey: "duo"); UserDefaults.standard.removeObject(forKey: "duoSpot") }
    private func halt() { timer?.invalidate(); timer = nil; adv?.stopAdvertisingPeer(); browser?.stopBrowsingForPeers(); session?.disconnect(); session = nil; adv = nil; browser = nil; ni?.invalidate(); ni = nil; ids = [:]; meters = nil; angle = nil; state = .off }

    private struct Message: Codable { var id: String; var spot: Spot?; var token: Data? }
    private func send(_ m: Message) { guard let s = session, !s.connectedPeers.isEmpty, let d = try? JSONEncoder().encode(m) else { return }; try? s.send(d, toPeers: s.connectedPeers, with: .reliable) }
    private func beat() {
        if Date.now.timeIntervalSince(measured) > 5 { meters = nil; angle = nil }
        guard state == .linked, let x = position?() else { return }
        send(Message(id: me, spot: Spot(p: x.p, acc: x.acc, at: Date.now.timeIntervalSince1970)))
    }
    private func trusted(_ id: String?, new: Bool) -> Bool { guard let id, id != me else { return false }; return id == paired || (pairing && new) }

    private func note(_ t: String) { NSLog("N31 duo : %@", t) }
    private func linked(_ p: MCPeerID) {
        state = .linked; note("relié à \(p.displayName)")
        if NISession.deviceCapabilities.supportsPreciseDistanceMeasurement { let n = NISession(); n.delegate = self; ni = n; if let t = n.discoveryToken, let d = try? NSKeyedArchiver.archivedData(withRootObject: t, requiringSecureCoding: true) { send(Message(id: me, spot: nil, token: d)); return } }
        send(Message(id: me))
    }
    private func receive(_ d: Data) {
        guard let m = try? JSONDecoder().decode(Message.self, from: d) else { return }
        if pairing || paired == nil { paired = m.id; UserDefaults.standard.set(m.id, forKey: "duo"); pairing = false }
        guard m.id == paired else { return }
        if let s = m.spot { spot = s; if let e = try? JSONEncoder().encode(s) { UserDefaults.standard.set(e, forKey: "duoSpot") } }
        if let t = m.token, let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: t) { ni?.run(NINearbyPeerConfiguration(peerToken: token)) }
    }
}

extension Duo: MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate, NISessionDelegate {
    nonisolated func session(_ session: MCSession, peer p: MCPeerID, didChange st: MCSessionState) {
        Task { @MainActor in guard session === self.session else { return }; if st == .connected { self.linked(p) } else if st == .notConnected, session.connectedPeers.isEmpty { self.state = .searching; self.ni?.invalidate(); self.ni = nil; self.meters = nil; self.angle = nil; self.browser?.stopBrowsingForPeers(); self.browser?.startBrowsingForPeers() } }
    }
    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer p: MCPeerID) { Task { @MainActor in self.receive(data) } }
    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName n: String, fromPeer p: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName n: String, fromPeer p: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName n: String, fromPeer p: MCPeerID, at u: URL?, withError e: (any Error)?) {}

    nonisolated func advertiser(_ a: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer p: MCPeerID, withContext c: Data?, invitationHandler reply: @escaping (Bool, MCSession?) -> Void) {
        let parts = c.map { String(decoding: $0, as: UTF8.self).split(separator: "|").map(String.init) } ?? []
        Task { @MainActor in let ok = self.trusted(parts.first, new: parts.last == "1"); reply(ok, ok ? self.session : nil) }
    }
    nonisolated func advertiser(_ a: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer e: any Error) { NSLog("N31 duo : %@", e.localizedDescription) }
    nonisolated func browser(_ b: MCNearbyServiceBrowser, foundPeer p: MCPeerID, withDiscoveryInfo i: [String: String]?) {
        Task { @MainActor in
            self.note("vu \(p.displayName)")
            guard let s = self.session, let id = i?["id"], self.trusted(id, new: i?["new"] == "1"), self.me < id else { return }      // un seul des deux invite
            b.invitePeer(p, to: s, withContext: Data("\(self.me)|\(self.pairing ? 1 : 0)".utf8), timeout: 12)
        }
    }
    nonisolated func browser(_ b: MCNearbyServiceBrowser, lostPeer p: MCPeerID) {}
    nonisolated func browser(_ b: MCNearbyServiceBrowser, didNotStartBrowsingForPeers e: any Error) { NSLog("N31 duo : %@", e.localizedDescription) }

    nonisolated func session(_ session: NISession, didUpdate near: [NINearbyObject]) {
        guard let o = near.first else { return }; let d = o.distance, v = o.direction
        Task { @MainActor in if self.meters == nil { self.note("distance directe \(d.map { String($0) } ?? "?")") }; self.measured = .now; if let d { self.meters = Double(d) }; self.angle = v.map { Double(atan2($0.x, -$0.z)) * 180 / .pi } }
    }
    nonisolated func session(_ session: NISession, didInvalidateWith error: any Error) { Task { @MainActor in self.meters = nil; self.angle = nil } }
}

struct DuoView: View {
    @Environment(Night.self) private var night
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var open
    private var duo: Duo { .shared }
    /// Distance et direction : la puce de proximité si elle répond, sinon les deux positions et la boussole.
    private var aim: (m: Double, deg: Double?, sharp: Bool)? {
        if let m = duo.meters { return (m, duo.angle ?? byMap?.deg, true) }
        return byMap.map { ($0.m, $0.deg, false) }
    }
    private var byMap: (m: Double, deg: Double?)? {
        guard let s = duo.spot, let p = night.position else { return nil }
        let a = p.coord, b = s.p.coord; return (a.distance(b), night.heading.map { a.bearing(to: b) - $0 })
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(alignment: .center) { Head("Se retrouver"); Spacer(); Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).frame(width: 46, height: 46).background(Color.carte2, in: RoundedRectangle(cornerRadius: 10)) }.buttonStyle(Press()).accessibilityLabel("Fermer") }.padding(.top, 6)
                plates
                Text(status).font(.text(18)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("duoStatus")
                if duo.state != .linked, let s = duo.spot { Button("Aller à sa dernière position") { if let u = URL(string: "https://maps.apple.com/?daddr=\(s.p[0]),\(s.p[1])&dirflg=w") { open(u) } }.buttonStyle(BigButton()) }
                if duo.paired == nil {
                    Button(duo.pairing ? "Recherche en cours…" : "Relier nos deux iPhone") { duo.start(pairing: true) }.buttonStyle(BigButton()).disabled(duo.pairing).accessibilityIdentifier("duoPair")
                    VStack(alignment: .leading, spacing: 11) { row("1", "Installez l'app sur les deux iPhone."); row("2", "Mettez-les côte à côte, ouvrez cette page et appuyez sur le bouton des deux côtés."); row("3", "C'est fait une fois pour toutes. Faites-le avant de partir.") }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                } else {
                    ShareSpot()
                    LinkButton("Oublier l'autre iPhone") { duo.forget() }
                }
                Text("Les deux iPhone se parlent directement, même quand le réseau tombe à minuit. Portée : environ 50 m, moins dans une foule dense. Rien ne passe par un serveur.").font(.text(15)).foregroundStyle(Color.brume).multilineTextAlignment(.center)
            }.padding(20)
        }
        .background(Color.fond.ignoresSafeArea()).foregroundStyle(Color.email).onAppear { duo.start() }
    }
    /// Deux plaques, comme sur l'écran principal : la direction, puis la distance.
    private var plates: some View {
        let a = aim, on = duo.state == .linked, k = Skin.of(on ? "scene" : "maison")
        return VStack(spacing: 8) {
            ZStack {
                Enamel(face: .email, ink: .noir, edge: k.bord, radius: 15, edgeWidth: 5, gloss: false)
                if let d = a?.deg { Image(systemName: "arrow.up").font(.system(size: 104, weight: .heavy)).foregroundStyle(k.plaque).rotationEffect(.degrees(d)).animation(.spring(duration: 0.5), value: d) }
                else { Image(systemName: "iphone.gen3.radiowaves.left.and.right").font(.system(size: 78, weight: .semibold)).foregroundStyle(k.plaque).symbolEffect(.variableColor.iterative, isActive: duo.state == .searching) }
            }.frame(height: 176)
            ZStack {
                Enamel(face: k.plaque, ink: k.encre, edge: k.bord, radius: 15, edgeWidth: 5)
                VStack(spacing: 0) { Text(on ? "L'autre iPhone" : duo.spot != nil ? "Dernière position" : "Vos deux iPhone").font(.fixedText(17, .semibold)); Text(a.map(far) ?? (on ? "Reliés" : "Pas encore reliés")).font(.fixedDisplay(54)).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText()) }.foregroundStyle(k.encre).padding(.horizontal, 20)
            }.frame(height: 112)
        }.accessibilityElement(children: .combine)
    }
    private func far(_ a: (m: Double, deg: Double?, sharp: Bool)) -> String {
        if a.sharp, a.m < 2 { return "Juste à côté" }
        let t: String = a.m < 1000 ? "\(Int(a.m.rounded())) m" : String(format: "%.1f km", a.m / 1000).replacingOccurrences(of: ".", with: ",")
        return a.sharp ? "À " + t : "À environ " + t
    }
    private var status: String {
        if duo.state == .linked { return duo.meters != nil ? "Mesuré directement entre vos deux iPhone." : duo.spot != nil ? "Reliés. Distance calculée avec vos deux positions." : "Reliés. L'autre iPhone cherche sa position." }
        if let s = duo.spot { return "Hors de portée. Dernière position reçue à \(Date(timeIntervalSince1970: s.at).formatted(date: .omitted, time: .shortened))." }
        return duo.paired != nil ? "Recherche de l'autre iPhone. Gardez l'app ouverte sur les deux." : duo.pairing ? "Appuyez aussi sur le bouton de l'autre iPhone." : "Reliez vos deux iPhone avant la soirée."
    }
    private func row(_ n: String, _ t: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 13) { Text(n).font(.display(28)).frame(width: 16); Text(t).font(.text(17)).fixedSize(horizontal: false, vertical: true) } }
}
