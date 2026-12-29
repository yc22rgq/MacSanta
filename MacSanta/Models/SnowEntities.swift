import AppKit
import Foundation

struct Snowflake {
    var x: CGFloat
    var y: CGFloat
    var radius: CGFloat
    var speedY: CGFloat
    var swayPhase: CGFloat
    var swaySpeed: CGFloat
    var swayAmplitude: CGFloat
    var opacity: CGFloat
    var crystalVariant: Int // 0 = классическая 6-лучевая, 1 = ажурная, 2 = звёздная снежинка
    var rotation: CGFloat
    var rotationSpeed: CGFloat
    var depthLayer: CGFloat // 0.45 (далеко) ... 1.0 (близко)
}

struct SnowPuffParticle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var radius: CGFloat
    var life: CGFloat
    var maxLife: CGFloat
    var color: NSColor
}

struct Snowball: Identifiable {
    let id: UUID
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    var radius: CGFloat
    var rollAngle: CGFloat = 0
    var isDragging: Bool = false
    var isGrounded: Bool = true
    var bumpsSeed: UInt64

    init(id: UUID = UUID(), x: CGFloat, y: CGFloat, radius: CGFloat = 13) {
        self.id = id
        self.x = x
        self.y = y
        self.radius = radius
        self.bumpsSeed = UInt64.random(in: 1...999_999)
    }
}

enum SnowmanHatStyle: Int, CaseIterable, Identifiable {
    case santaHat = 0
    case topHat
    case beanie
    case bucket
    case antlers
    case none

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .santaHat: return "🎅"
        case .topHat: return "🎩"
        case .beanie: return "🧶"
        case .bucket: return "🪣"
        case .antlers: return "🦌"
        case .none: return "—"
        }
    }

    var title: String {
        switch self {
        case .santaHat: return "Колпак"
        case .topHat: return "Цилиндр"
        case .beanie: return "Шапка"
        case .bucket: return "Ведро"
        case .antlers: return "Рожки"
        case .none: return "Нет"
        }
    }
}

enum SnowmanScarfStyle: Int, CaseIterable, Identifiable {
    case redStriped = 0
    case emerald
    case nordicBlue
    case golden
    case berryPlum
    case none

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .redStriped: return "Красный"
        case .emerald: return "Хвойный"
        case .nordicBlue: return "Зимний"
        case .golden: return "Золотой"
        case .berryPlum: return "Ягодный"
        case .none: return "Без шарфа"
        }
    }
}

enum SnowmanNoseStyle: Int, CaseIterable, Identifiable {
    case carrot = 0
    case redButton
    case pinecone

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .carrot: return "🥕"
        case .redButton: return "🔴"
        case .pinecone: return "🌰"
        }
    }

    var title: String {
        switch self {
        case .carrot: return "Морковка"
        case .redButton: return "Пуговка"
        case .pinecone: return "Шишка"
        }
    }
}

enum SnowmanArmStyle: Int, CaseIterable, Identifiable {
    case mittens = 0
    case twigs
    case broom
    case garland
    case none

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .mittens: return "🧤"
        case .twigs: return "🌿"
        case .broom: return "🧹"
        case .garland: return "✨"
        case .none: return "—"
        }
    }

    var title: String {
        switch self {
        case .mittens: return "Варежки"
        case .twigs: return "Веточки"
        case .broom: return "Метла"
        case .garland: return "Гирлянда"
        case .none: return "Нет"
        }
    }
}

enum SnowmanFaceStyle: Int, CaseIterable, Identifiable {
    case classic = 0
    case joyful
    case wink
    case sunglasses

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .classic: return "😊"
        case .joyful: return "🥰"
        case .wink: return "😉"
        case .sunglasses: return "😎"
        }
    }

    var title: String {
        switch self {
        case .classic: return "Добрый"
        case .joyful: return "Уютный"
        case .wink: return "Подмиг"
        case .sunglasses: return "Очки"
        }
    }
}

struct SnowmanDecorations: Equatable {
    var hat: SnowmanHatStyle = .santaHat
    var scarf: SnowmanScarfStyle = .redStriped
    var nose: SnowmanNoseStyle = .carrot
    var arms: SnowmanArmStyle = .mittens
    var face: SnowmanFaceStyle = .classic

