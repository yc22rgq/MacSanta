import AppKit
import Combine
import Foundation

@MainActor
final class SnowSimulationEngine {
    let settings: HolidaySettings

    var sceneSize: CGSize = CGSize(width: 1440, height: 900)
    var dockGeometry: DockShelfGeometry = DockShelfGeometry(dockTopY: 96, dockMinX: 110, dockMaxX: 1330, hasBottomDock: true)

    // Сетка сугробов по ширине экрана (высокое разрешение для идеально плавных волн)
    let driftColumns: Int = 300
    var driftHeights: [CGFloat] = []

    var snowflakes: [Snowflake] = []
    var puffs: [SnowPuffParticle] = []
    var snowballs: [Snowball] = []
    var snowmen: [Snowman] = []
    var selectedSnowmanID: UUID?

    // Санта и падающие подарки
    var activeFlight: SantaSleighFlight?
    var sleighSparkles: [SleighSparkle] = []
    var fallingGifts: [FallingGiftBox] = []

    // Таймеры
    var timeElapsed: CGFloat = 0
    private var santaCountdown: CGFloat = 14 // Первый приветственный пролёт через 14 сек после старта!
    private var dockCheckAccumulator: CGFloat = 0

    // Интерактивное состояние мыши и перетаскивания вещей из лотка
    var activeDragSnowballID: UUID?
    private var lastDragPoint: CGPoint = .zero
    var hoveredSnowdriftPoint: CGPoint?
    var draggedProp: SnowmanPropItem?
    var draggedPropViewPoint: CGPoint?
    var dropTargetSnowmanID: UUID?

    // Коллбэки для внешних плавающих окон (подарки и мастерская снеговика)
    var onGiftOpened: ((CGPoint) -> Void)?
    var onSnowmanSelectionChanged: ((Snowman?) -> Void)?
    var onNeedsDisplay: (() -> Void)?

    private let santaPhrases = [
        "Хо-хо-хо! С наступающим! 🎄",
        "Подарки для хорошего кода! 🎁",
        "Счастливого Рождества! ✨",
        "Лови новогодний сюрприз! 🎅",
        "Рудольф, сбрасывай подарки! 🦌",
        "С Новым Годом! Не забудь какао! ☕"
    ]

    init(settings: HolidaySettings) {
        self.settings = settings
        self.driftHeights = Array(repeating: 20.0, count: driftColumns)
    }

    func configure(for screen: NSScreen) {
        sceneSize = screen.frame.size
        dockGeometry = DockLocator.detect(for: screen)
        seedInitialSnowdrift()
        seedInitialSnowflakes()
    }

    /// Итоговый диапазон плашки Dock с учётом ручной подгонки пользователя
    var effectiveDockSpan: (minX: CGFloat, maxX: CGFloat) {
        let halfAdj = CGFloat(settings.dockWidthAdjustment) * 0.5
        let minX = max(12, dockGeometry.dockMinX - halfAdj)
        let maxX = min(sceneSize.width - 12, dockGeometry.dockMaxX + halfAdj)
        if maxX - minX < 140 {
            let mid = (dockGeometry.dockMinX + dockGeometry.dockMaxX) * 0.5
            return (max(12, mid - 70), min(sceneSize.width - 12, mid + 70))
        }
        return (minX, maxX)
    }

    func seedInitialSnowdrift() {
        driftHeights = (0..<driftColumns).map { idx in
            let norm = CGFloat(idx) / CGFloat(max(1, driftColumns - 1))
            let wave1 = sin(norm * .pi * 6.0) * 3.4
            let wave2 = cos(norm * .pi * 13.0 + 0.9) * 1.8
            return max(14, 21.0 + wave1 + wave2)
        }
        smoothDrift(passes: 4)
    }

    func addFreshSnowLayer() {
        for i in 0..<driftColumns {
            let bonus = CGFloat.random(in: 10...16)
            driftHeights[i] = min(64, driftHeights[i] + bonus)
        }
        smoothDrift(passes: 5)
        for step in stride(from: 40.0, to: Double(sceneSize.width - 40), by: 55.0) {
            let x = CGFloat(step)
            spawnSnowBurst(at: CGPoint(x: x, y: surfaceY(atX: x) + 4), count: 5)
        }
    }

    func clearSnowmenAndSnowballs() {
        for sm in snowmen {
            spawnSnowBurst(at: CGPoint(x: sm.x, y: sm.baseY + sm.totalHeight * 0.5), count: 22)
        }
        for sb in snowballs {
            spawnSnowBurst(at: CGPoint(x: sb.x, y: sb.y), count: 10)
        }
        snowmen.removeAll()
        snowballs.removeAll()
        selectSnowman(id: nil)
        activeDragSnowballID = nil
    }

