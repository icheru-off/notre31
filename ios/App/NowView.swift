import SwiftUI

struct NowView: View {
    @Environment(Night.self) private var night
    let v: NightView
    private var guiding: Bool { v.guide || night.preview != nil }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                if !guiding {
                    Lede("L'app vous guide de Jourdain à la maison et recalcule tout en direct. La Dynamic Island prend le relais écran verrouillé.")
                    Button("Commencer la soirée") { night.start() }.buttonStyle(BigButton(tall: true)).accessibilityIdentifier("start")
                }
                if let c = v.count { BigCount(c: c) }
                if let p = v.progress { RideBar(p: p, line: v.line ?? "2") }
                ForEach(v.warn, id: \.self) { WarnNote(t: $0) }
                if !v.kpi.isEmpty { KPIs(k: v.kpi) }
                HStack(spacing: 9) {
                    if guiding { Button(v.main) { night.main() }.buttonStyle(BigButton()).accessibilityIdentifier("main") }
                    if let t = v.target { PlansButton(p: t).frame(maxWidth: guiding ? 132 : .infinity) }
                }
                if !v.body.isEmpty { Lede(v.body) }
                if !v.then.isEmpty { Soft(v.then) }
                HStack(spacing: 6) {
                    if v.index > 0, guiding { LinkButton("Retour") { night.back() } }
                    LinkButton("Se retrouver") { night.duoOpen = true }.accessibilityIdentifier("duo")
                    LinkButton("Un imprévu ?") { night.openTroubles() }.accessibilityIdentifier("trouble")
                }
                if night.home == nil, !v.guide, night.position != nil { HomeCard() }
            }
            if let d = v.dinner { dinner(d) }
            if let s = v.spot { VStack(alignment: .leading, spacing: 12) { Section2("Affluence") { LevelTag(n: s.level.n, t: s.level.t) }; Small(s.level.src); ReportRow(id: s.id, label: "C'est comment autour de vous ?") } }
            if let s = v.station { VStack(alignment: .leading, spacing: 12) { Section2(s.n, line: s.line) { LevelTag(n: s.level.n, t: s.level.t) }; RiskNote(r: s.risk); Small(s.last) } }
            if let t = v.trains { TrainsRow(t: t).padding(.top, 22) }
            chain
            if v.guide { LinkButton("Quitter le guidage") { night.stop() }.padding(.top, 10) }
        }
    }
    private func span(_ m: Int) -> String { m < 60 ? "\(m) min" : "\(m / 60) h \(String(format: "%02d", m % 60))" }
    private func dinner(_ d: Dinner) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Section2("Si vous partez à…") { LevelTag(n: d.crowdN, t: d.crowd) }
            ForEach(Array(d.scen.enumerated()), id: \.offset) { i, s in
                if i > 0 { Rectangle().fill(Color.carte2).frame(height: 1.5) }
                HStack(alignment: .firstTextBaseline, spacing: 12) { Text(s.leave).font(.display(26)); Text("en place \(s.place)"); Spacer(minLength: 4); Text(s.margin > 0 ? span(s.margin) + " de marge" : "trop tard").font(.text(15.5, .bold)).foregroundStyle(s.margin < 8 ? Color.rouge : Color.vert) }.lineLimit(1).minimumScaleFactor(0.8).padding(.vertical, 10)
            }
            Small("À table depuis \(d.since). La file au contrôle, qui s'allonge avec l'heure, est déjà comptée.").padding(.top, 6)
        }
    }

    // MARK: la soirée, dessinée comme un plan de ligne
    private var chain: some View {
        VStack(alignment: .leading, spacing: 0) {
            Section2("Votre soirée, recalculée")
            if let m = v.margin { marginNote(m) }
            ForEach(v.chain) { s in row(s) }
            row(Step(id: "maison", t: "Maison", c: "#F7F9FA", state: "next", how: "", at: v.homeAt, dur: "", drift: 0), last: true)
        }
    }
    private func marginNote(_ m: Int) -> some View {
        let c: Color = m < 8 ? .rouge : m < 25 ? .jaune : .vert, tail: String = "de marge avant le mapping" + (v.leaveAt != nil ? ". Dernier départ du resto : \(v.latest)" : "")
        return HStack(alignment: .firstTextBaseline, spacing: 10) { Text(m > 0 ? span(m) : "Aucune").font(.display(36)).foregroundStyle(c).fixedSize(); Text(tail).fixedSize(horizontal: false, vertical: true) }.padding(.bottom, 16)
    }
    private func note(_ s: Step) -> String {
        if s.state == "done" { return s.dur.isEmpty ? "Fait" : "Fait en \(s.dur)" }
        return [s.dur == "0 min" ? "" : s.dur, s.how == "direct" ? "métro en direct" : s.how == "estimé" ? "selon la foule" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    private func drift(_ s: Step) -> Text {
        guard s.state != "done", abs(s.drift) >= 4 else { return Text("") }
        return Text("  \(s.drift > 0 ? "+" : "−")\(abs(s.drift)) min").font(.text(15, .bold)).foregroundStyle(s.drift > 0 ? Color.rouge : Color.vert)
    }
    private func row(_ s: Step, last: Bool = false) -> some View {
        let now = s.state == "now", c = Color(hex: s.c)
        return HStack(alignment: .top, spacing: 12) {
            Text(s.at).font(.display(24)).lineLimit(1).fixedSize().frame(width: 52, alignment: .trailing)
            ZStack(alignment: .top) {
                if !last { Rectangle().fill(c).frame(width: 10).padding(.top, 12).padding(.bottom, -14) }
                Circle().fill(now ? Color.email : Color.fond).overlay(Circle().strokeBorder(c, lineWidth: 5)).frame(width: 22, height: 22).background(Circle().fill(Color.email).padding(now ? -3 : 0).opacity(now ? 1 : 0)).padding(.top, 1)
            }.frame(width: 22)
            VStack(alignment: .leading, spacing: 0) {
                (Text(s.t).font(.text(18, now ? .bold : .regular)) + drift(s)).fixedSize(horizontal: false, vertical: true)
                Text(note(s)).font(.text(15)).foregroundStyle(Color.brume)
            }.padding(.bottom, last ? 0 : 14)
            Spacer(minLength: 0)
        }.opacity(s.state == "done" ? 0.5 : 1).accessibilityElement(children: .combine)
    }
}

/// Avant de partir : une seule question, sinon le guidage s'arrête à la dernière station.
struct HomeCard: View {
    @Environment(Night.self) private var night
    var body: some View {
        HStack(spacing: 12) {
            Text("31").font(.fixedDisplay(24)).foregroundStyle(.white).frame(width: 46, height: 46).background { Enamel(face: .cobalt, ink: .white, edge: Skin.of("maison").bord, radius: 8, edgeWidth: 3) }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) { Text("Vous êtes à la maison ?").font(.text(17, .bold)); Text("Pour être guidés jusqu'à la porte").font(.text(15)).foregroundStyle(Color.brume) }.lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            Button("Oui") { if let p = night.position { night.home = p; night.say("Maison enregistrée sur ce téléphone"); night.buzz(.success) } }.font(.text(17, .bold)).foregroundStyle(Color.noir).padding(.horizontal, 18).frame(height: 44).background(Color.email, in: RoundedRectangle(cornerRadius: 10)).buttonStyle(Press()).accessibilityLabel("Oui, enregistrer ma maison").accessibilityIdentifier("setHome")
        }.padding(12).background(Color.carte, in: RoundedRectangle(cornerRadius: 13))
    }
}

