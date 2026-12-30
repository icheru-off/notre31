import SwiftUI

struct NowView: View {
    @Environment(Night.self) private var night
    let v: NightView
    private var guiding: Bool { v.guide || night.preview != nil }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !v.guide && night.preview == nil {
                VStack(alignment: .leading, spacing: 10) {
                    Head("Prêts pour la soirée ?")
                    Soft("L'app vous guide étape par étape, de Jourdain à la maison, et recalcule tout en direct. La Dynamic Island prend le relais écran verrouillé.")
                    Button("Commencer la soirée") { night.start() }.buttonStyle(BigButton(tall: true)).padding(.top, 8).accessibilityIdentifier("start")
                }.padding(.bottom, 26)
            }
            if night.home == nil, !v.guide, night.position != nil { HomeCard().padding(.bottom, 22) }
            NightLine(index: v.index, total: v.total, progress: v.progress ?? 0.5).animation(.spring(duration: 0.8), value: v.index).padding(.horizontal, -8).padding(.bottom, 20)
            hero
            ForEach(v.warn, id: \.self) { WarnNote(t: $0).padding(.top, 14) }
            if !v.kpi.isEmpty { KPIs(k: v.kpi).padding(.top, 16) }
            if let d = v.dinner { dinner(d).padding(.top, 20) }
            if let s = v.spot { VStack(alignment: .leading, spacing: 10) { HStack { Text("Affluence").font(.display(18)); Spacer(); LevelTag(n: s.level.n, t: s.level.t) }; Text(s.level.src).font(.text(15)).foregroundStyle(Color.brume); ReportRow(id: s.id, label: "C'est comment autour de vous ?") }.card().padding(.top, 18) }
            if let s = v.station { VStack(alignment: .leading, spacing: 11) { HStack(spacing: 9) { LineBadge(line: s.line, size: 30); Text(s.n).font(.display(18)); Spacer(); LevelTag(n: s.level.n, t: s.level.t) }; RiskNote(r: s.risk); Text(s.last).font(.text(15)).foregroundStyle(Color.brume) }.card().padding(.top, 18) }
            HStack(spacing: 10) {
                if guiding { Button(v.main) { night.main() }.buttonStyle(BigButton()).accessibilityIdentifier("main") }
                if let t = v.target { PlansButton(p: t).frame(maxWidth: guiding ? 142 : .infinity) }
            }.padding(.top, 20)
            HStack(spacing: 20) {
                if v.index > 0, guiding { Button("Retour") { night.back() }.foregroundStyle(Color.brume) }
                Button("Se retrouver") { night.duoOpen = true }.foregroundStyle(Color.or).accessibilityIdentifier("duo")
                Button("Un imprévu ?") { night.openTroubles() }.foregroundStyle(Color.lanterne).accessibilityIdentifier("trouble")
            }.font(.text(17)).underline().frame(maxWidth: .infinity, minHeight: 48).padding(.top, 8)
            if let t = v.trains { TrainsRow(t: t).padding(.top, 20) }
            chain
            if v.guide { Button("Quitter le guidage") { night.stop() }.font(.text(17)).underline().foregroundStyle(Color.brume).frame(maxWidth: .infinity, minHeight: 48).padding(.top, 12) }
        }
    }

    @ViewBuilder private var hero: some View {
        if v.mood == "dinner" {
            ZStack(alignment: .top) { DinnerView(); Text(v.title).font(.display(34)).tracking(-1.4).multilineTextAlignment(.center).padding(.top, 100) }.frame(height: 284).padding(.horizontal, -20)
            if let c = v.count { BigCount(c: c).padding(.top, 14) }
            Text(v.body).padding(.top, 12).fixedSize(horizontal: false, vertical: true)
        } else if v.mood == "fire" {
            ZStack(alignment: .top) {
                FireworksView(mode: v.count == nil ? .fire : v.count!.to < -1 ? .wait : .mapping)
                Group { if let c = v.count { BigCount(c: c, size: 60, stacked: true) } else { Text(v.title.replacingOccurrences(of: " 2027", with: "\n2027")).font(.display(36)).tracking(-1.5).multilineTextAlignment(.center).shadow(color: .fond, radius: 0, y: 2) } }.padding(.top, 14).allowsHitTesting(false)
            }.frame(height: 330).padding(.horizontal, -20)
            if v.count != nil { Head(v.title).padding(.top, 14) }
            Text(v.body).padding(.top, 10).fixedSize(horizontal: false, vertical: true)
        } else if let t = v.turn {
            HStack(spacing: 17) {
                Image(systemName: t.icon == "join" ? "mappin" : "arrow.up").font(.system(size: 36, weight: .bold)).foregroundStyle(Color.or2).rotationEffect(.degrees(t.icon == "join" ? 0 : t.deg)).frame(width: 84, height: 84).background(Color.or, in: Circle()).animation(.spring(duration: 0.6, bounce: 0.35), value: t.deg)
                VStack(alignment: .leading, spacing: 2) { Text(t.over).font(.text(19, .bold)).foregroundStyle(Color.or).contentTransition(.numericText()); Head(t.text) }
            }.accessibilityElement(children: .combine).animation(.snappy, value: t.over)
            if !v.then.isEmpty { Soft(v.then).padding(.top, 12) }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if v.title.hasPrefix("Ligne "), let i = v.title.firstIndex(of: ",") { let l = String(v.title[v.title.index(v.title.startIndex, offsetBy: 6)..<i]); LineBadge(line: l, size: 36).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 9 }; Head(rest(after: i)) } else { Head(v.title) }
            }
            if let c = v.count { BigCount(c: c).padding(.top, 14) }
            if let p = v.progress { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Color.trait); Capsule().fill(Color.line(v.line ?? "2")).frame(width: max(12, g.size.width * p)) } }.frame(height: 12).padding(.top, 16).animation(.linear(duration: 1), value: p) }
            if !v.body.isEmpty { Text(v.body).padding(.top, 12).fixedSize(horizontal: false, vertical: true) }
            if !v.then.isEmpty { Soft(v.then).padding(.top, 10) }
        }
    }
    private func rest(after i: String.Index) -> String { let r = String(v.title[v.title.index(i, offsetBy: 2)...]); return r.prefix(1).uppercased() + String(r.dropFirst()) }
    private func span(_ m: Int) -> String { m < 60 ? "\(m) min" : "\(m / 60) h \(String(format: "%02d", m % 60))" }
    private func dinner(_ d: Dinner) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text("Si vous partez à…").font(.display(18)); Spacer(); LevelTag(n: d.crowdN, t: d.crowd) }.padding(.bottom, 6)
            ForEach(Array(d.scen.enumerated()), id: \.offset) { i, s in
                HStack(alignment: .firstTextBaseline) { Text(s.leave).font(.display(16, false)).foregroundStyle(i == 0 ? Color.or : Color.craie).frame(width: 64, alignment: .leading); Text("en place \(s.place)").font(.text(16)); Spacer(); Text(s.margin > 0 ? span(s.margin) + " de marge" : "trop tard").font(.text(14, .bold)).foregroundStyle(s.margin < 8 ? Color.lanterne : Color.menthe) }.lineLimit(1).minimumScaleFactor(0.8).padding(.vertical, 10)
                if i < d.scen.count - 1 { Rectangle().fill(Color.trait).frame(height: 1) }
            }
            Text("À table depuis \(d.since). La file au contrôle, qui s'allonge avec l'heure, est déjà comptée.").font(.text(15)).foregroundStyle(Color.brume).padding(.top, 6)
        }.card()
    }
    private var chain: some View {
        VStack(alignment: .leading, spacing: 0) {
            Sub("Votre soirée, recalculée")
            if let m = v.margin { marginNote(m) }
            ForEach(Array(v.chain.enumerated()), id: \.element.id) { _, s in row(s) }
            row(Step(id: "maison", t: "Maison", c: "#76E6B9", state: "next", how: "", at: v.homeAt, dur: "", drift: 0), last: true)
        }
    }
    private func marginNote(_ m: Int) -> some View {
        let tail: String = " de marge avant le mapping" + (v.leaveAt != nil ? ". Dernier départ du resto : \(v.latest)" : ""), c: Color = m < 8 ? .lanterne : m < 25 ? .or : .menthe
        return (Text(m > 0 ? span(m) : "Aucune").font(.display(16)) + Text(tail)).padding(.leading, 12).overlay(alignment: .leading) { Rectangle().fill(c).frame(width: 4) }.padding(.bottom, 16)
    }
    private func note(_ s: Step) -> String {
        if s.state == "done" { return s.dur.isEmpty ? "Fait" : "Fait en \(s.dur)" }
        return [s.dur == "0 min" ? "" : s.dur, s.how == "direct" ? "métro en direct" : s.how == "estimé" ? "selon la foule" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    private func drift(_ s: Step) -> Text {
        guard s.state != "done", abs(s.drift) >= 4 else { return Text("") }
        return Text("  \(s.drift > 0 ? "+" : "−")\(abs(s.drift)) min").font(.text(14, .bold)).foregroundStyle(s.drift > 0 ? Color.lanterne : Color.menthe)
    }
    private func row(_ s: Step, last: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack(alignment: .top) {
                if !last { Rectangle().fill(Color(hex: s.c)).frame(width: 7).padding(.top, 12) }
                Circle().fill(s.state == "now" ? Color.or : Color.fond).overlay(Circle().strokeBorder(s.state == "now" ? Color.craie : Color(hex: s.c), lineWidth: 5)).frame(width: 22, height: 22).padding(.top, 2)
            }.frame(width: 24)
            VStack(alignment: .leading, spacing: 0) {
                (Text(s.at).font(.display(15, false)) + Text("  " + s.t).font(.text(18)) + drift(s)).fixedSize(horizontal: false, vertical: true)
                Text(note(s)).font(.text(15)).foregroundStyle(Color.brume)
            }.padding(.bottom, 16)
        }.opacity(s.state == "done" ? 0.55 : 1).accessibilityElement(children: .combine)
    }
}