    private func seedInitialSnowflakes() {
        snowflakes.removeAll()
        let count = Int(settings.snowIntensity)
        for _ in 0..<count {
            snowflakes.append(makeSnowflake(randomY: true))
        }
    }

    private func makeSnowflake(randomY: Bool) -> Snowflake {
        let depth = CGFloat.random(in: 0.45...1.0)
        // Только настоящие кристаллические снежинки разного размера и глубины (без простых точек!)
        let baseRadius = 3.8 + depth * 5.4
        let x = CGFloat.random(in: -40...(sceneSize.width + 40))
        let y = randomY
            ? CGFloat.random(in: 40...max(100, sceneSize.height))
            : (sceneSize.height + CGFloat.random(in: 8...55))

        return Snowflake(
            x: x,
            y: y,
            radius: baseRadius,
            speedY: (24 + depth * 52) * CGFloat.random(in: 0.85...1.18),
            swayPhase: CGFloat.random(in: 0...(2 * .pi)),
            swaySpeed: CGFloat.random(in: 0.8...2.1),
            swayAmplitude: CGFloat.random(in: 10...26) * depth,
            opacity: min(0.95, 0.36 + depth * 0.58),
            crystalVariant: Int.random(in: 0..<3),
            rotation: CGFloat.random(in: 0...(2 * .pi)),
            rotationSpeed: CGFloat.random(in: -1.3...1.3),
            depthLayer: depth
        )
    }

    // MARK: - Геометрия поверхности сугроба и Dock

    func baseShelfY(atX x: CGFloat) -> CGFloat {
        switch settings.dockSnowMode {
        case .screenBottomOnly:
            return 0
        case .fullBottomShelf:
            return dockGeometry.hasBottomDock ? dockGeometry.dockTopY : 0
        case .autoDock:
            guard dockGeometry.hasBottomDock else { return 0 }
            let span = effectiveDockSpan
            if x >= span.minX && x <= span.maxX {
                return dockGeometry.dockTopY
            } else {
                return 0
            }
        }
    }

    /// Плавное скругление краёв сугроба на границах плашки Dock, чтобы не было резких вертикальных «ступенек»
    func edgeTaperFactor(atX x: CGFloat) -> CGFloat {
        guard settings.dockSnowMode == .autoDock, dockGeometry.hasBottomDock else { return 1.0 }
        let span = effectiveDockSpan
        let taperWidth: CGFloat = 38.0

        if x >= span.minX && x <= span.maxX {
            // Скругление на левом и правом плечах плашки Dock
            let distLeft = x - span.minX
            let distRight = span.maxX - x
            let minEdgeDist = min(distLeft, distRight)
            let t = max(0, min(1, minEdgeDist / taperWidth))
            return t * t * (3 - 2 * t) // smoothstep
        } else {
            // Плавный сход к нулю на нижних боковых сугробах возле краёв Dock
            let distToDock = x < span.minX ? (span.minX - x) : (x - span.maxX)
            let t = max(0, min(1, distToDock / 26.0))
            return t * t * (3 - 2 * t)
        }
    }

    func columnIndex(forX x: CGFloat) -> Int {
        guard sceneSize.width > 1 else { return 0 }
        let normalized = max(0, min(1, x / sceneSize.width))
        return min(driftColumns - 1, max(0, Int(round(normalized * CGFloat(driftColumns - 1)))))
    }

    func driftThickness(atX x: CGFloat) -> CGFloat {
        guard !driftHeights.isEmpty, sceneSize.width > 1 else { return 20 }
        let exact = max(0, min(CGFloat(driftColumns - 1), (x / sceneSize.width) * CGFloat(driftColumns - 1)))
        let i0 = Int(floor(exact))
        let i1 = min(driftColumns - 1, i0 + 1)
        let base0 = baseShelfY(atX: CGFloat(i0) / CGFloat(driftColumns - 1) * sceneSize.width)
        let base1 = baseShelfY(atX: CGFloat(i1) / CGFloat(driftColumns - 1) * sceneSize.width)

        let rawHeight: CGFloat
        if abs(base0 - base1) > 5 {
            rawHeight = driftHeights[columnIndex(forX: x)]
        } else {
            let frac = exact - CGFloat(i0)
            rawHeight = driftHeights[i0] * (1 - frac) + driftHeights[i1] * frac
        }
        return rawHeight * edgeTaperFactor(atX: x)
    }

    func surfaceY(atX x: CGFloat) -> CGFloat {
        baseShelfY(atX: x) + driftThickness(atX: x)
    }