    static func randomFestive(forThreeTiers: Bool) -> SnowmanDecorations {
        if forThreeTiers {
            return SnowmanDecorations(
                hat: [.santaHat, .topHat, .beanie, .antlers].randomElement() ?? .santaHat,
                scarf: [.redStriped, .emerald, .nordicBlue, .golden, .berryPlum].randomElement() ?? .redStriped,
                nose: .carrot,
                arms: [.mittens, .broom, .garland, .twigs].randomElement() ?? .mittens,
                face: [.classic, .joyful, .wink].randomElement() ?? .classic
            )
        } else {
            return SnowmanDecorations(
                hat: [.beanie, .santaHat, .none].randomElement() ?? .beanie,
                scarf: [.redStriped, .emerald, .nordicBlue].randomElement() ?? .redStriped,
                nose: .carrot,
                arms: .mittens,
                face: .classic
            )
        }
    }

    static func randomizedStyle() -> SnowmanDecorations {
        SnowmanDecorations(
            hat: SnowmanHatStyle.allCases.filter { $0 != .none }.randomElement() ?? .topHat,
            scarf: SnowmanScarfStyle.allCases.filter { $0 != .none }.randomElement() ?? .redStriped,
            nose: SnowmanNoseStyle.allCases.randomElement() ?? .carrot,
            arms: SnowmanArmStyle.allCases.filter { $0 != .none }.randomElement() ?? .mittens,
            face: SnowmanFaceStyle.allCases.randomElement() ?? .classic
        )
    }
}

enum SnowmanPropItem: Hashable {
    case hat(SnowmanHatStyle)
    case scarf(SnowmanScarfStyle)
    case nose(SnowmanNoseStyle)
    case face(SnowmanFaceStyle)
    case arms(SnowmanArmStyle)

    var title: String {
        switch self {
        case .hat(let s): return s.title
        case .scarf(let s): return s.title
        case .nose(let s): return s.title
        case .face(let s): return s.title
        case .arms(let s): return s.title
        }
    }
}

struct Snowman: Identifiable {
    let id: UUID
    var x: CGFloat
    var baseY: CGFloat
    var tierRadii: [CGFloat] // снизу вверх: 2 или 3 шара
    var decorations: SnowmanDecorations
    var swayPhase: CGFloat
    var blinkOffset: CGFloat
    var popAnimation: CGFloat = 0.2 // растёт до 1.0 при сборке

    init(
        id: UUID = UUID(),
        x: CGFloat,
        baseY: CGFloat,
        tierRadii: [CGFloat],
        decorations: SnowmanDecorations
    ) {
        self.id = id
        self.x = x
        self.baseY = baseY
        self.tierRadii = tierRadii
        self.decorations = decorations
        self.swayPhase = CGFloat.random(in: 0...(2 * .pi))
        self.blinkOffset = CGFloat.random(in: 0...4.5)
    }

    var totalHeight: CGFloat {
        var h: CGFloat = 0
        for (index, r) in tierRadii.enumerated() {
            if index == 0 {
                h += r * 1.85
            } else {
                h += r * 1.48
            }
        }
        return h
    }

    func tierCenters() -> [(center: CGPoint, radius: CGFloat)] {
        var result: [(CGPoint, CGFloat)] = []
        var currentY = baseY
        for (idx, r) in tierRadii.enumerated() {
            if idx == 0 {
                let cy = currentY + r * 0.84
                result.append((CGPoint(x: x, y: cy), r))
                currentY = cy + r * 0.68
            } else {
                let cy = currentY + r * 0.76
                result.append((CGPoint(x: x, y: cy), r))
                currentY = cy + r * 0.66
            }
        }
        return result
    }

    var boundingRect: CGRect {
        let maxR = (tierRadii.max() ?? 28) + 28
        let h = totalHeight + 50
        return CGRect(x: x - maxR, y: baseY - 6, width: maxR * 2, height: h)
    }
}

struct SleighSparkle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var life: CGFloat
    var size: CGFloat
    var isGold: Bool
}

struct SantaSleighFlight {
    var x: CGFloat
    var y: CGFloat
    var baseY: CGFloat
    var direction: CGFloat // 1.0 (слева направо) или -1.0 (справа налево)
    var speed: CGFloat
    var elapsed: CGFloat = 0
    var speechText: String
    var pendingDropXs: [CGFloat]
}

struct FallingGiftBox: Identifiable {
    let id: UUID = UUID()
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var size: CGFloat = 38
    var swayPhase: CGFloat
    var rotation: CGFloat = 0
    var paletteIndex: Int
    var hasParachute: Bool = true
    var isLanded: Bool = false
    var landedElapsed: CGFloat = 0

    var hitRect: CGRect {
        CGRect(x: x - size * 0.8, y: y - 4, width: size * 1.6, height: hasParachute ? size * 2.2 : size * 1.3)
    }
}
