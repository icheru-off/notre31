import SwiftUI
import UIKit

struct SpotView: View {
    @Environment(Night.self) private var night
    var body: some View {
        if let s = night.spots, let a = s.list.first {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    if s.over { WarnNote(t: "Le feu est terminé. Passez à « Rentrer ».") }
                    numbers(a)
                    PlansButton(p: a.inside || a.out ? a.p : a.ep ?? a.p, label: "Y aller avec Plans")
                    Lede(advice(a) + " " + a.txt); entry(a)
                }
                Section2("Affluence") { LevelTag(n: a.level.n, t: a.level.t) }
                VStack(alignment: .leading, spacing: 12) { Small(a.level.src); ReportRow(id: a.id, label: "Vous y êtes ? C'est comment ?") }
                Section2("Les autres endroits")
                VStack(spacing: 0) { ForEach(s.list.dropFirst()) { x in Fold { HStack(spacing: 10) { VStack(alignment: .leading, spacing: 5) { Text(x.n).font(.display(24)).multilineTextAlignment(.leading); LevelTag(n: x.level.n, t: x.level.t) }; Spacer(minLength: 4); Text("\(x.arc) m").font(.display(24)) } } content: { VStack(alignment: .leading, spacing: 13) { numbers(x); Text(x.txt).fixedSize(horizontal: false, vertical: true); entry(x); PlansButton(p: x.ep ?? x.p); ReportRow(id: x.id, label: "Vous y êtes ? Signalez l'affluence.") } } } }
                Rectangle().fill(Color.carte2).frame(height: 1.5)
                Lede("Ne remontez jamais l'avenue à contre-courant. Si ça se comprime, prenez la première rue sur le côté.").padding(.top, 20)
            }
        }
    }
    private func advice(_ a: SpotOption) -> String { a.inside ? "C'est le meilleur endroit pour vous." : a.out ? "Sans contrôle, à l'écart de la foule." : a.map ? "En place vers \(a.etaT), à temps pour le mapping." : a.eta < 0 ? "En place vers \(a.etaT), juste pour le feu." : "Vous risquez de manquer minuit : pensez au plan B." }
    private func numbers(_ x: SpotOption) -> some View { KPIs(k: [["\(x.arc) m", "de l'Arc"], [x.inside ? "Sur place" : x.walk, x.inside ? "vous y êtes" : "à pied"], [x.out ? "Aucune" : x.inside ? "–" : "~\(x.queue) min", "file au contrôle"]]) }
    @ViewBuilder private func entry(_ x: SpotOption) -> some View { if let e = x.ent, !x.out { Small("Entrée : \(e), angle \(x.id == "s-clemenceau" ? "avenue F.-D.-Roosevelt" : "rue François-Ier").") } }
}