    private func smoothDrift(passes: Int = 1) {
        guard driftHeights.count > 4 else { return }
        for _ in 0..<passes {
            var copy = driftHeights
            for i in 1..<(driftColumns - 1) {
                let xPrev = CGFloat(i - 1) / CGFloat(driftColumns - 1) * sceneSize.width
                let xCurr = CGFloat(i) / CGFloat(driftColumns - 1) * sceneSize.width
                let xNext = CGFloat(i + 1) / CGFloat(driftColumns - 1) * sceneSize.width
                let bCurr = baseShelfY(atX: xCurr)
                let hPrev = abs(baseShelfY(atX: xPrev) - bCurr) < 4 ? driftHeights[i - 1] : driftHeights[i]
                let hNext = abs(baseShelfY(atX: xNext) - bCurr) < 4 ? driftHeights[i + 1] : driftHeights[i]
                copy[i] = hPrev * 0.25 + driftHeights[i] * 0.50 + hNext * 0.25
            }
            driftHeights = copy
        }
    }

    private func depositSnow(atX x: CGFloat, amount: CGFloat) {
        let center = columnIndex(forX: x)
        let centerBase = baseShelfY(atX: x)
        for offset in -3...3 {
            let idx = center + offset
            guard idx >= 0 && idx < driftColumns else { continue }
            let colX = CGFloat(idx) / CGFloat(driftColumns - 1) * sceneSize.width
            guard abs(baseShelfY(atX: colX) - centerBase) < 4 else { continue }
            let dist = CGFloat(abs(offset))
            let weight = max(0.06, 0.36 - dist * 0.09)
            driftHeights[idx] = min(64, driftHeights[idx] + amount * weight)
        }
    }

    /// Вычерпывает немного снега из сугроба при катании кома и возвращает количество собранного снега
    private func scoopSnowForRolling(atX x: CGFloat, requested: CGFloat) -> CGFloat {
        let center = columnIndex(forX: x)
        let centerBase = baseShelfY(atX: x)
        var collected: CGFloat = 0
        for offset in -4...4 {
            let idx = center + offset
            guard idx >= 0 && idx < driftColumns else { continue }
            let colX = CGFloat(idx) / CGFloat(driftColumns - 1) * sceneSize.width
            guard abs(baseShelfY(atX: colX) - centerBase) < 4 else { continue }
            let available = max(0, driftHeights[idx] - 5.0)
            let factor: CGFloat = max(0.12, 1.0 - CGFloat(abs(offset)) * 0.20)
            let take = min(available, requested * factor * 0.32)
            driftHeights[idx] -= take
            collected += take
        }
        return collected
    }

    // MARK: - Главный цикл симуляции (60 FPS)

    func step(dt rawDt: CGFloat, currentScreen: NSScreen?) {
        let dt = min(0.05, max(0.001, rawDt))
        timeElapsed += dt

        // Периодически уточняем положение Dock (на случай если он скрылся или изменил размер)
        dockCheckAccumulator += dt
        if dockCheckAccumulator >= 1.5 {
            dockCheckAccumulator = 0
            if let screen = currentScreen {
                let updated = DockLocator.detect(for: screen)
                if updated != dockGeometry {
                    dockGeometry = updated
                }
            }
        }

        updateSnowflakes(dt: dt)
        updateSnowballs(dt: dt)
        updateSnowmen(dt: dt)
        updatePuffs(dt: dt)
        updateSantaAndGifts(dt: dt)

        onNeedsDisplay?()
    }

    private func updateSnowflakes(dt: CGFloat) {
        let targetCount = settings.isSnowing ? Int(settings.snowIntensity) : 0

        if settings.isSnowing && snowflakes.count < targetCount {
            let toAdd = min(4, targetCount - snowflakes.count)
            for _ in 0..<toAdd {
                snowflakes.append(makeSnowflake(randomY: false))
            }
        }

        let wind = CGFloat(settings.windStrength) * 42.0
        var idx = snowflakes.count - 1
        while idx >= 0 {
            var flake = snowflakes[idx]
            flake.swayPhase += flake.swaySpeed * dt
            flake.rotation += flake.rotationSpeed * dt

            let swayVx = cos(flake.swayPhase) * flake.swayAmplitude
            flake.x += (swayVx + wind * flake.depthLayer) * dt
            flake.y -= flake.speedY * dt

            // Зацикливание по горизонтали
            if flake.x < -50 {
                flake.x = sceneSize.width + 45
            } else if flake.x > sceneSize.width + 50 {
                flake.x = -45
            }

            let groundY = surfaceY(atX: max(0, min(sceneSize.width, flake.x)))
            if flake.y <= groundY {
                depositSnow(atX: flake.x, amount: flake.radius * 0.08 * CGFloat(settings.snowflakeSize))
                if settings.isSnowing && snowflakes.count <= targetCount {
                    snowflakes[idx] = makeSnowflake(randomY: false)
                } else {
                    snowflakes.remove(at: idx)
                }
            } else {
                snowflakes[idx] = flake
            }
            idx -= 1
        }
    }

