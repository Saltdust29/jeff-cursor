import AppKit
import Foundation

// MARK: - User Settings (Pure 3D Marvel Rivals Jeff)

enum JeffSizePreset: String, CaseIterable, Codable {
    case small = "small"
    case medium = "medium"
    case large = "large"

    var displayName: String {
        switch self {
        case .small: return "迷你 (0.75x)"
        case .medium: return "标准 (1.0x)"
        case .large: return "大号 (1.3x)"
        }
    }

    var scale: CGFloat {
        switch self {
        case .small: return 0.58
        case .medium: return 0.76
        case .large: return 1.02
        }
    }
}

enum JeffFollowMode: String, CaseIterable, Codable {
    case snug = "snug"
    case playful = "playful"
    case chill = "chill"

    var displayName: String {
        switch self {
        case .snug: return "贴身光标"
        case .playful: return "活泼跟随"
        case .chill: return "悠闲散步"
        }
    }

    var restDistance: CGFloat {
        switch self {
        case .snug: return 38
        case .playful: return 62
        case .chill: return 88
        }
    }

    var stiffness: CGFloat {
        switch self {
        case .snug: return 14.5
        case .playful: return 9.2
        case .chill: return 5.8
        }
    }

    var maxSpeed: CGFloat {
        switch self {
        case .snug: return 1650
        case .playful: return 1220
        case .chill: return 860
        }
    }
}

final class JeffSettings {
    static let shared = JeffSettings()
    private let defaults = UserDefaults.standard

    var isVisible: Bool {
        get { defaults.object(forKey: "jeff.visible") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "jeff.visible") }
    }

    var sizePreset: JeffSizePreset {
        get {
            guard let raw = defaults.string(forKey: "jeff.size"),
                  let val = JeffSizePreset(rawValue: raw) else { return .medium }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: "jeff.size") }
    }

    var followMode: JeffFollowMode {
        get {
            guard let raw = defaults.string(forKey: "jeff.followMode"),
                  let val = JeffFollowMode(rawValue: raw) else { return .playful }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: "jeff.followMode") }
    }

    var finDiveEnabled: Bool {
        get { defaults.object(forKey: "jeff.finDive") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "jeff.finDive") }
    }

    var particlesEnabled: Bool {
        get { defaults.object(forKey: "jeff.particles") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "jeff.particles") }
    }

    var windowPerchEnabled: Bool {
        get { defaults.object(forKey: "jeff.windowPerch") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "jeff.windowPerch") }
    }
}

// MARK: - Marvel Rivals In-Game Behavior States & Particles

enum SystemCursorHint: Equatable {
    case normal
    case textInput     // I-beam: politely steps back so Jeff never covers text
    case pointingLink  // Pointing hand: curious forward lean, ready to pounce!
    case grabbing      // Open/closed hand: braced & ready
}

enum JeffActionState: Equatable {
    case idle           // Lobby idle: happy breathing, blinking, curious puppy head-tilt
    case walking        // Bounding quadruped gallop with wagging tail & panting tongue
    case finDive        // Shift skill: Hide & Seek dorsal-fin water dash!
    case joyfulSplash     // Left-click / hold: Joyful Splash healing water stream!
    case doubleTapPounce  // Double-click open file/app: excited double paw-slap pounce!
    case fileDragTug      // Dragging a real file/item: clamps jaws, leans back & tugs hard!
    case trashChomp       // File moved to Trash: greedy chomp -> chew -> satisfied bubble burp!
    case clipboardGulp    // Cmd+C / screenshot copied: quick gulp -> puffed cheeks holding it!
    case volumeSing       // System volume changed: happy singing tilt + music note!
    case volumeMuted      // System muted: sad pouting tightly-shut mouth & droopy brows!
    case healingBubble    // Right-click: Puffed cheeks + glowing 3D Healing Bubble!
    case itsJeffUlt     // Ultimate ("It's Jeff!"): Whirlpool dive -> giant chomp breach -> chubby full-belly wiggle!
    case dizzy          // Rapid mouse shake: asymmetric o_O brows, sideways tongue, orbiting stars
    case napping        // Idle sploot: flat belly pancake, closed 3D eyelids, Zzz
    case startled       // Waking up: wide startled eyes, raised brows, hop + "!"
}

enum ParticleKind: Equatable {
    case heart
    case healingBubble   // Big glowing translucent Marvel Rivals healing bubble orb
    case waterJet        // Sparkling Joyful Splash stream droplets
    case droplet         // Splash spray droplets
    case star
    case musicNote
    case zzz(Bool)
    case sparkle
    case exclamation
}

struct JeffParticle {
    var id: UInt64
    var kind: ParticleKind
    var x: CGFloat
    var y: CGFloat
    var z: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var vz: CGFloat
    var age: CGFloat
    var lifetime: CGFloat
    var scale: CGFloat
    var rotation: CGFloat
    var rotationSpeed: CGFloat

    var progress: CGFloat {
        min(max(age / lifetime, 0), 1)
    }

    var alpha: CGFloat {
        let p = progress
        if p < 0.14 { return p / 0.14 }
        return max(0, 1.0 - (p - 0.14) / 0.86)
    }
}

struct JeffRenderState {
    var action: JeffActionState = .idle
    var scale: CGFloat = 1.0

    /// +1 facing right, -1 facing left
    var facing: CGFloat = 1.0
    /// Smooth 3D yaw angle in radians (0 = facing camera +Z)
    var yawAngle: CGFloat = 0.52

    var time: CGFloat = 0
    var walkPhase: CGFloat = 0
    var actionTime: CGFloat = 0
    var tiltAngle: CGFloat = 0
    var bounceOffset: CGFloat = 0
    var squashX: CGFloat = 1.0
    var squashY: CGFloat = 1.0
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    var blinkAmount: CGFloat = 0
    var speedRatio: CGFloat = 0
    var diveBlend: CGFloat = 0
    /// Extra scale for water pool during Ultimate whirlpool
    var whirlpoolScale: CGFloat = 1.0
    /// Cute curious lobby head-tilt amount (-1...1)
    var curiousTilt: CGFloat = 0
    /// Live system cursor context (I-beam / pointing hand / grabbing)
    var cursorHint: SystemCursorHint = .normal
    var particles: [JeffParticle] = []
}
