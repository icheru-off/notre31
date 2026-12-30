import SwiftUI
import UIKit

/// Les couleurs d'un moment de la soirée : la plaque, et le fond qui va avec. Mêmes valeurs que le site.
struct Skin: Equatable {
    let plaque, encre, bord, fond, carte, carte2, trait, brume: Color
    init(plaque: String, encre: String, bord: String, fond: String, carte: String, carte2: String, trait: String, brume: String) {
        self.plaque = Color(hex: plaque); self.encre = Color(hex: encre); self.bord = Color(hex: bord); self.fond = Color(hex: fond)
        self.carte = Color(hex: carte); self.carte2 = Color(hex: carte2); self.trait = Color(hex: trait); self.brume = Color(hex: brume)
    }
    static let all: [String: Skin] = [
        "rue": Skin(plaque: "#1C47AE", encre: "#FFFFFF", bord: "#1F7350", fond: "#032215", carte: "#0E3222", carte2: "#1E4332", trait: "#3E6451", brume: "#B5C8BD"),
        "l11": Skin(plaque: "#7F5223", encre: "#FFFFFF", bord: "#5E3B16", fond: "#2A1705", carte: "#3B240F", carte2: "#4D351F", trait: "#70543D", brume: "#CEBFB3"),
        "l2": Skin(plaque: "#1560BD", encre: "#FFFFFF", bord: "#0C458E", fond: "#031B3B", carte: "#0C2A4F", carte2: "#1C3B63", trait: "#3B5C88", brume: "#B4C4D9"),
        "l1": Skin(plaque: "#FFCE00", encre: "#17130A", bord: "#C79F00", fond: "#221B05", carte: "#322910", carte2: "#433A1F", trait: "#645A3D", brume: "#C7C2B4"),
        "l6": Skin(plaque: "#82DC73", encre: "#0E1A0C", bord: "#4FA341", fond: "#0E2112", carte: "#1A301F", carte2: "#2A412E", trait: "#49624E", brume: "#B9C7BB"),
        "l9": Skin(plaque: "#D2D200", encre: "#17170A", bord: "#9C9C00", fond: "#1E1D06", carte: "#2D2B11", carte2: "#3E3C20", trait: "#5E5C3F", brume: "#C4C4B4"),
        "resto": Skin(plaque: "#C4261D", encre: "#FFFFFF", bord: "#E9B44C", fond: "#37090A", carte: "#4B1515", carte2: "#5F2624", trait: "#854642", brume: "#D9BAB8"),
        "gate": Skin(plaque: "#FF7A1A", encre: "#1C0D02", bord: "#C4520A", fond: "#2C1508", carte: "#3E2213", carte2: "#513222", trait: "#745240", brume: "#D1BEB5"),
        "scene": Skin(plaque: "#6A35E0", encre: "#FFFFFF", bord: "#FF5FA2", fond: "#221139", carte: "#311E4D", carte2: "#422E61", trait: "#634E86", brume: "#C6BED6"),
        "maison": Skin(plaque: "#1C47AE", encre: "#FFFFFF", bord: "#1F7350", fond: "#0E193B", carte: "#1A2750", carte2: "#293864", trait: "#475989", brume: "#B9C2DA"),
    ]
    static func of(_ k: String) -> Skin { all[k] ?? all["rue"]! }
}

/// L'ambiance en cours : toute l'interface lit ses couleurs ici.
@Observable final class Look { static let shared = Look(); var name = "rue"; var skin = Skin.of("rue") }

extension Color {
    init(hex: String) {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(.sRGB, red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255, opacity: 1)
    }
    static let email = Color(hex: "#F7F9FA"), noir = Color(hex: "#12131A"), zinc = Color(hex: "#101118"), cobalt = Color(hex: "#1C47AE")
    static let vert = Color(hex: "#5EDB9C"), jaune = Color(hex: "#FFD23F"), orange2 = Color(hex: "#FF9A3D"), rouge = Color(hex: "#FF6257"), rouge2 = Color(hex: "#2A0502"), led = Color(hex: "#FFB52E"), gris = Color(hex: "#B9BDC9")
    static var fond: Color { Look.shared.skin.fond }
    static var carte: Color { Look.shared.skin.carte }
    static var carte2: Color { Look.shared.skin.carte2 }
    static var trait: Color { Look.shared.skin.trait }
    static var brume: Color { Look.shared.skin.brume }
    static func level(_ n: Int) -> Color { [Color.vert, .vert, .jaune, .orange2, .rouge][max(0, min(4, n))] }
    static func line(_ l: String) -> Color { ["1": Color(hex: "#FFCE00"), "2": Color(hex: "#2F7BE0"), "6": Color(hex: "#82DC73"), "9": Color(hex: "#D2D200"), "11": Color(hex: "#A8743A")][l] ?? .gris }
    static func badge(_ l: String) -> Color { l == "2" ? Color(hex: "#1D6FD0") : l == "11" ? Color(hex: "#8D5E2A") : line(l) }
    static func lineText(_ l: String) -> Color { l == "2" || l == "11" ? .white : Color(hex: "#111111") }
}