    private func updateSnowballs(dt: CGFloat) {
        let gravity: CGFloat = 980.0

        for i in snowballs.indices {
            guard !snowballs[i].isDragging else { continue }

            var ball = snowballs[i]
            ball.vy -= gravity * dt
            ball.x += ball.vx * dt
            ball.y += ball.vy * dt
            ball.vx *= 0.94
            ball.rollAngle -= (ball.vx * dt) / max(8, ball.radius)

            ball.x = max(ball.radius + 6, min(sceneSize.width - ball.radius - 6, ball.x))

            let floorY = surfaceY(atX: ball.x) + ball.radius * 0.80
            if ball.y <= floorY {
                ball.y = floorY
                if abs(ball.vy) > 95 {
                    spawnSnowBurst(at: CGPoint(x: ball.x, y: surfaceY(atX: ball.x)), count: 6)
                    ball.vy = -ball.vy * 0.22
                } else {
                    ball.vy = 0
                    ball.vx *= 0.78
                    ball.isGrounded = true
                }
            } else {
                ball.isGrounded = false
            }

            snowballs[i] = ball
        }
    }

    private func updateSnowmen(dt: CGFloat) {
        for i in snowmen.indices {
            snowmen[i].swayPhase += dt * 1.8
            snowmen[i].baseY = surfaceY(atX: snowmen[i].x) - 4
            if snowmen[i].popAnimation < 1.0 {
                snowmen[i].popAnimation = min(1.0, snowmen[i].popAnimation + dt * 4.5)
            }
        }
    }

    private func updatePuffs(dt: CGFloat) {
        var i = puffs.count - 1
        while i >= 0 {
            puffs[i].life -= dt
            if puffs[i].life <= 0 {
                puffs.remove(at: i)
            } else {
                puffs[i].vy -= 260 * dt
                puffs[i].x += puffs[i].vx * dt
                puffs[i].y += puffs[i].vy * dt
            }
            i -= 1
        }
    }

    // MARK: - Полёт Санты на санях и подарки

    func summonSantaNow() {
        guard activeFlight == nil else {
            if let flight = activeFlight {
                dropGiftFromSleigh(at: CGPoint(x: flight.x, y: flight.y - 18), direction: flight.direction)
            }
            return
        }

        let goRight = Bool.random()
        let dir: CGFloat = goRight ? 1.0 : -1.0
        let startX: CGFloat = goRight ? -260 : (sceneSize.width + 260)
        let baseY = CGFloat.random(in: (sceneSize.height * 0.62)...(sceneSize.height * 0.82))
        let dropCount = Int.random(in: 2...3)

        var dropXs: [CGFloat] = []
        let margin = max(160, sceneSize.width * 0.16)
        for k in 0..<dropCount {
            let segmentStart = margin + CGFloat(k) * ((sceneSize.width - margin * 2) / CGFloat(dropCount))
            let segmentEnd = margin + CGFloat(k + 1) * ((sceneSize.width - margin * 2) / CGFloat(dropCount))
            dropXs.append(CGFloat.random(in: min(segmentStart, segmentEnd)...max(segmentStart, segmentEnd)))
        }

        activeFlight = SantaSleighFlight(
            x: startX,
            y: baseY,
            baseY: baseY,
            direction: dir,
            speed: CGFloat.random(in: 250...320),
            elapsed: 0,
            speechText: santaPhrases.randomElement() ?? "Хо-хо-хо! 🎅",
            pendingDropXs: dropXs
        )
    }

    private func dropGiftFromSleigh(at point: CGPoint, direction: CGFloat) {
        let box = FallingGiftBox(
            x: max(50, min(sceneSize.width - 50, point.x)),
            y: point.y,
            vx: direction * CGFloat.random(in: 22...58),
            vy: CGFloat.random(in: -45 ... -15),
            swayPhase: CGFloat.random(in: 0...(2 * .pi)),
            paletteIndex: Int.random(in: 0..<5)
        )
        fallingGifts.append(box)
        spawnGoldSparkleBurst(at: point, count: 14)
    }

