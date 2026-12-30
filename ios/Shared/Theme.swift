import SwiftUI

extension Color {
    init(hex: String) {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(.sRGB, red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255, opacity: 1)
    }
    static let nuit = Color(hex: "#0A2533"), fond = Color(hex: "#0E2E3F"), carte = Color(hex: "#143B4E"), carte2 = Color(hex: "#1B495E")
    static let trait = Color(hex: "#2A5D74"), craie = Color(hex: "#F3F8F7"), brume = Color(hex: "#A9C6D0"), or = Color(hex: "#FFCB6B"), or2 = Color(hex: "#3A2A08")
    static let lanterne = Color(hex: "#FF6A55"), menthe = Color(hex: "#76E6B9"), ambre = Color(hex: "#FF9A5C")
    static func level(_ n: Int) -> Color { [Color.menthe, .menthe, .or, .ambre, .lanterne][max(0, min(4, n))] }
    static func line(_ l: String) -> Color { ["1": Color(hex: "#FFCE00"), "2": Color(hex: "#1D77D0"), "6": Color(hex: "#82DC73"), "9": Color(hex: "#D2D200"), "11": Color(hex: "#8D5E2A")][l] ?? .trait }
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
        Text(line).font(.fixedDisplay(size * 0.5)).foregroundStyle(Color.lineText(line)).frame(width: size, height: size).background(Color.line(line), in: Circle()).accessibilityLabel("Ligne \(line)")
    }
}

/// La soirée dessinée comme une ligne de métro : signature de l'app, du site et du PDF.
struct NightLine: View {
    let index: Int, total: Int, progress: Double
    var colors: [Color] = NightLine.steps
    static let steps = ["#8D5E2A", "#8D5E2A", "#1D77D0", "#1D77D0", "#FF6A55", "#FFCB6B", "#FFCB6B", "#FFCB6B", "#FF6A55", "#FFCB6B", "#1D77D0", "#FFCE00", "#76E6B9"].map { Color(hex: $0) }
    var body: some View {
        GeometryReader { g in track(g.size.width - 26, g.size.height / 2) }
            .frame(height: 18).accessibilityElement().accessibilityLabel("Étape \(index + 1) sur \(total)")
    }
    private var ratio: CGFloat {
        guard total > 1 else { return 0 }
        let p: Double = min(0.98, max(0, progress)), k: Double = (Double(index) + p) / Double(total - 1)
        return CGFloat(min(1, k))
    }
    private func track(_ w: CGFloat, _ y: CGFloat) -> some View {
        let k: CGFloat = ratio
        return ZStack(alignment: .topLeading) {
            Capsule().fill(Color.trait).frame(width: w, height: 5).offset(x: 13, y: y - 2.5)
            Capsule().fill(Color.or).frame(width: max(0, w * k), height: 5).offset(x: 13, y: y - 2.5)
            ForEach(0..<total, id: \.self) { i in stop(i, w).offset(y: y - 5) }
            train.offset(x: 13 + w * k - 17, y: y - 8.5)
        }
    }
    private func stop(_ i: Int, _ w: CGFloat) -> some View {
        let done: Bool = i < index, ring: Color = done ? Color.or : colors[i % colors.count], x: CGFloat = 8 + w * CGFloat(i) / CGFloat(max(1, total - 1))
        return Circle().fill(done ? Color.or : Color.nuit).overlay(Circle().strokeBorder(ring, lineWidth: 2.5)).frame(width: 10, height: 10).offset(x: x)
    }
    private var train: some View {
        HStack(spacing: 2) { ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 1).fill(Color(hex: "#1D77D0")).frame(width: 5, height: 4) } }
            .frame(width: 30, height: 13).background(Color.craie, in: RoundedRectangle(cornerRadius: 5)).padding(2).background(Color.nuit, in: RoundedRectangle(cornerRadius: 7))
    }
}
