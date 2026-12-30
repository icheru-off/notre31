import SwiftUI
import UIKit

struct SpotView: View {
    @Environment(Night.self) private var night
    var body: some View {
        if let s = night.spots, let a = s.list.first {
            VStack(alignment: .leading, spacing: 0) {
                if s.over { WarnNote(t: "Le feu est terminé. Passez à « Rentrer ».").padding(.bottom, 14) }
                Head(a.inside ? "Vous êtes bien placés" : "Allez vers : \(a.n)")
                Soft(a.inside ? "Restez là, c'est le meilleur endroit pour vous." : a.out ? "Sans contrôle, à l'écart de la foule." : a.map ? "En place vers \(a.etaT), à temps pour le mapping." : a.eta < 0 ? "En place vers \(a.etaT), juste pour le feu." : "Vous risquez de manquer minuit : pensez au plan B.").padding(.top, 8)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) { Text(a.n).font(.display(18)); Spacer(); LevelTag(n: a.level.n, t: a.level.t) }
                    details(a); PlansButton(p: a.inside || a.out ? a.p : a.ep ?? a.p); ReportRow(id: a.id, label: "C'est comment autour de vous ?")
                }.card().padding(.top, 18)
                Sub("Les autres endroits")
                VStack(spacing: 10) { ForEach(s.list.dropFirst()) { x in Fold { HStack { VStack(alignment: .leading, spacing: 2) { Text(x.n).font(.text(18, .bold)); Text("\(x.arc) m de l'Arc").font(.text(15)).foregroundStyle(Color.brume) }; Spacer(); LevelTag(n: x.level.n, t: x.level.t) } } content: { VStack(alignment: .leading, spacing: 12) { details(x); PlansButton(p: x.ep ?? x.p); ReportRow(id: x.id, label: "Vous y êtes ? Signalez l'affluence.") } } } }
                Text("Ne remontez jamais l'avenue à contre-courant. Si ça se comprime, prenez la première rue sur le côté.").padding(.leading, 12).overlay(alignment: .leading) { Rectangle().fill(Color.or).frame(width: 4) }.padding(.top, 24)
            }
        }
    }
    @ViewBuilder private func details(_ x: SpotOption) -> some View {
        Text(x.level.src).font(.text(15)).foregroundStyle(Color.brume)
        Text(x.txt).fixedSize(horizontal: false, vertical: true)
        KPIs(k: [["\(x.arc) m", "de l'Arc"], [x.inside ? "Sur place" : x.walk, x.inside ? "vous y êtes" : "à pied"], [x.out ? "Aucune" : x.inside ? "–" : "~\(x.queue) min", "file au contrôle"]])
        if let e = x.ent, !x.out { Text("Entrée : \(e), angle \(x.id == "s-clemenceau" ? "avenue F.-D.-Roosevelt" : "rue François-Ier").").font(.text(15)).foregroundStyle(Color.brume) }
    }
}