    private func updateSantaAndGifts(dt: CGFloat) {
        if settings.autoSantaEnabled && activeFlight == nil {
            santaCountdown -= dt
            if santaCountdown <= 0 {
                summonSantaNow()
                santaCountdown = CGFloat(max(20, settings.santaIntervalSeconds))
            }
        }

        if var flight = activeFlight {
            flight.elapsed += dt
            flight.x += flight.direction * flight.speed * dt
            flight.y = flight.baseY + sin(flight.elapsed * 2.7) * 22.0

            for _ in 0..<2 {
                sleighSparkles.append(
                    SleighSparkle(
                        x: flight.x - flight.direction * CGFloat.random(in: 55...105),
                        y: flight.y + CGFloat.random(in: -14...14),
                        vx: -flight.direction * CGFloat.random(in: 15...55),
                        vy: CGFloat.random(in: -28...18),
                        life: CGFloat.random(in: 0.55...1.05),
                        size: CGFloat.random(in: 2.2...5.2),
                        isGold: Bool.random()
                    )
                )
            }

            var remainingDrops: [CGFloat] = []
            for targetX in flight.pendingDropXs {
                let passed = (flight.direction > 0 && flight.x >= targetX) || (flight.direction < 0 && flight.x <= targetX)
                if passed {
                    dropGiftFromSleigh(at: CGPoint(x: flight.x - flight.direction * 30, y: flight.y - 16), direction: flight.direction)
                } else {
                    remainingDrops.append(targetX)
                }
            }
            flight.pendingDropXs = remainingDrops

            let finishedRight = flight.direction > 0 && flight.x > sceneSize.width + 320
            let finishedLeft = flight.direction < 0 && flight.x < -320
            if finishedRight || finishedLeft {
                activeFlight = nil
                santaCountdown = CGFloat(max(20, settings.santaIntervalSeconds))
            } else {
                activeFlight = flight
            }
        }

        var sIdx = sleighSparkles.count - 1
        while sIdx >= 0 {
            sleighSparkles[sIdx].life -= dt
            if sleighSparkles[sIdx].life <= 0 {
                sleighSparkles.remove(at: sIdx)
            } else {
                sleighSparkles[sIdx].x += sleighSparkles[sIdx].vx * dt
                sleighSparkles[sIdx].y += sleighSparkles[sIdx].vy * dt
            }
            sIdx -= 1
        }

        var gIdx = fallingGifts.count - 1
        while gIdx >= 0 {
            var gift = fallingGifts[gIdx]
            if !gift.isLanded {
                gift.swayPhase += dt * 3.1
                let swayForce = cos(gift.swayPhase) * 44.0 + CGFloat(settings.windStrength) * 24.0
                gift.vy = max(-125, gift.vy - 95 * dt)
                gift.x += (gift.vx + swayForce) * dt
                gift.vx *= 0.97
                gift.y += gift.vy * dt
                gift.rotation = sin(gift.swayPhase) * 0.16
                gift.x = max(36, min(sceneSize.width - 36, gift.x))

                let landingY = surfaceY(atX: gift.x) - 2
                if gift.y <= landingY {
                    gift.y = landingY
                    gift.isLanded = true
                    gift.hasParachute = false
                    gift.rotation = 0
                    spawnSnowBurst(at: CGPoint(x: gift.x, y: landingY + 8), count: 12)
                }
                fallingGifts[gIdx] = gift
            } else {
                gift.landedElapsed += dt
                gift.rotation = sin(gift.landedElapsed * 24.0) * 0.12
                if gift.landedElapsed >= 0.85 {
                    let popPoint = CGPoint(x: gift.x, y: gift.y + 40)
                    fallingGifts.remove(at: gIdx)
                    openGiftEffect(at: popPoint)
                } else {
                    fallingGifts[gIdx] = gift
                }
            }
            gIdx -= 1
        }
    }

    private func openGiftEffect(at point: CGPoint) {
        spawnGoldSparkleBurst(at: point, count: 20)
        spawnSnowBurst(at: point, count: 12)
        settings.giftsDeliveredCount += 1
        onGiftOpened?(point)
    }

    // MARK: - Частицы эффектов

    func spawnSnowBurst(at point: CGPoint, count: Int) {
        for _ in 0..<count {
            let angle = CGFloat.random(in: 0.15...(.pi - 0.15))
            let speed = CGFloat.random(in: 45...195)
            puffs.append(
                SnowPuffParticle(
                    x: point.x + CGFloat.random(in: -8...8),
                    y: point.y + CGFloat.random(in: -4...6),
                    vx: cos(angle) * speed * (Bool.random() ? 1 : -1) * 0.7,
                    vy: abs(sin(angle)) * speed,
                    radius: CGFloat.random(in: 2.2...5.2),
                    life: CGFloat.random(in: 0.35...0.75),
                    maxLife: 0.75,
                    color: .white
                )
            )
        }
    }

