import AppKit
import Foundation

// MARK: - Outfits & User Settings (3 Marvel Rivals-inspired skins, no Sakura)

enum JeffOutfit: String, CaseIterable, Codable {
    case classic = "classic"
    case sunshine = "sunshine"
    case sheep = "sheep"

    var displayName: String {
        switch self {
        case .classic: return "经典大肥鲨 (Marvel Rivals)"
        case .sunshine: return "墨镜观光鲨"
        case .sheep: return "咩咩睡衣鲨"
        }
    }

    /// Dusty steel-grey-blue shark skin matching Marvel Rivals Jeff
    var bodyTopColor: NSColor {
        switch self {
        case .classic, .sunshine:
            return NSColor(srgbRed: 0.45, green: 0.58, blue: 0.71, alpha: 1.0) // #7394B5
        case .sheep:
            return NSColor(srgbRed: 0.48, green: 0.60, blue: 0.72, alpha: 1.0)
        }
    }

    var bodyShadowColor: NSColor {
        switch self {
        case .classic, .sunshine:
            return NSColor(srgbRed: 0.34, green: 0.46, blue: 0.59, alpha: 1.0) // #577596
        case .sheep:
            return NSColor(srgbRed: 0.37, green: 0.48, blue: 0.60, alpha: 1.0)
        }
    }

    var bodyHighlightColor: NSColor {
        NSColor(srgbRed: 0.61, green: 0.74, blue: 0.85, alpha: 1.0)
    }

    var bellyColor: NSColor {
        NSColor(srgbRed: 0.95, green: 0.97, blue: 0.99, alpha: 1.0) // Creamy soft white potbelly
    }

    var bellyShadowColor: NSColor {
        NSColor(srgbRed: 0.84, green: 0.89, blue: 0.94, alpha: 1.0)
    }

    var outlineColor: NSColor {
        NSColor(srgbRed: 0.16, green: 0.21, blue: 0.29, alpha: 1.0) // #29364A
    }

    var collarColor: NSColor {
        NSColor(srgbRed: 0.89, green: 0.34, blue: 0.35, alpha: 1.0) // #E35759
    }
}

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
        case .small: return 0.75
        case .medium: return 1.0
        case .large: return 1.3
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
        case .snug: return 34
        case .playful: return 56
        case .chill: return 82
        }
    }

    var stiffness: CGFloat {
        switch self {
        case .snug: return 15.0
        case .playful: return 9.5
        case .chill: return 6.0
        }
    }

    var maxSpeed: CGFloat {
        switch self {
        case .snug: return 1600
        case .playful: return 1200
        case .chill: return 850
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

    var outfit: JeffOutfit {
        get {
            guard let raw = defaults.string(forKey: "jeff.outfit"),
                  let val = JeffOutfit(rawValue: raw) else { return .classic }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: "jeff.outfit") }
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
}

// MARK: - Behavior States & Particles

enum JeffActionState: Equatable {
    case idle          // Standing / panting goofily looking at pointer
    case walking       // Chonky waddle trot with flopping tongue
    case finDive       // Signature Marvel Rivals Hide-and-Seek dorsal fin water dash
    case happyBounce   // Left-click big goofy chomp / hop
    case bubbleSpit    // Right-click healing bubble spit
    case rolling       // Scroll-wheel chonky somersault roll
    case dragging      // Mouse button held while moving -> playful tug
    case dizzy         // Rapid mouse shake -> spiral eyes + orbiting stars
    case napping       // Idle sleep -> fat belly sploot with Zzz & sleep bubble
    case startled      // Waking up from nap with tiny hop & "!"
}

enum ParticleKind {
    case heart
    case bubble
    case droplet
    case star
    case zzz(Bool)
    case sparkle
    case exclamation
}

struct JeffParticle {
    var kind: ParticleKind
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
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
        if p < 0.15 { return p / 0.15 }
        return max(0, 1.0 - (p - 0.15) / 0.85)
    }
}

struct JeffRenderState {
    var action: JeffActionState = .idle
    var outfit: JeffOutfit = .classic
    var scale: CGFloat = 1.0

    /// +1 facing right, -1 facing left
    var facing: CGFloat = 1.0
    /// Horizontal flip blend (-1...1)
    var facingVisual: CGFloat = 1.0

    var time: CGFloat = 0
    var walkPhase: CGFloat = 0
    var actionTime: CGFloat = 0
    var rollAngle: CGFloat = 0
    var tiltAngle: CGFloat = 0
    var bounceOffset: CGFloat = 0
    var squashX: CGFloat = 1.0
    var squashY: CGFloat = 1.0
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    var blinkAmount: CGFloat = 0
    var speedRatio: CGFloat = 0
    var tagSwing: CGFloat = 0
    var diveBlend: CGFloat = 0
    var particles: [JeffParticle] = []
}