struct HomeView: View {
    @Environment(Night.self) private var night
    var body: some View {
        @Bindable var n = night
        if let h = night.homes, let a = h.list.first {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) { ForEach([("calme", "Moins de monde"), ("rapide", "Plus rapide")], id: \.0) { k, t in let on = night.mode == k; Button { night.mode = k; night.buzz(.light) } label: { Text(t).font(.text(17, .bold)).foregroundStyle(on ? Color.nuit : Color.brume).frame(maxWidth: .infinity, minHeight: 46).background { if on { Capsule().fill(Color.craie) } }.contentShape(Capsule()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) } }.padding(4).background(Color.carte, in: Capsule()).animation(.snappy, value: night.mode)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 0) { Text("Maison vers").font(.text(16)).foregroundStyle(Color.brume); Text(a.home).font(.display(48)).tracking(-2).contentTransition(.numericText()) }
                    Spacer(); VStack(alignment: .trailing, spacing: 0) { Text(a.total).foregroundStyle(Color.brume); Text(compare(h)).font(.text(18, .bold)).foregroundStyle(Color.or) }.padding(.bottom, 7)
                }.padding(.top, 18).animation(.snappy, value: a.home)
                HStack(spacing: 9) { LineBadge(line: a.line, size: 36); Head(a.n) }.padding(.top, 8)
                if h.sim { Soft("Simulation d'un départ à 0 h 10. Le calcul passera en direct après le feu.").padding(.top, 8) }
                VStack(alignment: .leading, spacing: 12) {
                    HStack { LevelTag(n: a.level.n, t: a.level.t); Spacer(); Text("\(a.walk) à pied").foregroundStyle(Color.brume) }
                    Text(a.level.src).font(.text(15)).foregroundStyle(Color.brume); RiskNote(r: a.risk); Text(a.why).fixedSize(horizontal: false, vertical: true); trip(a, h.start)
                    ForEach(a.info, id: \.self) { WarnNote(t: $0) }
                    PlansButton(p: a.p, label: "Y aller avec Plans"); if a.official { ReportRow(id: a.id, label: "Vous voyez la station ? Signalez la file.") }
                }.card().padding(.top, 18)
                if let t = h.trains { TrainsRow(t: t).padding(.top, 26) }
                Sub("Les autres stations")
                VStack(spacing: 10) {
                    ForEach(h.list.dropFirst(), id: \.key) { o in Fold { VStack(alignment: .leading, spacing: 6) { HStack(spacing: 8) { Text(o.n).font(.text(18, .bold)); LineBadge(line: o.line, size: 24); Spacer(); Text(o.home).font(.display(16, false)) }; LevelTag(n: o.level.n, t: o.level.t) } } content: { VStack(alignment: .leading, spacing: 12) { Text(o.why); RiskNote(r: o.risk); trip(o, h.start); PlansButton(p: o.p); if o.official { ReportRow(id: o.id, label: "Signalez la file à cette station.") } } } }
                    ForEach(h.shut, id: \.key) { o in Fold { HStack(spacing: 8) { Text(o.n).font(.text(18, .bold)); LineBadge(line: o.line, size: 24); Spacer(); Text("Fermée").foregroundStyle(Color.lanterne) } } content: { VStack(alignment: .leading, spacing: 12) { Text(o.shut ?? ""); if o.shut?.hasPrefix("Vous") == true { Button("Elle est ouverte, la rétablir") { night.report(o.id, 1) }.buttonStyle(BigButton(ghost: true)) } } } }
                }
            }
        } else if night.homes != nil { VStack(alignment: .leading, spacing: 12) { Head("Aucun métro conseillé pour l'instant"); Text("Marchez vers Porte Dauphine ou Trocadéro : les deux restent ouvertes toute la nuit.") } }
    }
    private func compare(_ h: Homes) -> String { guard h.list.count > 1 else { return "" }; let d = Int((h.list[1].homeM - h.list[0].homeM).rounded()); return abs(d) < 4 ? "comme les autres" : d > 0 ? "\(d) min de mieux" : "\(-d) min de plus" }
    private func color(_ k: String, _ l: String) -> Color { ["walk": Color.or, "queue": .lanterne, "wait": Color(hex: "#5E8797"), "ride": .line(l), "tail": .menthe][k] ?? .trait }
    @ViewBuilder private func trip(_ o: HomeOption, _ start: String) -> some View {
        GeometryReader { g in let sum = o.parts.map(\.m).reduce(0, +), w = g.size.width - CGFloat(o.parts.count - 1) * 3; HStack(spacing: 3) { ForEach(Array(o.parts.enumerated()), id: \.offset) { _, p in RoundedRectangle(cornerRadius: 5).fill(color(p.k, o.line)).frame(width: max(4, w * p.m / max(1, sum))) } } }.frame(height: 20).accessibilityHidden(true)
        FlowText(parts: o.parts.map { ($0.t, color($0.k, o.line)) })
        VStack(alignment: .leading, spacing: 9) {
            line(start, "Partez vers \(o.n)."); line(o.dep, "Ligne \(o.line), direction \(o.dir)\(o.rt ? " (en direct)" : "")"); line(o.off, "\(o.stop). \(o.end)."); line(o.home, "Maison")
        }
        Text(o.last).fixedSize(horizontal: false, vertical: true).font(.text(15)).foregroundStyle(Color.brume)
    }
    private func line(_ h: String, _ t: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 12) { Text(h).font(.display(15, false)).frame(width: 58, alignment: .leading); Text(t).fixedSize(horizontal: false, vertical: true) } }
}
struct FlowText: View {
    let parts: [(String, Color)]
    var body: some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), alignment: .leading)], alignment: .leading, spacing: 4) { ForEach(Array(parts.enumerated()), id: \.offset) { _, p in HStack(spacing: 6) { RoundedRectangle(cornerRadius: 3).fill(p.1).frame(width: 10, height: 10); Text(p.0).font(.text(15)).foregroundStyle(Color.brume) } } } }
}

