import SwiftUI

extension Color {
    init(hex: String) {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(.sRGB, red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255, opacity: 1)
    }
    static let fond = Color(hex: "#0A0A10"), tuile = Color(hex: "#1B1C27"), rail = Color(hex: "#34364A"), doux = Color(hex: "#B4B6C6"), clair = Color(hex: "#E4E5EE")
    static let bleu = Color(hex: "#2B5CFF"), menthe = Color(hex: "#3DF0A6"), ambre = Color(hex: "#FFC53D"), corail = Color(hex: "#FF4655"), feu = Color(hex: "#FF8A3D"), violet = Color(hex: "#5B2BE8"), rose = Color(hex: "#FF5FA2")
    static func level(_ n: Int) -> Color { [Color.menthe, .menthe, .ambre, .feu, .corail][max(0, min(4, n))] }
    /// Trait de la ligne sur la carte sombre.
    static func line(_ l: String) -> Color { ["1": Color(hex: "#FFCE00"), "2": Color(hex: "#5D83FF"), "6": Color(hex: "#82DC73"), "9": Color(hex: "#D2D200"), "11": Color(hex: "#C08A4E")][l] ?? .doux }
    static func badge(_ l: String) -> Color { l == "2" ? .bleu : l == "11" ? Color(hex: "#8F5F2C") : line(l) }
    static func lineText(_ l: String) -> Color { l == "2" || l == "11" ? .white : .fond }
}

/// Les couleurs d'une tuile : le fond, l'encre, le texte doux et le rail d'une jauge. Mêmes valeurs que le site.
struct Tint: Equatable {
    let bg, ink, soft, rail: Color
    init(_ bg: String, _ ink: String, _ soft: String, _ rail: String) { self.bg = Color(hex: bg); self.ink = Color(hex: ink); self.soft = Color(hex: soft); self.rail = Color(hex: rail) }
    static let all: [String: Tint] = [
        "dark": Tint("#1B1C27", "#FFFFFF", "#B4B6C6", "#34364A"), "white": Tint("#FFFFFF", "#0A0A10", "#3B3C4C", "#DCDDE8"), "map": Tint("#1B1C24", "#FFFFFF", "#B4B6C6", "#34364A"),
        "violet": Tint("#5B2BE8", "#FFFFFF", "#E3DAFF", "#7C55F0"), "lilac": Tint("#C9B8FF", "#1B0B4B", "#33206F", "#AD97F2"), "blue": Tint("#2B5CFF", "#FFFFFF", "#DCE5FF", "#5A80FF"),
        "mint": Tint("#3DF0A6", "#05261A", "#0B4430", "#1FC584"), "amber": Tint("#FFC53D", "#2A1600", "#4F3000", "#E0A51C"), "coral": Tint("#FF4655", "#FFFFFF", "#FFE3E5", "#FF7A85"),
        "orange": Tint("#FF8A3D", "#2B1000", "#4F2205", "#E06F22"), "pink": Tint("#FF5FA2", "#2E0317", "#570A2F", "#F03C88"),
        "l1": Tint("#FFCE00", "#241B00", "#4A3900", "#DDB200"), "l6": Tint("#82DC73", "#08250A", "#164418", "#5DBD4D"), "l9": Tint("#D2D200", "#222200", "#454500", "#B0B000"), "l11": Tint("#8F5F2C", "#FFFFFF", "#FBEBDA", "#B07E48"),
    ]
    static func of(_ k: String?) -> Tint { all[k ?? "dark"] ?? all["dark"]! }
    /// Couleur de la tuile principale pour une ambiance du moteur.
    static func mood(_ skin: String) -> Tint { of(["rue": "blue", "l2": "blue", "l11": "l11", "l1": "l1", "l6": "l6", "l9": "l9", "resto": "amber", "gate": "orange", "scene": "violet", "maison": "amber"][skin] ?? "violet") }
}

extension Font {
    enum Poids: String { case medium = "N31Geist-Medium", semi = "N31Geist-Semi", bold = "N31Geist-Bold" }
    /// Taille fixe : dans une tuile de hauteur donnée, le texte ne doit pas grandir.
    static func n(_ s: CGFloat, _ p: Poids = .bold) -> Font { .custom(p.rawValue, fixedSize: s) }
    /// Texte à lire : suit la taille choisie dans Réglages.
    static func t(_ s: CGFloat, _ p: Poids = .medium) -> Font { .custom(p.rawValue, size: s, relativeTo: .body) }
}
extension Text {
    /// Gros chiffre ou titre, lettres serrées.
    func gros(_ s: CGFloat, _ k: CGFloat = 0.045) -> Text { font(.n(s)).tracking(-s * k) }
}

/// Pastille de ligne de métro.
struct LineBadge: View {
    let line: String; var size: CGFloat = 28; var white = false
    var body: some View {
        Text(line).font(.n(size * 0.57)).tracking(-size * 0.03).foregroundStyle(white ? (line == "2" ? Color(hex: "#1746C9") : line == "11" ? Color(hex: "#6E4517") : .fond) : Color.lineText(line)).frame(width: size, height: size).background(white ? Color.white : Color.badge(line), in: Circle()).accessibilityLabel("Ligne \(line)")
    }
}