/// Avant de partir : une seule question, sinon le guidage s'arrête à la dernière station.
struct HomeCard: View {
    @Environment(Night.self) private var night
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) { Text("Vous êtes à la maison ?").font(.text(17, .bold)); Text("Pour être guidés jusqu'à la porte").font(.text(15)).foregroundStyle(Color.brume) }.lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button("Oui") { if let p = night.position { night.home = p; night.say("Maison enregistrée sur ce téléphone"); night.buzz(.success) } }.font(.text(16, .bold)).foregroundStyle(Color.or2).padding(.horizontal, 20).frame(height: 42).background(Color.or, in: Capsule()).buttonStyle(.plain).accessibilityLabel("Oui, enregistrer ma maison").accessibilityIdentifier("setHome")
        }.card()
    }
}

struct TroubleView: View {
    @Environment(Night.self) private var night
    @Environment(\.openURL) private var open
    let sheet: Night.Sheet
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) { Head(title); Spacer(); Button { night.sheet = nil } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).frame(width: 46, height: 46).background(Color.carte2, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Fermer").accessibilityIdentifier("close") }
            switch sheet {
            case .list(let l):
                Soft("Dites ce qui se passe, l'app refait le plan.")
                ForEach(l) { t in Button { night.solve(t.k) } label: { Text(t.t).font(.text(18, .semibold)).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading).padding(.horizontal, 18).background(Color.carte2, in: RoundedRectangle(cornerRadius: 18)) }.buttonStyle(.plain).accessibilityIdentifier("t-\(t.k)") }
            case .solution(let s):
                Text(s.body).fixedSize(horizontal: false, vertical: true)
                ForEach(s.opts) { o in Button { if let u = URL(string: "https://maps.apple.com/?daddr=\(o.p[0]),\(o.p[1])&dirflg=w") { open(u) } } label: { HStack { VStack(alignment: .leading) { Text(o.n).font(.display(17)); Text(o.sub).font(.text(16)).foregroundStyle(Color.brume) }; Spacer(); Image(systemName: "arrow.triangle.turn.up.right.circle.fill").font(.system(size: 26)).foregroundStyle(Color.or) }.padding(16).background(Color.carte2, in: RoundedRectangle(cornerRadius: 18)) }.buttonStyle(.plain) }
                if s.share { Button("Retrouver l'autre iPhone") { night.duoOpen = true }.buttonStyle(BigButton()); ShareSpot() }
                if let t = s.tel, let u = URL(string: "tel:\(t)") { Button("Appeler Mr Zhang") { open(u) }.buttonStyle(BigButton(ghost: true)) }
                Button(night.guiding ? "Reprendre le guidage" : "Fermer") { night.sheet = nil }.buttonStyle(BigButton())
            }
        }
    }
    private var title: String { if case .solution(let s) = sheet { return s.title }; return "Un imprévu ?" }
}
struct ShareSpot: View {
    @Environment(Night.self) private var night
    var body: some View {
        if let p = night.position, let u = URL(string: "https://maps.apple.com/?ll=\(p[0]),\(p[1])&q=Je%20suis%20ici") { ShareLink(item: u, message: Text("Je suis ici")) { Text("Envoyer ma position") }.buttonStyle(BigButton(ghost: true)) }
        else { Button("Envoyer ma position") { night.location.start(); night.say("Activez d'abord votre position.") }.buttonStyle(BigButton(ghost: true)) }
    }
}