struct InfoView: View {
    @Environment(Night.self) private var night
    @Environment(\.openURL) private var open
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Head("À savoir")
            Sub("Dynamic Island")
            Text("Avant le 31, vérifiez que tout s'affiche : l'essai fait défiler la soirée en 30 secondes.")
            Button(night.testing ? "Essai en cours…" : "Tester la Dynamic Island") { night.testIsland() }.buttonStyle(BigButton()).disabled(night.testing || night.guiding).padding(.top, 12).accessibilityIdentifier("testIsland")
            Sub("Votre maison")
            Text(night.home != nil ? "Enregistrée sur ce téléphone, nulle part ailleurs." : "Chez vous, appuyez ici avant de partir : le guidage ira jusqu'à la porte.")
            Button(night.home != nil ? "Effacer ma maison" : "Je suis à la maison") { if night.home != nil { night.home = nil; night.say("Maison effacée") } else if let p = night.position { night.home = p; night.say("Maison enregistrée sur ce téléphone") } else { night.location.start(); night.say("Activez d'abord votre position.") } }.buttonStyle(BigButton(ghost: true)).padding(.top, 12)
            Sub("Si vous vous perdez")
            Text("Rendez-vous devant la bouche de métro Victor Hugo. Le réseau peut tomber à minuit : retenez-le. Vos deux iPhone peuvent aussi se retrouver sans réseau.")
            Button(Duo.shared.paired == nil ? "Relier nos deux iPhone" : "Retrouver l'autre iPhone") { night.duoOpen = true }.buttonStyle(BigButton()).padding(.top, 12)
            ShareSpot().padding(.top, 12)
            Sub("Au contrôle")
            item("Interdit :", "verre, alcool, parfum et aérosols, objets coupants, pétards, vélo, trottinette."); item("Prenez :", "petit sac, batterie externe, gants. Il fera autour de 4 °C.")
            Sub("Stations fermées")
            item("Dès 14 h :", "Charles de Gaulle-Étoile, Argentine."); item("Dès 16 h :", "George V, Franklin-Roosevelt, Champs-Élysées-Clemenceau, Concorde, Tuileries, Kléber, Boissière, Iéna, Saint-Philippe-du-Roule."); item("Dès 21 h :", "Passy, Dupleix. À minuit : Ternes."); item("Réouvertures annoncées vers 1 h :", "Étoile, Kléber, George V, Franklin-Roosevelt, Concorde. Ne comptez pas dessus.")
            Sub("Derniers métros")
            item("Victor Hugo, ligne 2 :", "02:12. Ensuite, Porte Dauphine, ouverte toute la nuit, à 8 min à pied."); item("Porte de Vincennes, ligne 1 :", "02:10 environ. Ensuite, bus N11 ou 23 min à pied depuis Nation."); item("Toute la nuit :", "Porte Dauphine, Trocadéro, Alma-Marceau, Nation.")
            Sub("En cas de souci")
            HStack(spacing: 8) { ForEach([("112", "Urgences"), ("17", "Police"), ("15", "Samu"), ("3117", "Métro")], id: \.0) { n, t in Button { if let u = URL(string: "tel:\(n)") { open(u) } } label: { VStack(spacing: 0) { Text(n).font(.display(18)); Text(t).font(.text(14)).foregroundStyle(Color.brume) }.frame(maxWidth: .infinity, minHeight: 64).background(Color.carte2, in: RoundedRectangle(cornerRadius: 16)) }.buttonStyle(.plain) } }
            Sub("L'app")
            item("Position :", night.location.allowed ? night.me.map { "active, à \(Int($0.acc)) m près" + ($0.on ? ", calée sur la rue" : "") + (night.location.blurred ? ". Activez « Position exacte » dans Réglages." : "") } ?? "autorisée, recherche en cours" : "inactive")
            item("Vitesse de marche :", night.speed.map { String(format: "%.1f km/h, mesurée", $0 * 0.06).replacingOccurrences(of: ".", with: ",", range: nil) } ?? "4,4 km/h, puis la vôtre dès que vous marchez")
            item("Métros :", night.view?.live == true ? "en direct" : "horaires prévus du 31"); item("Sans réseau :", "tout le calcul se fait dans l'iPhone. Seul le fond de carte a besoin d'internet.")
            item("Fermetures :", "le risque part des cinq derniers réveillons, puis change en direct selon les annonces, les retards, les trous entre métros, les stations voisines et vos signalements."); item("Affluence :", "aucune source publique ne la mesure en direct. L'app l'estime, puis vos signalements la corrigent.")
            VStack(spacing: 10) {
                if !night.location.allowed { Button("Activer ma position") { if night.location.status == .denied { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } else { night.location.start() } }.buttonStyle(BigButton()) }
                Button(night.preview != nil ? "Quitter l'aperçu" : "Essayer l'app à une autre heure") { if night.preview != nil { night.leavePreview() } else { night.enterPreview() } }.buttonStyle(BigButton(ghost: true))
                Button("Consignes à voix haute : \(night.voice ? "activées" : "coupées")") { night.voice.toggle() }.buttonStyle(BigButton(ghost: true)).accessibilityIdentifier("voice")
                Button("Animations : \(night.effects ? "activées" : "coupées, batterie préservée")") { night.effects.toggle() }.buttonStyle(BigButton(ghost: true))
            }.padding(.top, 14)
            Sub("Sources")
            Text("Métros : [Transitous](https://transitous.org/sources) et Île-de-France Mobilités. Fermetures : RATP, Préfecture de police, Mairie du 8e. Carte : Plans d'Apple. Trajets : © OpenStreetMap. App gratuite et non commerciale, [code source](https://github.com/icheru-off/notre31) sous licence MIT. Contact : [fixit-service.fr](https://fixit-service.fr).").font(.text(16)).foregroundStyle(Color.brume).tint(.or)
        }
    }
    private func item(_ b: String, _ t: String) -> some View { (Text(b).font(.text(18, .bold)) + Text(" " + t)).fixedSize(horizontal: false, vertical: true).padding(.bottom, 9) }
}