struct HomeView: View {
    @Environment(Night.self) private var night
    var body: some View {
        if let h = night.homes, let a = h.list.first {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 15) {
                    choice
                    KPIs(k: [[a.total, compare(h)], [a.walk, "à pied"], [queue(a), "file à l'entrée"]])
                    PlansButton(p: a.p, label: "Y aller avec Plans")
                    Lede(a.why)
                    if h.sim { Soft("Simulation d'un départ à 0 h 10. Le calcul passera en direct après le feu.") }
                    trip(a, h.start)
                    ForEach(a.info, id: \.self) { WarnNote(t: $0) }
                    if let t = h.trains { TrainsRow(t: t) }
                }
                Section2("Affluence") { LevelTag(n: a.level.n, t: a.level.t) }
                VStack(alignment: .leading, spacing: 13) { Small(a.level.src); RiskNote(r: a.risk); if a.official { ReportRow(id: a.id, label: "Vous voyez la station ? Signalez la file.") } }
                Section2("Les autres stations")
                VStack(spacing: 0) {
                    ForEach(h.list.dropFirst(), id: \.key) { o in Fold { HStack(spacing: 10) { LineBadge(line: o.line, size: 32); VStack(alignment: .leading, spacing: 5) { Text(o.n).font(.display(24)).multilineTextAlignment(.leading); LevelTag(n: o.level.n, t: o.level.t) }; Spacer(minLength: 4); Text(o.home).font(.display(24)) } } content: { VStack(alignment: .leading, spacing: 13) { Text(o.why).fixedSize(horizontal: false, vertical: true); RiskNote(r: o.risk); trip(o, h.start); PlansButton(p: o.p); if o.official { ReportRow(id: o.id, label: "Signalez la file à cette station.") } } } }
                    ForEach(h.shut, id: \.key) { o in Fold { HStack(spacing: 10) { LineBadge(line: o.line, size: 32); Text(o.n).font(.display(24)).multilineTextAlignment(.leading); Spacer(minLength: 4); Text("Fermée").font(.text(16)) }.opacity(0.6) } content: { VStack(alignment: .leading, spacing: 12) { Text(o.shut ?? "").fixedSize(horizontal: false, vertical: true); if o.shut?.hasPrefix("Vous") == true { Button("Elle est ouverte, la rétablir") { night.report(o.id, 1) }.buttonStyle(BigButton(ghost: true)) } } } }
                    Rectangle().fill(Color.carte2).frame(height: 1.5)
                }
            }
        } else if night.homes != nil { Lede("Marchez vers Porte Dauphine ou Trocadéro : les deux restent ouvertes toute la nuit.") }
    }
    private var choice: some View {
        HStack(spacing: 4) {
            ForEach([("calme", "Moins de monde"), ("rapide", "Plus rapide")], id: \.0) { k, t in
                let on = night.mode == k
                Button { night.mode = k; night.buzz(.light) } label: { Text(t).font(.text(17, .semibold)).foregroundStyle(on ? Color.noir : Color.brume).frame(maxWidth: .infinity, minHeight: 46).background { if on { RoundedRectangle(cornerRadius: 9).fill(Color.email) } }.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.padding(4).background(Color.carte, in: RoundedRectangle(cornerRadius: 12)).animation(.snappy, value: night.mode)
    }
    private func queue(_ a: HomeOption) -> String { let m = a.parts.first { $0.k == "queue" }?.m ?? 0; return m >= 1 ? "~\(Int(m.rounded())) min" : "Aucune" }
    private func compare(_ h: Homes) -> String { guard h.list.count > 1 else { return "jusqu'à la maison" }; let d = Int((h.list[1].homeM - h.list[0].homeM).rounded()); return abs(d) < 4 ? "comme les autres" : d > 0 ? "\(d) min de mieux" : "\(-d) min de plus" }
    private func color(_ k: String, _ l: String) -> Color { ["walk": Color(hex: "#F4F6F8"), "queue": .rouge, "wait": Color(hex: "#8A8E9C"), "ride": .line(l), "tail": .vert][k] ?? .trait }
    @ViewBuilder private func trip(_ o: HomeOption, _ start: String) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { g in let sum = o.parts.map(\.m).reduce(0, +), w = g.size.width - CGFloat(max(0, o.parts.count - 1)) * 2; HStack(spacing: 2) { ForEach(Array(o.parts.enumerated()), id: \.offset) { _, p in RoundedRectangle(cornerRadius: 2).fill(color(p.k, o.line)).frame(width: max(4, w * p.m / max(1, sum))) } } }.frame(height: 22).accessibilityHidden(true)
                FlowText(parts: o.parts.map { ($0.t, color($0.k, o.line)) })
            }
            VStack(alignment: .leading, spacing: 7) {
                line(start, "Partez vers \(o.n)."); line(o.dep, "Ligne \(o.line), direction \(o.dir)\(o.rt ? " (en direct)" : "")"); line(o.off, "\(o.stop). \(o.end)."); line(o.home, "Maison")
            }
            Small(o.last)
        }
    }
    private func line(_ h: String, _ t: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 12) { Text(h).font(.display(23)).fixedSize().frame(width: 52, alignment: .leading); Text(t).fixedSize(horizontal: false, vertical: true) } }
}
struct FlowText: View {
    let parts: [(String, Color)]
    var body: some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), alignment: .leading)], alignment: .leading, spacing: 4) { ForEach(Array(parts.enumerated()), id: \.offset) { _, p in HStack(spacing: 7) { RoundedRectangle(cornerRadius: 3).fill(p.1).frame(width: 11, height: 11); Text(p.0).font(.text(15.5)) } } } }
}

