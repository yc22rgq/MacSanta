import Foundation
import Combine

enum DockSnowMode: String, CaseIterable, Identifiable {
    case autoDock = "На Dock и внизу экрана"
    case fullBottomShelf = "Единый сугроб над Dock"
    case screenBottomOnly = "Только у нижнего края"

    var id: String { rawValue }
}

@MainActor
final class HolidaySettings: ObservableObject {
    @Published var isSnowing: Bool = true
    @Published var snowIntensity: Double = 140 // целевое количество снежинок
    @Published var snowflakeSize: Double = 1.0 // масштаб размера снежинок (0.5 ... 2.2)
    @Published var windStrength: Double = 0.25 // -1.5 ... 1.5
    @Published var interactiveSnowEnabled: Bool = true // позволяет включать 100% клики сквозь снег при работе
    @Published var dockSnowMode: DockSnowMode = .autoDock
    @Published var dockWidthAdjustment: Double = 0.0 // тонкая подгонка ширины сугроба на Dock (-240 ... +240 pt)

    @Published var autoSantaEnabled: Bool = true
    @Published var santaIntervalSeconds: Double = 75 // как часто прилетает Санта
    @Published var maxOpenGifts: Int = 6

    @Published var showTutorialHint: Bool = true
    @Published var snowmenBuiltCount: Int = 0
    @Published var giftsDeliveredCount: Int = 0

    // Коллбэки действий из меню
    var onSummonSanta: (() -> Void)?
    var onAddFreshSnow: (() -> Void)?
    var onResetSnowmen: (() -> Void)?
    var onCloseAllGifts: (() -> Void)?
    var onSpawnTestGift: (() -> Void)?
}