    func spawnGoldSparkleBurst(at point: CGPoint, count: Int) {
        let festiveColors: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.25, alpha: 1.0),
            NSColor(calibratedRed: 0.98, green: 0.28, blue: 0.32, alpha: 1.0),
            NSColor(calibratedRed: 0.25, green: 0.88, blue: 0.52, alpha: 1.0),
            .white
        ]
        for _ in 0..<count {
            let angle = CGFloat.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: 60...230)
            puffs.append(
                SnowPuffParticle(
                    x: point.x,
                    y: point.y,
                    vx: cos(angle) * speed,
                    vy: sin(angle) * speed + 60,
                    radius: CGFloat.random(in: 2.6...5.4),
                    life: CGFloat.random(in: 0.45...0.95),
                    maxLife: 0.95,
                    color: festiveColors.randomElement() ?? .white
                )
            )
        }
    }

    // MARK: - Управление выбранным снеговиком (для SwiftUI-мастерской)

    func selectSnowman(id: UUID?) {
        selectedSnowmanID = id
        if let id, let sm = snowmen.first(where: { $0.id == id }) {
            onSnowmanSelectionChanged?(sm)
        } else {
            onSnowmanSelectionChanged?(nil)
        }
    }

    func updateDecorations(for snowmanID: UUID, mutate: (inout SnowmanDecorations) -> Void) {
        guard let idx = snowmen.firstIndex(where: { $0.id == snowmanID }) else { return }
        mutate(&snowmen[idx].decorations)
        snowmen[idx].popAnimation = 0.84
        let top = CGPoint(x: snowmen[idx].x, y: snowmen[idx].baseY + snowmen[idx].totalHeight * 0.75)
        spawnSnowBurst(at: top, count: 7)
        onSnowmanSelectionChanged?(snowmen[idx])
        onNeedsDisplay?()
    }

    func addThirdTier(to snowmanID: UUID) {
        guard let idx = snowmen.firstIndex(where: { $0.id == snowmanID }),
              snowmen[idx].tierRadii.count < 3
        else { return }
        let topR = snowmen[idx].tierRadii.last ?? 22
        let headR = max(14, topR * 0.78)
        snowmen[idx].tierRadii.append(headR)
        snowmen[idx].tierRadii.sort(by: >)
        if snowmen[idx].decorations.hat == .none {
            snowmen[idx].decorations.hat = .santaHat
        }
        snowmen[idx].popAnimation = 0.72
        let top = CGPoint(x: snowmen[idx].x, y: snowmen[idx].baseY + snowmen[idx].totalHeight)
        spawnGoldSparkleBurst(at: top, count: 16)
        spawnSnowBurst(at: top, count: 10)
        onSnowmanSelectionChanged?(snowmen[idx])
        onNeedsDisplay?()
    }

    func scaleSnowman(id snowmanID: UUID, by factor: CGFloat) {
        guard let idx = snowmen.firstIndex(where: { $0.id == snowmanID }) else { return }
        let scaled = snowmen[idx].tierRadii.map { max(13, min(46, $0 * factor)) }
        snowmen[idx].tierRadii = scaled
        snowmen[idx].popAnimation = 0.85
        onSnowmanSelectionChanged?(snowmen[idx])
        onNeedsDisplay?()
    }

    func destroySnowman(id snowmanID: UUID) {
        guard let idx = snowmen.firstIndex(where: { $0.id == snowmanID }) else { return }
        let sm = snowmen.remove(at: idx)
        if selectedSnowmanID == snowmanID {
            selectSnowman(id: nil)
        }
        spawnSnowBurst(at: CGPoint(x: sm.x, y: sm.baseY + sm.totalHeight * 0.5), count: 32)
        onNeedsDisplay?()
    }

    // MARK: - Перетаскивание 2D-вещей из лотка прямо на любого снеговика

    func updateDraggedProp(_ prop: SnowmanPropItem?, globalScreenPoint: CGPoint) {
        guard let prop else {
            draggedProp = nil
            draggedPropViewPoint = nil
            dropTargetSnowmanID = nil
            onNeedsDisplay?()
            return
        }
        let screenOrigin = (NSScreen.screens.first ?? NSScreen.main)?.frame.origin ?? .zero
        let localPoint = CGPoint(x: globalScreenPoint.x - screenOrigin.x, y: globalScreenPoint.y - screenOrigin.y)
        draggedProp = prop
        draggedPropViewPoint = localPoint
        dropTargetSnowmanID = snowmen.last(where: { $0.boundingRect.insetBy(dx: -24, dy: -24).contains(localPoint) })?.id
        onNeedsDisplay?()
    }

    @discardableResult
    func finishDraggingProp(_ prop: SnowmanPropItem, atGlobalScreenPoint globalScreenPoint: CGPoint) -> Bool {
        let screenOrigin = (NSScreen.screens.first ?? NSScreen.main)?.frame.origin ?? .zero
        let localPoint = CGPoint(x: globalScreenPoint.x - screenOrigin.x, y: globalScreenPoint.y - screenOrigin.y)

        let targetID = snowmen.last(where: { $0.boundingRect.insetBy(dx: -28, dy: -28).contains(localPoint) })?.id
        draggedProp = nil
        draggedPropViewPoint = nil
        dropTargetSnowmanID = nil

        if let targetID {
            applyProp(prop, to: targetID)
            return true
        }
        onNeedsDisplay?()
        return false
    }

    func applyProp(_ prop: SnowmanPropItem, to snowmanID: UUID) {
        updateDecorations(for: snowmanID) { dec in
            switch prop {
            case .hat(let style): dec.hat = style
            case .scarf(let style): dec.scarf = style
            case .nose(let style): dec.nose = style
            case .face(let style): dec.face = style
            case .arms(let style): dec.arms = style
            }
        }
    }

    // MARK: - Интерактивность: Hit-Testing для прозрачного клика сквозь окно

    func isInteractivePoint(_ point: CGPoint) -> Bool {
        guard settings.interactiveSnowEnabled else { return false }

        if activeDragSnowballID != nil {
            return true
        }

        if fallingGifts.contains(where: { $0.hitRect.contains(point) }) {
            return true
        }

        if snowmen.contains(where: { $0.boundingRect.contains(point) }) {
            return true
        }

        if snowballs.contains(where: { hypot($0.x - point.x, $0.y - point.y) <= $0.radius + 10 }) {
            return true
        }

        let baseY = baseShelfY(atX: point.x)
        let thickness = driftThickness(atX: point.x)
        guard thickness > 3 else { return false }
        let topSnowY = baseY + thickness
        let minInteractiveY = baseY > 0 ? (baseY + 4) : 0
        if point.y >= minInteractiveY && point.y <= topSnowY + 8 {
            return true
        }

        return false
    }

    // MARK: - Обработка мыши

    func handleMouseMoved(at point: CGPoint) {
        let baseY = baseShelfY(atX: point.x)
        let thickness = driftThickness(atX: point.x)
        let topSnowY = baseY + thickness
        if thickness > 4 && point.y >= (baseY > 0 ? baseY + 4 : 0) && point.y <= topSnowY + 10 {
            hoveredSnowdriftPoint = CGPoint(x: point.x, y: topSnowY)
        } else {
            hoveredSnowdriftPoint = nil
        }
    }

    func handleMouseDown(at point: CGPoint) {
        if let giftIdx = fallingGifts.lastIndex(where: { $0.hitRect.contains(point) }) {
            let gift = fallingGifts.remove(at: giftIdx)
            openGiftEffect(at: CGPoint(x: gift.x, y: gift.y + 30))
            return
        }

        if let ballIdx = snowballs.lastIndex(where: { hypot($0.x - point.x, $0.y - point.y) <= $0.radius + 10 }) {
            snowballs[ballIdx].isDragging = true
            snowballs[ballIdx].vx = 0
            snowballs[ballIdx].vy = 0
            activeDragSnowballID = snowballs[ballIdx].id
            lastDragPoint = point
            selectSnowman(id: nil)
            settings.showTutorialHint = false
            return
        }

        if let tappedSnowman = snowmen.last(where: { $0.boundingRect.contains(point) }) {
            let nextID = (selectedSnowmanID == tappedSnowman.id) ? nil : tappedSnowman.id
            selectSnowman(id: nextID)
            return
        }

        selectSnowman(id: nil)

        let baseY = baseShelfY(atX: point.x)
        let thickness = driftThickness(atX: point.x)
        let topSnowY = baseY + thickness
        if thickness > 3 && point.y >= (baseY > 0 ? baseY + 2 : 0) && point.y <= topSnowY + 12 {
            var freshBall = Snowball(x: point.x, y: topSnowY + 9, radius: 12.5)
            freshBall.isDragging = true
            snowballs.append(freshBall)
            activeDragSnowballID = freshBall.id
            lastDragPoint = point
            settings.showTutorialHint = false
            spawnSnowBurst(at: CGPoint(x: point.x, y: topSnowY), count: 7)
        }
    }

    func handleMouseDragged(to point: CGPoint) {
        guard let dragID = activeDragSnowballID,
              let idx = snowballs.firstIndex(where: { $0.id == dragID })
        else { return }

        var ball = snowballs[idx]
        let dx = point.x - lastDragPoint.x
        let dy = point.y - lastDragPoint.y

        let clampedX = max(ball.radius + 6, min(sceneSize.width - ball.radius - 6, point.x))
        let snowTop = surfaceY(atX: clampedX)
        let rollingZoneMaxY = snowTop + ball.radius + 20

        ball.x = clampedX

        if point.y <= rollingZoneMaxY {
            ball.y = max(snowTop + ball.radius * 0.78, point.y)
            let horizontalDistance = abs(dx)
            if horizontalDistance > 0.4 {
                ball.rollAngle -= dx / max(9, ball.radius)
                if ball.radius < 46 {
                    let scooped = scoopSnowForRolling(atX: clampedX, requested: horizontalDistance * 0.085)
                    let growth = max(horizontalDistance * 0.032, scooped * 0.16)
                    let scaleDamping = max(0.32, 1.0 - (ball.radius - 12) / 52.0)
                    ball.radius = min(46, ball.radius + growth * scaleDamping)
                }
                if Int.random(in: 0..<3) == 0 {
                    spawnSnowBurst(at: CGPoint(x: ball.x, y: snowTop + 2), count: 2)
                }
            }
        } else {
            ball.y = min(sceneSize.height - ball.radius - 10, point.y)
        }

        ball.vx = dx * 16
        ball.vy = dy * 16
        snowballs[idx] = ball
        lastDragPoint = point
    }

    func handleMouseUp(at point: CGPoint) {
        guard let dragID = activeDragSnowballID,
              let idx = snowballs.firstIndex(where: { $0.id == dragID })
        else {
            activeDragSnowballID = nil
            return
        }

        let droppedBall = snowballs[idx]
        activeDragSnowballID = nil

        if let smIdx = snowmen.firstIndex(where: { sm in
            sm.tierRadii.count < 3 && sm.boundingRect.insetBy(dx: -18, dy: -22).contains(CGPoint(x: droppedBall.x, y: droppedBall.y))
        }) {
            snowballs.remove(at: idx)
            var tiers = snowmen[smIdx].tierRadii
            tiers.append(max(13, min(droppedBall.radius, (tiers.last ?? 24) * 0.90)))
            tiers.sort(by: >)
            snowmen[smIdx].tierRadii = tiers
            if snowmen[smIdx].decorations.hat == .none {
                snowmen[smIdx].decorations.hat = .santaHat
            }
            snowmen[smIdx].popAnimation = 0.72
            selectSnowman(id: snowmen[smIdx].id)
            let topPoint = CGPoint(x: snowmen[smIdx].x, y: snowmen[smIdx].baseY + snowmen[smIdx].totalHeight)
            spawnGoldSparkleBurst(at: topPoint, count: 18)
            spawnSnowBurst(at: topPoint, count: 10)
            return
        }

        if let targetIdx = snowballs.enumerated().first(where: { (otherIdx, other) in
            otherIdx != idx && hypot(other.x - droppedBall.x, other.y - droppedBall.y) <= (other.radius + droppedBall.radius + 16)
        })?.offset {
            let otherBall = snowballs[targetIdx]
            let lowerRadius = max(18, max(otherBall.radius, droppedBall.radius))
            let upperRadius = max(13, min(otherBall.radius, droppedBall.radius) * (abs(otherBall.radius - droppedBall.radius) < 4 ? 0.82 : 0.95))
            let centerX = otherBall.x
            let baseY = surfaceY(atX: centerX) - 4

            for removeIndex in [idx, targetIdx].sorted(by: >) {
                snowballs.remove(at: removeIndex)
            }

            let newSnowman = Snowman(
                x: centerX,
                baseY: baseY,
                tierRadii: [lowerRadius, upperRadius],
                decorations: SnowmanDecorations.randomFestive(forThreeTiers: false)
            )
            snowmen.append(newSnowman)
            selectSnowman(id: newSnowman.id)
            settings.snowmenBuiltCount += 1

            spawnGoldSparkleBurst(at: CGPoint(x: centerX, y: baseY + lowerRadius * 2), count: 15)
            spawnSnowBurst(at: CGPoint(x: centerX, y: baseY + lowerRadius), count: 12)
            return
        }

        snowballs[idx].isDragging = false
        snowballs[idx].vx = max(-220, min(220, snowballs[idx].vx))
        snowballs[idx].vy = max(-250, min(180, snowballs[idx].vy))
    }
}