extension Font {
    static func display(_ s: CGFloat, _ bold: Bool = true) -> Font { .custom(bold ? "N31Display-Bold" : "N31Display-Semi", size: s, relativeTo: .title) }
    static func text(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .custom(w == .bold ? "N31Text-Bold" : w == .semibold ? "N31Text-Semi" : "N31Text-Regular", size: s, relativeTo: .body) }
    static func fixedDisplay(_ s: CGFloat, _ bold: Bool = true) -> Font { .custom(bold ? "N31Display-Bold" : "N31Display-Semi", fixedSize: s) }
    static func fixedText(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .custom(w == .bold ? "N31Text-Bold" : w == .semibold ? "N31Text-Semi" : "N31Text-Regular", fixedSize: s) }
}

/// Pastille de ligne de métro.
struct LineBadge: View {
    let line: String; var size: CGFloat = 28
    var body: some View {
        Text(line).font(.fixedDisplay(size * 0.7)).foregroundStyle(Color.lineText(line)).frame(width: size, height: size).background(Color.badge(line), in: Circle()).accessibilityLabel("Ligne \(line)")
    }
}

/// Tôle émaillée : liseré, filet, émail et reflet.
struct Enamel: View {
    let face: Color, ink: Color, edge: Color; var radius: CGFloat = 11; var edgeWidth: CGFloat = 4; var gloss = true
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(edge)
            RoundedRectangle(cornerRadius: max(2, radius - edgeWidth), style: .continuous).fill(ink).padding(edgeWidth)
            RoundedRectangle(cornerRadius: max(2, radius - edgeWidth - 1.5), style: .continuous).fill(face)
                .overlay { if gloss { Gloss().fill(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom)) } }
                .clipShape(RoundedRectangle(cornerRadius: max(2, radius - edgeWidth - 1.5), style: .continuous)).padding(edgeWidth + 2)
        }
    }
    private struct Gloss: Shape { func path(in r: CGRect) -> Path { Path { p in p.move(to: r.origin); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.24)); p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.42)); p.closeSubpath() } } }
}

/// Le nom écrit sur la plaque : en capitales pour une rue, à la plus grande taille qui tient sur deux lignes.
struct PlaqueName: View {
    let name: String, caps: Bool, width: CGFloat, height: CGFloat; var top: CGFloat = 62
    private var shown: String { caps ? name.uppercased(with: Locale(identifier: "fr_FR")) : name }
    private static let known = NSCache<NSString, NSNumber>()        // une mesure par plaque suffit
    private var size: CGFloat {
        let key: NSString = "\(shown)|\(Int(width))|\(Int(height))|\(Int(top))" as NSString
        if let s = Self.known.object(forKey: key) { return CGFloat(s.doubleValue) }
        let s = measure(); Self.known.setObject(NSNumber(value: Double(s)), forKey: key); return s
    }
    private func measure() -> CGFloat {
        let steps: [CGFloat] = [62, 56, 50, 46, 42, 38, 35, 32, 29, 26, 23, 20, 18, 16]
        for s in steps where s <= top {
            guard let f = UIFont(name: "N31Display-Bold", size: s) else { return min(top, 30) }
            let r = (shown as NSString).boundingRect(with: CGSize(width: width, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: f], context: nil)
            let lines = Int((r.height / f.lineHeight).rounded()), word = shown.split(separator: " ").map { (String($0) as NSString).size(withAttributes: [.font: f]).width }.max() ?? 0
            if r.height <= height + 1, word <= width, lines < 2 || s <= 42 { return s }
        }
        return 16
    }
    private var text: Text {
        guard caps, let r = shown.range(of: "\u{00a0}IER") else { return Text(shown) }        // Pierre Ier, comme sur les vraies plaques
        return Text(String(shown[..<r.lowerBound]) + "\u{00a0}I") + Text("ER").font(.fixedDisplay(size * 0.56)).baselineOffset(size * 0.28) + Text(String(shown[r.upperBound...]))
    }
    var body: some View { text.font(.fixedDisplay(size)).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading) }
}

/// La soirée entière, à l'échelle du temps : une couleur par étape, un repère pour maintenant.
struct Ribbon: View {
    let at: Double, index: Int; var height: CGFloat = 12; var dot: CGFloat = 22; var round = false
    static let steps: [(Double, Color)] = [(38, "#A8743A"), (4, "#A8743A"), (3, "#2F7BE0"), (22, "#2F7BE0"), (103, "#E2362B"), (25, "#F4F6F8"), (25, "#FF7A1A"), (68, "#8A5BFF"), (23, "#8A5BFF"), (39, "#F4F6F8"), (34, "#2F7BE0"), (6, "#FFCE00"), (20, "#4C7BF0")].map { (Double($0.0), Color(hex: $0.1)) }
    var body: some View {
        GeometryReader { g in
            let w: CGFloat = g.size.width
            ZStack(alignment: .leading) {
                HStack(spacing: 0) { ForEach(0..<Self.steps.count, id: \.self) { i in Rectangle().fill(Self.steps[i].1).opacity(i > index ? 0.42 : 1).frame(width: w * CGFloat(Self.steps[i].0 / 410)) } }
                    .frame(height: height).background(Color.zinc).clipShape(RoundedRectangle(cornerRadius: round ? height / 2 : 0))
                Circle().fill(Color.email).overlay(Circle().strokeBorder(Color.noir, lineWidth: dot * 0.24)).frame(width: dot, height: dot).background(Circle().fill(Color.email).padding(-2.5)).offset(x: max(3, min(w - dot - 3, w * CGFloat(min(1, max(0, at))) - dot / 2)))
            }.frame(height: g.size.height)
        }
        .frame(height: height).accessibilityElement().accessibilityLabel("Étape \(index + 1) sur \(Self.steps.count)")
    }
}