struct InfoView: View {
    @Environment(Night.self) private var night
    @Environment(\.openURL) private var open
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Section2("Dynamic Island", rule: false).padding(.top, -20)
            Text("Avant le 31, vérifiez que tout s'affiche : l'essai fait défiler la soirée en 30 secondes.")
            Button(night.testing ? "Essai en cours…" : "Tester la Dynamic Island") { night.testIsland() }.buttonStyle(BigButton()).disabled(night.testing || night.guiding).padding(.top, 13).accessibilityIdentifier("testIsland")
            Section2("Votre maison")
            Text(night.home != nil ? "Enregistrée sur ce téléphone, nulle part ailleurs." : "Chez vous, appuyez ici avant de partir : le guidage ira jusqu'à la porte.")
            Button(night.home != nil ? "Effacer ma maison" : "Je suis à la maison") { if night.home != nil { night.home = nil; night.say("Maison effacée") } else if let p = night.position { night.home = p; night.say("Maison enregistrée sur ce téléphone") } else { night.location.start(); night.say("Activez d'abord votre position.") } }.buttonStyle(BigButton(ghost: true)).padding(.top, 13)
            Section2("Si vous vous perdez")
            Text("Rendez-vous devant la bouche de métro Victor Hugo. Le réseau peut tomber à minuit : retenez-le. Vos deux iPhone peuvent aussi se retrouver sans réseau.")
            Button(Duo.shared.paired == nil ? "Relier nos deux iPhone" : "Retrouver l'autre iPhone") { night.duoOpen = true }.buttonStyle(BigButton()).padding(.top, 13)
            ShareSpot().padding(.top, 9)
            Group {
                Section2("Au contrôle")
                item("Interdit :", "verre, alcool, parfum et aérosols, objets coupants, pétards, vélo, trottinette.", first: true); item("Prenez :", "petit sac, batterie externe, gants. Il fera autour de 4 °C.")
                Section2("Stations fermées")
                item("Dès 14 h :", "Charles de Gaulle-Étoile, Argentine.", first: true); item("Dès 16 h :", "George V, Franklin-Roosevelt, Champs-Élysées-Clemenceau, Concorde, Tuileries, Kléber, Boissière, Iéna, Saint-Philippe-du-Roule."); item("Dès 21 h :", "Passy, Dupleix. À minuit : Ternes."); item("Réouvertures annoncées vers 1 h :", "Étoile, Kléber, George V, Franklin-Roosevelt, Concorde. Ne comptez pas dessus.")
                Section2("Derniers métros")
                item("Victor Hugo, ligne 2 :", "02:12. Ensuite, Porte Dauphine, ouverte toute la nuit, à 8 min à pied.", first: true); item("Porte de Vincennes, ligne 1 :", "02:10 environ. Ensuite, bus N11 ou 23 min à pied depuis Nation."); item("Toute la nuit :", "Porte Dauphine, Trocadéro, Alma-Marceau, Nation.")
            }
            Section2("En cas de souci")
            HStack(spacing: 8) { ForEach([("112", "Urgences"), ("17", "Police"), ("15", "Samu"), ("3117", "Métro")], id: \.0) { n, t in Button { if let u = URL(string: "tel:\(n)") { open(u) } } label: { VStack(spacing: 0) { Text(n).font(.display(30)); Text(t).font(.text(14, .semibold)) }.foregroundStyle(Color.rouge2).frame(maxWidth: .infinity, minHeight: 64).background(Color.rouge, in: RoundedRectangle(cornerRadius: 10)) }.buttonStyle(Press()) } }
            Group {
                Section2("L'app")
                item("Position :", night.location.allowed ? night.me.map { "active, à \(Int($0.acc)) m près" + ($0.on ? ", calée sur la rue" : "") + (night.location.blurred ? ". Activez « Position exacte » dans Réglages." : "") } ?? "autorisée, recherche en cours" : "inactive", first: true)
                item("Vitesse de marche :", night.speed.map { String(format: "%.1f km/h, mesurée", $0 * 0.06).replacingOccurrences(of: ".", with: ",", range: nil) } ?? "4,4 km/h, puis la vôtre dès que vous marchez")
                item("Métros :", night.view?.live == true ? "en direct" : "horaires prévus du 31"); item("Sans réseau :", "tout le calcul se fait dans l'iPhone. Seul le fond de carte a besoin d'internet.")
                item("Fermetures :", "le risque part des cinq derniers réveillons, puis change en direct selon les annonces, les retards, les trous entre métros, les stations voisines et vos signalements."); item("Affluence :", "aucune source publique ne la mesure en direct. L'app l'estime, puis vos signalements la corrigent.")
            }
            VStack(spacing: 9) {
                if !night.location.allowed { Button("Activer ma position") { if night.location.status == .denied { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } else { night.location.start() } }.buttonStyle(BigButton()) }
                Button(night.preview != nil ? "Quitter l'aperçu" : "Essayer l'app à une autre heure") { if night.preview != nil { night.leavePreview() } else { night.enterPreview() } }.buttonStyle(BigButton(ghost: true))
                Button("Consignes à voix haute : \(night.voice ? "activées" : "coupées")") { night.voice.toggle() }.buttonStyle(BigButton(ghost: true)).accessibilityIdentifier("voice")
                Button("Animations : \(night.effects ? "activées" : "coupées, batterie préservée")") { night.effects.toggle() }.buttonStyle(BigButton(ghost: true))
            }.padding(.top, 12)
            Section2("Sources")
            Text("Métros : [Transitous](https://transitous.org/sources) et Île-de-France Mobilités. Fermetures : RATP, Préfecture de police, Mairie du 8e. Carte : Plans d'Apple. Trajets : © OpenStreetMap. Typographie : Sofia Sans. App gratuite et non commerciale, [code source](https://github.com/icheru-off/notre31) sous licence MIT. Contact : [fixit-service.fr](https://fixit-service.fr).").font(.text(16)).foregroundStyle(Color.brume).tint(.email)
        }
    }
    private func item(_ b: String, _ t: String, first: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) { if !first { Rectangle().fill(Color.carte2).frame(height: 1.5).padding(.bottom, 11) }; (Text(b).font(.text(18, .bold)) + Text(" " + t)).fixedSize(horizontal: false, vertical: true).padding(.bottom, 11) }
    }
}