struct TroubleView: View {
    @Environment(Night.self) private var night
    @Environment(\.openURL) private var open
    let sheet: Night.Sheet
    var body: some View {
        switch sheet {
        case .list(let l):
            VStack(alignment: .leading, spacing: 0) {
                ForEach(l) { t in Button { night.solve(t.k) } label: { line(t.t, nil) }.buttonStyle(Press()).accessibilityIdentifier("t-\(t.k)") }
                Rectangle().fill(Color.carte2).frame(height: 1.5)
                Button("Fermer") { night.sheet = nil }.buttonStyle(BigButton(ghost: true)).padding(.top, 16).accessibilityIdentifier("close")
            }
        case .solution(let s):
            VStack(alignment: .leading, spacing: 14) {
                Lede(s.body)
                if !s.opts.isEmpty { VStack(spacing: 0) { ForEach(s.opts) { o in Button { if let u = URL(string: "https://maps.apple.com/?daddr=\(o.p[0]),\(o.p[1])&dirflg=w") { open(u) } } label: { line(o.n, o.sub) }.buttonStyle(Press()) }; Rectangle().fill(Color.carte2).frame(height: 1.5) } }
                if s.share { Button("Retrouver l'autre iPhone") { night.duoOpen = true }.buttonStyle(BigButton()); ShareSpot() }
                if let t = s.tel, let u = URL(string: "tel:\(t)") { Button("Appeler Mr Zhang") { open(u) }.buttonStyle(BigButton(ghost: true)) }
                Button(night.guiding ? "Reprendre le guidage" : "Fermer") { night.sheet = nil }.buttonStyle(BigButton(ghost: s.share)).accessibilityIdentifier("close")
            }
        }
    }
    private func line(_ a: String, _ b: String?) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.carte2).frame(height: 1.5)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) { Text(a).font(b == nil ? .text(18, .semibold) : .display(26)); if let b { Text(b).font(.text(16)).foregroundStyle(Color.brume) } }.multilineTextAlignment(.leading)
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.brume)
            }.frame(maxWidth: .infinity, minHeight: 60).contentShape(Rectangle())
        }
    }
}
struct ShareSpot: View {
    @Environment(Night.self) private var night
    var body: some View {
        if let p = night.position, let u = URL(string: "https://maps.apple.com/?ll=\(p[0]),\(p[1])&q=Je%20suis%20ici") { ShareLink(item: u, message: Text("Je suis ici")) { Text("Envoyer ma position") }.buttonStyle(BigButton(ghost: true)) }
        else { Button("Envoyer ma position") { night.location.start(); night.say("Activez d'abord votre position.") }.buttonStyle(BigButton(ghost: true)) }
    }
}
