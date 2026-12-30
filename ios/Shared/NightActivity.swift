import ActivityKit
import AppIntents
import Foundation

struct NightAttributes: ActivityAttributes {
    struct Fact: Codable, Hashable { var v: String; var l: String }
    struct ContentState: Codable, Hashable {
        var step: String
        var index: Int
        var total: Int
        var over: String            // petite ligne au-dessus du titre
        var title: String
        var short: String           // texte de l'îlot compact quand il n'y a pas de compte à rebours
        var symbol: String
        var angle: Double?          // flèche de guidage
        var line: String?           // pastille de métro
        var start: Date?            // compte à rebours : le système l'anime seul, même app fermée
        var end: Date?
        var endLabel: String
        var clock: String?          // version figée, pour la démonstration
        var facts: [Fact]
        var action: String          // bouton principal
        var warn: String?
        var mood: String
        var progress: Double
        var skin: String            // couleurs du moment
        var top: String             // la plaque : petite ligne, nom, capitales pour une rue
        var name: String
        var caps: Bool
        var dist: String?
        var at: Double              // position sur le ruban, de 0 à 1
    }
    var name: String
}

/// Le bouton de la Live Activity agit dans l'app, sans l'ouvrir.
enum IntentBridge { @MainActor static var next: (() -> Void)? }

struct NextStepIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Étape suivante"
    static var isDiscoverable: Bool { false }
    @MainActor func perform() async throws -> some IntentResult { IntentBridge.next?(); return .result() }
}
