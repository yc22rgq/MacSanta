import AppKit
import CoreGraphics

final class HolidayCanvasView: NSView {
    let engine: SnowSimulationEngine

    init(frame: NSRect, engine: SnowSimulationEngine) {
        self.engine = engine
        super.init(frame: frame)
        self.wantsLayer = true
        self.layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    // MARK: - События мыши

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        engine.handleMouseDown(at: point)
        NSCursor.closedHand.set()
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        engine.handleMouseDragged(to: point)
        NSCursor.closedHand.set()
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        engine.handleMouseUp(at: point)
        NSCursor.openHand.set()
        needsDisplay = true
    }

    // MARK: - Отрисовка всей новогодней сцены

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)

        drawSnowdrifts(in: ctx)
        drawTutorialHintIfNeeded(in: ctx)
        drawSnowmen(in: ctx)
        drawSnowballs(in: ctx)
        drawFallingGifts(in: ctx)
        drawSleighSparkles(in: ctx)
        if let flight = engine.activeFlight {
            drawSantaSleigh(flight, in: ctx)
        }
        drawSnowflakes(in: ctx)
        drawPuffs(in: ctx)
    }

    // MARK: - 1. Сугробы на Dock и внизу экрана

    private func drawSnowdrifts(in ctx: CGContext) {
        let cols = engine.driftColumns
        guard cols > 2, bounds.width > 1 else { return }

        // Разбиваем сугроб на непрерывные сегменты с одинаковым baseShelfY (левый низ -> крыша Dock -> правый низ)
        var segments: [[(x: CGFloat, baseY: CGFloat, topY: CGFloat)]] = []
        var currentSegment: [(x: CGFloat, baseY: CGFloat, topY: CGFloat)] = []

        for i in 0..<cols {
            let x = CGFloat(i) / CGFloat(cols - 1) * bounds.width
            let baseY = engine.baseShelfY(atX: x)
            let thickness = engine.driftThickness(atX: x)
            let topY = baseY + thickness

            if let prev = currentSegment.last, abs(prev.baseY - baseY) > 4 {
                if currentSegment.count >= 2 {
                    segments.append(currentSegment)
                }
                currentSegment = [(x, baseY, topY)]
            } else {
                currentSegment.append((x, baseY, topY))
            }
        }
        if currentSegment.count >= 2 {
            segments.append(currentSegment)
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let gradientColors = [
            NSColor(calibratedRed: 0.84, green: 0.91, blue: 0.98, alpha: 0.94).cgColor,
            NSColor(calibratedRed: 0.95, green: 0.98, blue: 1.00, alpha: 0.97).cgColor,
            NSColor(calibratedRed: 1.00, green: 1.00, blue: 1.00, alpha: 0.99).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.55, 1.0]
        let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: locations)

        for seg in segments {
            guard let first = seg.first, let last = seg.last else { continue }
            let baseY = first.baseY
            let isDockRoof = baseY > 2
            let maxThickness = seg.map { $0.topY - baseY }.max() ?? 0
            guard maxThickness > 1.5 else { continue }

            let path = CGMutablePath()
            path.move(to: CGPoint(x: first.x, y: baseY))
            if !isDockRoof {
                path.addLine(to: CGPoint(x: first.x, y: first.topY))
            }

            for idx in 1..<seg.count {
                let prev = seg[idx - 1]
                let curr = seg[idx]
                let mid = CGPoint(x: (prev.x + curr.x) * 0.5, y: (prev.topY + curr.topY) * 0.5)
                path.addQuadCurve(to: mid, control: CGPoint(x: prev.x, y: prev.topY))
            }
            path.addLine(to: CGPoint(x: last.x, y: isDockRoof ? baseY : last.topY))

            if isDockRoof {
                // Мягкая волнистая нижняя кромка сугроба, аккуратно облегающая верхний край Dock без резких углов
                let spanWidth = max(1, last.x - first.x)
                let waveSteps = max(8, Int(spanWidth / 48))
                for step in stride(from: waveSteps - 1, through: 0, by: -1) {
                    let t = CGFloat(step) / CGFloat(waveSteps)
                    let wx = first.x + t * spanWidth
                    // Затухание волны у самых краёв плашки Dock
                    let edgeFade = sin(t * .pi)
                    let dip = (1.8 + 2.4 * abs(sin(t * .pi * 7.0))) * edgeFade
                    let prevT = CGFloat(step + 1) / CGFloat(waveSteps)
                    let midX = first.x + (t + prevT) * 0.5 * spanWidth
                    let midFade = sin((t + prevT) * 0.5 * .pi)
                    let midDip = (2.6 + 2.2 * abs(cos((t + prevT) * 0.5 * .pi * 7.0))) * midFade
                    path.addQuadCurve(
                        to: CGPoint(x: wx, y: baseY - dip),
                        control: CGPoint(x: midX, y: baseY - midDip)
                    )
                }
            } else {
                path.addLine(to: CGPoint(x: last.x, y: baseY))
                path.addLine(to: CGPoint(x: first.x, y: baseY))
            }
            path.closeSubpath()

            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -1),
                blur: 6,
                color: NSColor(calibratedRed: 0.35, green: 0.52, blue: 0.78, alpha: 0.28).cgColor
            )
            ctx.addPath(path)
            ctx.clip()

            let maxTopY = seg.map(\.topY).max() ?? (baseY + 26)
            if let gradient {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: first.x, y: baseY - (isDockRoof ? 5 : 0)),
                    end: CGPoint(x: first.x, y: maxTopY),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            } else {
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fill(bounds)
            }
            ctx.restoreGState()

            // Белоснежный искрящийся гребень поверх сугроба
            let crest = CGMutablePath()
            crest.move(to: CGPoint(x: first.x, y: isDockRoof ? baseY : first.topY))
            for idx in 1..<seg.count {
                let prev = seg[idx - 1]
                let curr = seg[idx]
                let mid = CGPoint(x: (prev.x + curr.x) * 0.5, y: (prev.topY + curr.topY) * 0.5)
                crest.addQuadCurve(to: mid, control: CGPoint(x: prev.x, y: prev.topY))
            }
            crest.addLine(to: CGPoint(x: last.x, y: isDockRoof ? baseY : last.topY))

            ctx.saveGState()
            ctx.addPath(crest)
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.95).cgColor)
            ctx.setLineWidth(2.0)
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Подсветка под курсором на сугробе, когда можно лепить ком
        if engine.activeDragSnowballID == nil,
           let hover = engine.hoveredSnowdriftPoint,
           engine.settings.interactiveSnowEnabled {
            ctx.saveGState()
            let glowRect = CGRect(x: hover.x - 16, y: hover.y - 8, width: 32, height: 16)
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.55).cgColor)
            ctx.fillEllipse(in: glowRect)
            ctx.restoreGState()
        }
    }

    private func drawTutorialHintIfNeeded(in ctx: CGContext) {
        guard engine.settings.showTutorialHint,
              engine.settings.interactiveSnowEnabled,
              engine.snowmen.isEmpty,
              engine.snowballs.isEmpty
        else { return }

        let span = engine.effectiveDockSpan
        let centerX = engine.dockGeometry.hasBottomDock
            ? (span.minX + span.maxX) * 0.5
            : bounds.width * 0.5
        let snowY = engine.surfaceY(atX: centerX)
        let floatOffset = sin(engine.timeElapsed * 2.4) * 3.5

        let text = "⛄ Зажми снег над Dock и покатай мышкой, чтобы слепить снеговика!"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let nsText = text as NSString
        let textSize = nsText.size(withAttributes: attrs)
        let pillRect = CGRect(
            x: centerX - textSize.width * 0.5 - 14,
            y: snowY + 14 + floatOffset,
            width: textSize.width + 28,
            height: textSize.height + 12
        )

        ctx.saveGState()
        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 13, cornerHeight: 13, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 10, color: NSColor.black.withAlphaComponent(0.28).cgColor)
        ctx.addPath(pillPath)
        ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.18, blue: 0.30, alpha: 0.84).cgColor)
        ctx.fillPath()

        ctx.addPath(pillPath)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(1)
        ctx.strokePath()
        ctx.restoreGState()

        nsText.draw(at: CGPoint(x: pillRect.minX + 14, y: pillRect.minY + 6), withAttributes: attrs)
    }

    // MARK: - 2. Снежные комья (с объёмом и текстурой вращения)

    private func drawSnowballs(in ctx: CGContext) {
        for ball in engine.snowballs {
            drawSnowSphere(
                in: ctx,
                center: CGPoint(x: ball.x, y: ball.y),
                radius: ball.radius,
                rollAngle: ball.rollAngle,
                highlighted: ball.isDragging
            )
        }
    }

    private func drawSnowSphere(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        rollAngle: CGFloat,
        highlighted: Bool
    ) {
        ctx.saveGState()
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

        ctx.setShadow(
            offset: CGSize(width: 0, height: -2),
            blur: highlighted ? 10 : 6,
            color: NSColor(calibratedRed: 0.20, green: 0.38, blue: 0.65, alpha: highlighted ? 0.45 : 0.30).cgColor
        )

        // Базовый круг
        ctx.setFillColor(NSColor(calibratedRed: 0.90, green: 0.95, blue: 1.0, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: rect)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        // 3D радиальный градиент снежного шара
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [
            NSColor.white.cgColor,
            NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 1.0).cgColor,
            NSColor(calibratedRed: 0.76, green: 0.86, blue: 0.96, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 0.62, 1.0]) {
            let lightCenter = CGPoint(x: center.x - radius * 0.28, y: center.y + radius * 0.32)
            ctx.drawRadialGradient(
                grad,
                startCenter: lightCenter,
                startRadius: radius * 0.08,
                endCenter: center,
                endRadius: radius * 1.05,
                options: [.drawsAfterEndLocation]
            )
        }

        // Текстурные снежные крапинки, вращающиеся при катании кома!
        for k in 0..<5 {
            let a = rollAngle + CGFloat(k) * (.pi * 2 / 5.0)
            let dist = radius * (k % 2 == 0 ? 0.52 : 0.30)
            let bx = center.x + cos(a) * dist
            let by = center.y + sin(a) * dist
            let dotR = max(1.5, radius * 0.09)
            ctx.setFillColor(NSColor(calibratedRed: 0.72, green: 0.83, blue: 0.95, alpha: 0.55).cgColor)
            ctx.fillEllipse(in: CGRect(x: bx - dotR, y: by - dotR, width: dotR * 2, height: dotR * 2))
        }
        ctx.restoreGState()

        if highlighted {
            ctx.setStrokeColor(NSColor.white.cgColor)
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: rect.insetBy(dx: -1, dy: -1))
        }
        ctx.restoreGState()
    }

    // MARK: - 3. Снеговики в сказочном объёмном стиле

    private func drawSnowmen(in ctx: CGContext) {
        for snowman in engine.snowmen {
            let isSelected = (snowman.id == engine.selectedSnowmanID)
            drawSingleSnowman(snowman, isSelected: isSelected, in: ctx)
        }
    }

    private func drawSingleSnowman(_ snowman: Snowman, isSelected: Bool, in ctx: CGContext) {
        let tiers = snowman.tierCenters()
        guard tiers.count >= 2 else { return }

        ctx.saveGState()

        // Плавная пружинка при сборке/смене декора + лёгкое живое покачивание и дыхание
        let scale = 0.84 + 0.16 * snowman.popAnimation
        let gentleTilt = sin(snowman.swayPhase) * 0.022
        let breathScaleY = 1.0 + sin(snowman.swayPhase * 1.5) * 0.012
        let breathScaleX = 1.0 - sin(snowman.swayPhase * 1.5) * 0.008

        ctx.translateBy(x: snowman.x, y: snowman.baseY)
        ctx.scaleBy(x: scale * breathScaleX, y: scale * breathScaleY)
        ctx.rotate(by: gentleTilt)
        ctx.translateBy(x: -snowman.x, y: -snowman.baseY)

        let bottomTier = tiers[0]
        let bodyTierIndex = tiers.count == 3 ? 1 : 0
        let headTierIndex = tiers.count - 1
        let bodyTier = tiers[bodyTierIndex]
        let headTier = tiers[headTierIndex]

        // 1. Мягкая тень-посадка в сугробе
        ctx.saveGState()
        let shadowRect = CGRect(
            x: snowman.x - bottomTier.radius * 1.15,
            y: snowman.baseY - 4,
            width: bottomTier.radius * 2.30,
            height: max(10, bottomTier.radius * 0.42)
        )
        ctx.setFillColor(NSColor(calibratedRed: 0.48, green: 0.64, blue: 0.84, alpha: 0.36).cgColor)
        ctx.fillEllipse(in: shadowRect)
        ctx.restoreGState()

        // Мягкое золотистое сияние-ореол вокруг выбранного снеговика
        if isSelected {
            ctx.saveGState()
            let haloRect = CGRect(
                x: snowman.x - bottomTier.radius * 1.32,
                y: snowman.baseY - 5,
                width: bottomTier.radius * 2.64,
                height: max(12, bottomTier.radius * 0.52)
            )
            ctx.setShadow(offset: .zero, blur: 10, color: NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.32, alpha: 0.85).cgColor)
            ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.45, alpha: 0.92).cgColor)
            ctx.setLineWidth(2.2)
            ctx.strokeEllipse(in: haloRect)
            ctx.restoreGState()
        }

        // 2. Руки позади туловища (веточки / варежки / метла)
        if snowman.decorations.arms != .garland {
            drawSnowmanArms(
                snowman.decorations.arms,
                bodyCenter: bodyTier.center,
                bodyRadius: bodyTier.radius,
                time: snowman.swayPhase,
                in: ctx
            )
        }

        // 3. Ярусы туловища — слегка приплюснутые пухлые снежные формы с мягкой стыковой тенью
        for (idx, tier) in tiers.enumerated() {
            let isHead = (idx == headTierIndex)
            drawStorybookSnowBodyBall(
                in: ctx,
                center: tier.center,
                radius: tier.radius,
                isHead: isHead
            )
            // Мягкая тень под следующим верхним шаром
            if idx < tiers.count - 1 {
                let nextTier = tiers[idx + 1]
                ctx.saveGState()
                let contactY = tier.center.y + tier.radius * 0.72
                let contactW = nextTier.radius * 1.38
                let contactH = max(5, nextTier.radius * 0.34)
                ctx.setFillColor(NSColor(calibratedRed: 0.56, green: 0.72, blue: 0.90, alpha: 0.30).cgColor)
                ctx.fillEllipse(in: CGRect(x: tier.center.x - contactW * 0.5, y: contactY - contactH * 0.5, width: contactW, height: contactH))
                ctx.restoreGState()
            }
        }

        // 4. Пуговки-угольки на животе с объёмным бликом
        drawCoalButtons(on: tiers, headIndex: headTierIndex, in: ctx)

        // 5. Если выбрана гирлянда — рисуем руки + светящуюся гирлянду спереди поверх животика!
        if snowman.decorations.arms == .garland {
            drawSnowmanArms(
                .garland,
                bodyCenter: bodyTier.center,
                bodyRadius: bodyTier.radius,
                time: snowman.swayPhase,
                in: ctx
            )
        }

        // 6. Уютный вязаный шарф с узлом и бахромой
        drawSnowmanScarf(
            snowman.decorations.scarf,
            neckPoint: CGPoint(x: headTier.center.x, y: headTier.center.y - headTier.radius * 0.76),
            headRadius: headTier.radius,
            sway: snowman.swayPhase,
            in: ctx
        )

        // 7. Живое лицо с румяными щёчками и морганием
        let blinkCycle = (engine.timeElapsed + snowman.blinkOffset).truncatingRemainder(dividingBy: 4.2)
        let isBlinking = blinkCycle > 4.02
        drawSnowmanFace(
            face: snowman.decorations.face,
            nose: snowman.decorations.nose,
            headCenter: headTier.center,
            headRadius: headTier.radius,
            isBlinking: isBlinking,
            in: ctx
        )

        // 8. Детализированный головной убор
        drawSnowmanHat(
            snowman.decorations.hat,
            headCenter: headTier.center,
            headRadius: headTier.radius,
            sway: snowman.swayPhase,
            in: ctx
        )

        ctx.restoreGState()
    }

    private func drawStorybookSnowBodyBall(in ctx: CGContext, center: CGPoint, radius: CGFloat, isHead: Bool) {
        ctx.saveGState()
        // Слегка пухлая сказочная форма (шире, чем выше, особенно у нижних комьев)
        let rx = isHead ? radius * 1.03 : radius * 1.09
        let ry = isHead ? radius * 0.98 : radius * 0.94
        let rect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)

        ctx.setShadow(
            offset: CGSize(width: 0, height: -2),
            blur: 7,
            color: NSColor(calibratedRed: 0.28, green: 0.46, blue: 0.72, alpha: 0.28).cgColor
        )
        ctx.setFillColor(NSColor(calibratedRed: 0.95, green: 0.98, blue: 1.0, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: rect)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()

        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = [
            NSColor.white.cgColor,
            NSColor(calibratedRed: 0.95, green: 0.98, blue: 1.0, alpha: 1.0).cgColor,
            NSColor(calibratedRed: 0.80, green: 0.89, blue: 0.98, alpha: 1.0).cgColor,
            NSColor(calibratedRed: 0.70, green: 0.82, blue: 0.95, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.52, 0.84, 1.0]) {
            let lightCenter = CGPoint(x: center.x - rx * 0.28, y: center.y + ry * 0.34)
            ctx.drawRadialGradient(
                grad,
                startCenter: lightCenter,
                startRadius: radius * 0.08,
                endCenter: CGPoint(x: center.x + rx * 0.14, y: center.y - ry * 0.18),
                endRadius: rx * 1.18,
                options: [.drawsAfterEndLocation]
            )
        }

        // Тёплый снежный контровой блик сверху слева
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.65).cgColor)
        ctx.fillEllipse(in: CGRect(
            x: center.x - rx * 0.56,
            y: center.y + ry * 0.24,
            width: rx * 0.42,
            height: ry * 0.26
        ))
        ctx.restoreGState()

        // Тонкий деликатный ледяной контур для чёткости на светлых обоях
        ctx.setStrokeColor(NSColor(calibratedRed: 0.68, green: 0.80, blue: 0.94, alpha: 0.42).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokeEllipse(in: rect)
        ctx.restoreGState()
    }

    private func drawCoalButtons(on tiers: [(center: CGPoint, radius: CGFloat)], headIndex: Int, in ctx: CGContext) {
        ctx.saveGState()
        for idx in 0..<headIndex {
            let tier = tiers[idx]
            let offsets: [CGFloat] = (idx == 0 && tiers.count == 2) ? [-0.26, 0.06, 0.36] : (idx == 1 ? [-0.22, 0.18] : [0.05])
            for off in offsets {
                let by = tier.center.y + tier.radius * off
                let r = max(2.6, tier.radius * 0.115)
                let rect = CGRect(x: tier.center.x - r, y: by - r, width: r * 2, height: r * 2)

                ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 2, color: NSColor.black.withAlphaComponent(0.25).cgColor)
                ctx.setFillColor(NSColor(calibratedRed: 0.15, green: 0.17, blue: 0.22, alpha: 1.0).cgColor)
                ctx.fillEllipse(in: rect)
                ctx.setShadow(offset: .zero, blur: 0, color: nil)

                // Блик на пуговке
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.55).cgColor)
                ctx.fillEllipse(in: CGRect(x: tier.center.x - r * 0.45, y: by + r * 0.12, width: r * 0.55, height: r * 0.55))
            }
        }
        ctx.restoreGState()
    }

    private func drawSnowmanArms(
        _ style: SnowmanArmStyle,
        bodyCenter: CGPoint,
        bodyRadius: CGFloat,
        time: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()
        let wave = sin(time * 1.5) * 4.5

        let barkDark = NSColor(calibratedRed: 0.40, green: 0.24, blue: 0.13, alpha: 1.0)
        let barkLight = NSColor(calibratedRed: 0.56, green: 0.36, blue: 0.20, alpha: 1.0)
        let lineW = max(2.8, bodyRadius * 0.12)

        let leftStart = CGPoint(x: bodyCenter.x - bodyRadius * 0.85, y: bodyCenter.y + bodyRadius * 0.16)
        let leftCtrl = CGPoint(x: bodyCenter.x - bodyRadius * 1.28, y: bodyCenter.y + bodyRadius * 0.24)
        let leftEnd = CGPoint(x: bodyCenter.x - bodyRadius * 1.66, y: bodyCenter.y + bodyRadius * 0.64 + wave)

        let rightStart = CGPoint(x: bodyCenter.x + bodyRadius * 0.85, y: bodyCenter.y + bodyRadius * 0.16)
        let rightCtrl = CGPoint(x: bodyCenter.x + bodyRadius * 1.28, y: bodyCenter.y + bodyRadius * 0.22)
        let rightEnd = CGPoint(x: bodyCenter.x + bodyRadius * 1.66, y: bodyCenter.y + bodyRadius * 0.58 - wave)

        // Изогнутые деревянные веточки
        ctx.setLineCap(.round)
        ctx.setStrokeColor(barkDark.cgColor)
        ctx.setLineWidth(lineW)
        ctx.move(to: leftStart)
        ctx.addQuadCurve(to: leftEnd, control: leftCtrl)
        ctx.move(to: rightStart)
        ctx.addQuadCurve(to: rightEnd, control: rightCtrl)
        ctx.strokePath()

        ctx.setStrokeColor(barkLight.cgColor)
        ctx.setLineWidth(lineW * 0.45)
        ctx.move(to: CGPoint(x: leftStart.x, y: leftStart.y + 1))
        ctx.addQuadCurve(to: CGPoint(x: leftEnd.x, y: leftEnd.y + 1), control: leftCtrl)
        ctx.move(to: CGPoint(x: rightStart.x, y: rightStart.y + 1))
        ctx.addQuadCurve(to: CGPoint(x: rightEnd.x, y: rightEnd.y + 1), control: rightCtrl)
        ctx.strokePath()

        if style == .mittens {
            // Уютные красные вязаные варежки с белой опушкой на концах веточек!
            drawMitten(at: leftEnd, facingLeft: true, scale: max(0.85, bodyRadius / 26.0), in: ctx)
            drawMitten(at: rightEnd, facingLeft: false, scale: max(0.85, bodyRadius / 26.0), in: ctx)
        } else {
            // Пальчики-веточки
            ctx.setStrokeColor(barkDark.cgColor)
            ctx.setLineWidth(max(2.0, lineW * 0.72))
            ctx.move(to: CGPoint(x: (leftCtrl.x + leftEnd.x) * 0.5, y: (leftCtrl.y + leftEnd.y) * 0.5))
            ctx.addLine(to: CGPoint(x: leftEnd.x + 5, y: leftEnd.y + 9))
            ctx.move(to: CGPoint(x: (leftCtrl.x + leftEnd.x) * 0.55, y: (leftCtrl.y + leftEnd.y) * 0.5))
            ctx.addLine(to: CGPoint(x: leftEnd.x - 6, y: leftEnd.y - 4))

            ctx.move(to: CGPoint(x: (rightCtrl.x + rightEnd.x) * 0.5, y: (rightCtrl.y + rightEnd.y) * 0.5))
            ctx.addLine(to: CGPoint(x: rightEnd.x - 5, y: rightEnd.y + 9))
            ctx.move(to: CGPoint(x: (rightCtrl.x + rightEnd.x) * 0.55, y: (rightCtrl.y + rightEnd.y) * 0.5))
            ctx.addLine(to: CGPoint(x: rightEnd.x + 6, y: rightEnd.y - 4))
            ctx.strokePath()
        }

        if style == .broom {
            // Сказочная метла с соломенным веником и красной перевязкой
            let handleBottom = CGPoint(x: rightEnd.x + 6, y: bodyCenter.y - bodyRadius * 1.15)
            let handleTop = CGPoint(x: rightEnd.x - 5, y: rightEnd.y + 22)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.55, green: 0.35, blue: 0.16, alpha: 1.0).cgColor)
            ctx.setLineWidth(3.4)
            ctx.move(to: handleBottom)
            ctx.addLine(to: handleTop)
            ctx.strokePath()

            let brush = CGMutablePath()
            brush.move(to: handleTop)
            brush.addLine(to: CGPoint(x: handleTop.x - 14, y: handleTop.y + 22))
            brush.addQuadCurve(to: CGPoint(x: handleTop.x + 11, y: handleTop.y + 24), control: CGPoint(x: handleTop.x - 2, y: handleTop.y + 28))
            brush.closeSubpath()
            ctx.addPath(brush)
            ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.70, blue: 0.32, alpha: 1.0).cgColor)
            ctx.fillPath()

            // Красная ленточка на метле
            ctx.setStrokeColor(NSColor(calibratedRed: 0.86, green: 0.18, blue: 0.22, alpha: 1.0).cgColor)
            ctx.setLineWidth(3.0)
            ctx.move(to: CGPoint(x: handleTop.x - 5, y: handleTop.y + 3))
            ctx.addLine(to: CGPoint(x: handleTop.x + 4, y: handleTop.y + 4))
            ctx.strokePath()
        } else if style == .garland {
            // Светящаяся праздничная гирлянда в лапках!
            drawMitten(at: leftEnd, facingLeft: true, scale: max(0.8, bodyRadius / 28.0), in: ctx)
            drawMitten(at: rightEnd, facingLeft: false, scale: max(0.8, bodyRadius / 28.0), in: ctx)

            let sagPoint = CGPoint(x: bodyCenter.x, y: bodyCenter.y - bodyRadius * 0.42)
            let wire = CGMutablePath()
            wire.move(to: leftEnd)
            wire.addQuadCurve(to: rightEnd, control: sagPoint)
            ctx.addPath(wire)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.14, green: 0.32, blue: 0.20, alpha: 0.92).cgColor)
            ctx.setLineWidth(1.8)
            ctx.strokePath()

            let bulbColors: [NSColor] = [
                NSColor(calibratedRed: 1.0, green: 0.28, blue: 0.30, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.22, alpha: 1.0),
                NSColor(calibratedRed: 0.20, green: 0.92, blue: 0.54, alpha: 1.0),
                NSColor(calibratedRed: 0.32, green: 0.75, blue: 1.0, alpha: 1.0)
            ]
            for i in 0...6 {
                let t = CGFloat(i) / 6.0
                let bx = pow(1 - t, 2) * leftEnd.x + 2 * (1 - t) * t * sagPoint.x + pow(t, 2) * rightEnd.x
                let by = pow(1 - t, 2) * leftEnd.y + 2 * (1 - t) * t * sagPoint.y + pow(t, 2) * rightEnd.y
                let color = bulbColors[(i + Int(time * 2.2)) % bulbColors.count]
                let twinkle = 0.82 + 0.18 * sin(time * 5.0 + CGFloat(i))
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: 8, color: color.cgColor)
                ctx.setFillColor(color.withAlphaComponent(twinkle).cgColor)
                ctx.fillEllipse(in: CGRect(x: bx - 3.6, y: by - 3.6, width: 7.2, height: 7.2))
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
                ctx.fillEllipse(in: CGRect(x: bx - 1.3, y: by - 1.3, width: 2.6, height: 2.6))
                ctx.restoreGState()
            }
        }

        ctx.restoreGState()
    }

    private func drawMitten(at pos: CGPoint, facingLeft: Bool, scale: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: pos.x, y: pos.y)
        ctx.rotate(by: facingLeft ? 0.35 : -0.35)
        ctx.scaleBy(x: scale, y: scale)

        // Красная варежка
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.16, blue: 0.22, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6.5, y: -5.5, width: 13, height: 15))
        // Большой пальчик
        let thumbX: CGFloat = facingLeft ? 4.2 : -9.2
        ctx.fillEllipse(in: CGRect(x: thumbX, y: -1, width: 5.5, height: 7.5))
        // Белая пушистая манжета
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -7, y: -7.5, width: 14, height: 4.8), cornerWidth: 2.4, cornerHeight: 2.4, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private func drawSnowmanScarf(
        _ style: SnowmanScarfStyle,
        neckPoint: CGPoint,
        headRadius: CGFloat,
        sway: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()

        let (primary, stripe, darkEdge): (NSColor, NSColor, NSColor) = {
            switch style {
            case .redStriped:
                return (
                    NSColor(calibratedRed: 0.88, green: 0.16, blue: 0.22, alpha: 1.0),
                    NSColor(calibratedRed: 0.99, green: 0.97, blue: 0.92, alpha: 1.0),
                    NSColor(calibratedRed: 0.62, green: 0.08, blue: 0.13, alpha: 1.0)
                )
            case .emerald:
                return (
                    NSColor(calibratedRed: 0.12, green: 0.56, blue: 0.35, alpha: 1.0),
                    NSColor(calibratedRed: 0.98, green: 0.84, blue: 0.32, alpha: 1.0),
                    NSColor(calibratedRed: 0.06, green: 0.36, blue: 0.22, alpha: 1.0)
                )
            case .nordicBlue:
                return (
                    NSColor(calibratedRed: 0.18, green: 0.48, blue: 0.84, alpha: 1.0),
                    NSColor.white,
                    NSColor(calibratedRed: 0.10, green: 0.30, blue: 0.58, alpha: 1.0)
                )
            case .golden:
                return (
                    NSColor(calibratedRed: 0.94, green: 0.68, blue: 0.16, alpha: 1.0),
                    NSColor(calibratedRed: 0.78, green: 0.18, blue: 0.18, alpha: 1.0),
                    NSColor(calibratedRed: 0.66, green: 0.44, blue: 0.08, alpha: 1.0)
                )
            case .berryPlum:
                return (
                    NSColor(calibratedRed: 0.58, green: 0.18, blue: 0.52, alpha: 1.0),
                    NSColor(calibratedRed: 0.98, green: 0.82, blue: 0.90, alpha: 1.0),
                    NSColor(calibratedRed: 0.38, green: 0.10, blue: 0.34, alpha: 1.0)
                )
            case .none:
                return (.red, .white, .darkGray)
            }
        }()

        // Свисающий кончик шарфа с бахромой (рисуем чуть позади воротника)
        let breeze = CGFloat(engine.settings.windStrength) * 8 + sin(sway * 2.1) * 3.8
        let tx = neckPoint.x + headRadius * 0.42
        let tailWidth = max(9.5, headRadius * 0.44)
        let tailLen = headRadius * 1.15
        let tailEnd = CGPoint(x: tx + 5 + breeze, y: neckPoint.y - tailLen)

        let tailPath = CGMutablePath()
        tailPath.move(to: CGPoint(x: tx - tailWidth * 0.45, y: neckPoint.y))
        tailPath.addQuadCurve(
            to: CGPoint(x: tailEnd.x - tailWidth * 0.45, y: tailEnd.y),
            control: CGPoint(x: tx - tailWidth * 0.3 + breeze * 0.45, y: neckPoint.y - tailLen * 0.5)
        )
        tailPath.addLine(to: CGPoint(x: tailEnd.x + tailWidth * 0.55, y: tailEnd.y + 2))
        tailPath.addQuadCurve(
            to: CGPoint(x: tx + tailWidth * 0.48, y: neckPoint.y),
            control: CGPoint(x: tx + tailWidth * 0.48 + breeze * 0.45, y: neckPoint.y - tailLen * 0.48)
        )
        tailPath.closeSubpath()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 4, color: NSColor.black.withAlphaComponent(0.22).cgColor)
        ctx.addPath(tailPath)
        ctx.setFillColor(primary.cgColor)
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        // Полоски на кончике шарфа
        ctx.addPath(tailPath)
        ctx.clip()
        ctx.setFillColor(stripe.withAlphaComponent(0.88).cgColor)
        ctx.fill(CGRect(x: tailEnd.x - 16, y: tailEnd.y + 8, width: 32, height: 3.5))
        ctx.fill(CGRect(x: tailEnd.x - 16, y: tailEnd.y + 18, width: 32, height: 3.0))
        ctx.restoreGState()

        // Бахрома на конце шарфа
        ctx.setStrokeColor(stripe.cgColor)
        ctx.setLineWidth(1.5)
        ctx.setLineCap(.round)
        for f in 0..<4 {
            let frac = CGFloat(f) / 3.0
            let fx = (tailEnd.x - tailWidth * 0.4) + frac * tailWidth * 0.9
            ctx.move(to: CGPoint(x: fx, y: tailEnd.y + 1))
            ctx.addLine(to: CGPoint(x: fx + breeze * 0.14, y: tailEnd.y - 5.5))
        }
        ctx.strokePath()

        // Воротник шарфа — мягкая изогнутая дуга вокруг шеи
        let w = headRadius * 1.72
        let h = max(8.5, headRadius * 0.44)
        let collarRect = CGRect(x: neckPoint.x - w * 0.5, y: neckPoint.y - h * 0.5, width: w, height: h)
        let collarPath = CGPath(roundedRect: collarRect, cornerWidth: h * 0.48, cornerHeight: h * 0.48, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: NSColor.black.withAlphaComponent(0.22).cgColor)
        ctx.addPath(collarPath)
        ctx.setFillColor(primary.cgColor)
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        ctx.addPath(collarPath)
        ctx.clip()
        ctx.setFillColor(stripe.withAlphaComponent(0.88).cgColor)
        for sx in stride(from: collarRect.minX + 6, to: collarRect.maxX - 4, by: 10) {
            ctx.fill(CGRect(x: sx, y: collarRect.minY, width: 3.2, height: collarRect.height))
        }
        ctx.restoreGState()

        ctx.addPath(collarPath)
        ctx.setStrokeColor(darkEdge.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokePath()

        // Узелок шарфа сбоку
        let knotR = max(4.5, h * 0.56)
        let knotRect = CGRect(x: tx - knotR * 0.85, y: neckPoint.y - knotR * 0.85, width: knotR * 1.7, height: knotR * 1.65)
        ctx.setFillColor(primary.cgColor)
        ctx.fillEllipse(in: knotRect)
        ctx.setStrokeColor(darkEdge.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokeEllipse(in: knotRect)

        ctx.restoreGState()
    }

    private func drawSnowmanFace(
        face: SnowmanFaceStyle,
        nose: SnowmanNoseStyle,
        headCenter: CGPoint,
        headRadius: CGFloat,
        isBlinking: Bool,
        in ctx: CGContext
    ) {
        ctx.saveGState()
        let eyeY = headCenter.y + headRadius * 0.22
        let eyeOffset = headRadius * 0.35
        let eyeR = max(2.4, headRadius * 0.14)

        // Милые румяные щёчки!
        let cheekY = headCenter.y - headRadius * 0.04
        let cheekX = headRadius * 0.50
        let cheekW = headRadius * 0.34
        let cheekH = headRadius * 0.20
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.56, alpha: 0.38).cgColor)
        ctx.fillEllipse(in: CGRect(x: headCenter.x - cheekX - cheekW * 0.5, y: cheekY - cheekH * 0.5, width: cheekW, height: cheekH))
        ctx.fillEllipse(in: CGRect(x: headCenter.x + cheekX - cheekW * 0.5, y: cheekY - cheekH * 0.5, width: cheekW, height: cheekH))

        // Глазки (с живым морганием!)
        switch face {
        case .classic:
            if isBlinking {
                drawHappyArcEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, in: ctx)
                drawHappyArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY), radius: eyeR, in: ctx)
            } else {
                drawGlossyEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, in: ctx)
                drawGlossyEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY), radius: eyeR, in: ctx)
            }

        case .joyful:
            drawHappyArcEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY - 1), radius: eyeR * 1.1, in: ctx)
            drawHappyArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY - 1), radius: eyeR * 1.1, in: ctx)

        case .wink:
            if isBlinking {
                drawHappyArcEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, in: ctx)
            } else {
                drawGlossyEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, in: ctx)
            }
            drawHappyArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY - 1), radius: eyeR * 1.15, in: ctx)

        case .sunglasses:
            let glassW = headRadius * 0.62
            let glassH = headRadius * 0.40
            let leftRect = CGRect(x: headCenter.x - eyeOffset - glassW * 0.54, y: eyeY - glassH * 0.5, width: glassW, height: glassH)
            let rightRect = CGRect(x: headCenter.x + eyeOffset - glassW * 0.46, y: eyeY - glassH * 0.5, width: glassW, height: glassH)
            let leftPath = CGPath(roundedRect: leftRect, cornerWidth: 4, cornerHeight: 4, transform: nil)
            let rightPath = CGPath(roundedRect: rightRect, cornerWidth: 4, cornerHeight: 4, transform: nil)

            ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.11, blue: 0.18, alpha: 0.96).cgColor)
            ctx.addPath(leftPath)
            ctx.addPath(rightPath)
            ctx.fillPath()

            // Голубой зимний блик на линзах
            ctx.setStrokeColor(NSColor(calibratedRed: 0.45, green: 0.85, blue: 1.0, alpha: 0.55).cgColor)
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: leftRect.minX + 3, y: leftRect.minY + 3))
            ctx.addLine(to: CGPoint(x: leftRect.midX, y: leftRect.maxY - 2))
            ctx.move(to: CGPoint(x: rightRect.minX + 3, y: rightRect.minY + 3))
            ctx.addLine(to: CGPoint(x: rightRect.midX, y: rightRect.maxY - 2))
            ctx.strokePath()

            ctx.setStrokeColor(NSColor(calibratedWhite: 0.12, alpha: 1.0).cgColor)
            ctx.setLineWidth(2.2)
            ctx.move(to: CGPoint(x: leftRect.maxX - 1, y: eyeY + 1))
            ctx.addLine(to: CGPoint(x: rightRect.minX + 1, y: eyeY + 1))
            ctx.strokePath()
        }

        // Тёплая улыбка из аккуратных угольков
        ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.24, alpha: 0.94).cgColor)
        for step in -2...2 {
            let angle = -0.5 * .pi + CGFloat(step) * 0.24
            let smileR = headRadius * 0.44
            let sx = headCenter.x + cos(angle) * smileR
            let sy = headCenter.y - headRadius * 0.02 + sin(angle) * smileR * 0.70
            let dotR: CGFloat = (abs(step) == 2) ? 1.4 : 1.75
            ctx.fillEllipse(in: CGRect(x: sx - dotR, y: sy - dotR, width: dotR * 2, height: dotR * 2))
        }

        // Объёмный нос
        let noseY = headCenter.y + headRadius * 0.01
        switch nose {
        case .carrot:
            let carrot = CGMutablePath()
            let baseH = headRadius * 0.17
            carrot.move(to: CGPoint(x: headCenter.x - 1.5, y: noseY + baseH))
            carrot.addQuadCurve(
                to: CGPoint(x: headCenter.x + headRadius * 0.88, y: noseY + 1.5),
                control: CGPoint(x: headCenter.x + headRadius * 0.45, y: noseY + baseH * 0.8)
            )
            carrot.addQuadCurve(
                to: CGPoint(x: headCenter.x - 1.5, y: noseY - baseH * 0.85),
                control: CGPoint(x: headCenter.x + headRadius * 0.42, y: noseY - baseH * 0.75)
            )
            carrot.closeSubpath()

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor.black.withAlphaComponent(0.22).cgColor)
            ctx.addPath(carrot)
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.48, blue: 0.10, alpha: 1.0).cgColor)
            ctx.fillPath()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)

            // Детали-бороздки на морковке и верхний блик
            ctx.addPath(carrot)
            ctx.clip()
            ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.30, blue: 0.04, alpha: 0.55).cgColor)
            ctx.setLineWidth(1.0)
            for ridge in [0.22, 0.46, 0.66] as [CGFloat] {
                let rx = headCenter.x + headRadius * ridge
                ctx.move(to: CGPoint(x: rx, y: noseY - baseH))
                ctx.addLine(to: CGPoint(x: rx - 1, y: noseY + baseH * 0.5))
            }
            ctx.strokePath()
            ctx.restoreGState()

        case .redButton:
            let r = max(3.6, headRadius * 0.19)
            let rect = CGRect(x: headCenter.x - r, y: noseY - r, width: r * 2, height: r * 2)
            ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 2.5, color: NSColor.black.withAlphaComponent(0.25).cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.16, blue: 0.24, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: rect)
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.65).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - r * 0.45, y: noseY + r * 0.15, width: r * 0.55, height: r * 0.55))

        case .pinecone:
            let r = max(3.8, headRadius * 0.20)
            ctx.setFillColor(NSColor(calibratedRed: 0.50, green: 0.30, blue: 0.14, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - r * 0.6, y: noseY - r * 0.85, width: r * 2.1, height: r * 1.65))
            ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.18, blue: 0.08, alpha: 0.7).cgColor)
            ctx.setLineWidth(1.0)
            ctx.strokeEllipse(in: CGRect(x: headCenter.x - r * 0.6, y: noseY - r * 0.85, width: r * 2.1, height: r * 1.65))
        }

        ctx.restoreGState()
    }

    private func drawGlossyEye(at center: CGPoint, radius: CGFloat, in ctx: CGContext) {
        ctx.setFillColor(NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.17, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        // Большой и малый живые блики
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.45, y: center.y + radius * 0.12, width: radius * 0.68, height: radius * 0.68))
        ctx.fillEllipse(in: CGRect(x: center.x + radius * 0.15, y: center.y - radius * 0.42, width: radius * 0.34, height: radius * 0.34))
    }

    private func drawHappyArcEye(at center: CGPoint, radius: CGFloat, in ctx: CGContext) {
        ctx.setStrokeColor(NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.20, alpha: 1.0).cgColor)
        ctx.setLineWidth(max(1.8, radius * 0.65))
        ctx.setLineCap(.round)
        ctx.addArc(center: CGPoint(x: center.x, y: center.y - radius * 0.25), radius: radius * 1.05, startAngle: 0.18 * .pi, endAngle: 0.82 * .pi, clockwise: false)
        ctx.strokePath()
    }

    private func drawSnowmanHat(
        _ style: SnowmanHatStyle,
        headCenter: CGPoint,
        headRadius: CGFloat,
        sway: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()
        let topY = headCenter.y + headRadius * 0.74

        switch style {
        case .topHat:
            // Изящный цилиндр слегка набекрень с лентой и веточкой остролиста!
            ctx.translateBy(x: headCenter.x, y: topY)
            ctx.rotate(by: -0.09)

            let brimW = headRadius * 2.05
            let brimRect = CGRect(x: -brimW * 0.5, y: -3, width: brimW, height: 6.5)
            ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: NSColor.black.withAlphaComponent(0.28).cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 0.13, green: 0.14, blue: 0.18, alpha: 1.0).cgColor)
            ctx.addPath(CGPath(roundedRect: brimRect, cornerWidth: 3.2, cornerHeight: 3.2, transform: nil))
            ctx.fillPath()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)

            // Слегка расклешённая тулья цилиндра
            let crownBottomW = headRadius * 1.24
            let crownTopW = headRadius * 1.38
            let crownH = headRadius * 1.22
            let crown = CGMutablePath()
            crown.move(to: CGPoint(x: -crownBottomW * 0.5, y: 2))
            crown.addLine(to: CGPoint(x: -crownTopW * 0.5, y: 2 + crownH))
            crown.addQuadCurve(to: CGPoint(x: crownTopW * 0.5, y: 2 + crownH), control: CGPoint(x: 0, y: 6 + crownH))
            crown.addLine(to: CGPoint(x: crownBottomW * 0.5, y: 2))
            crown.closeSubpath()
            ctx.addPath(crown)
            ctx.setFillColor(NSColor(calibratedRed: 0.15, green: 0.16, blue: 0.21, alpha: 1.0).cgColor)
            ctx.fillPath()

            // Шёлковый вертикальный блик на цилиндре
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.14).cgColor)
            ctx.fill(CGRect(x: -crownBottomW * 0.30, y: 6, width: crownBottomW * 0.18, height: crownH - 6))

            // Алая лента
            ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.16, blue: 0.22, alpha: 1.0).cgColor)
            ctx.fill(CGRect(x: -crownBottomW * 0.51, y: 3, width: crownBottomW * 1.02, height: 6))

            // Веточка остролиста (2 зелёных листика + 2 красные ягодки)
            ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.62, blue: 0.30, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: crownBottomW * 0.14, y: 5, width: 10, height: 5))
            ctx.fillEllipse(in: CGRect(x: crownBottomW * 0.22, y: 8, width: 9, height: 5))
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.22, blue: 0.25, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: crownBottomW * 0.20, y: 6, width: 4.2, height: 4.2))
            ctx.fillEllipse(in: CGRect(x: crownBottomW * 0.28, y: 5.5, width: 4.0, height: 4.0))

        case .santaHat:
            // Плюшевый бархатный колпак Санты с пушистыми облачками меха и большим помпоном!
            let tipBounce = sin(sway * 1.8) * 2.5
            let tipPoint = CGPoint(x: headCenter.x + headRadius * 1.08, y: topY + headRadius * 0.58 + tipBounce)

            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: headCenter.x - headRadius * 0.90, y: topY))
            cone.addCurve(
                to: tipPoint,
                control1: CGPoint(x: headCenter.x - headRadius * 0.45, y: topY + headRadius * 1.55),
                control2: CGPoint(x: headCenter.x + headRadius * 0.82, y: topY + headRadius * 1.48)
            )
            cone.addQuadCurve(
                to: CGPoint(x: headCenter.x + headRadius * 0.88, y: topY),
                control: CGPoint(x: headCenter.x + headRadius * 0.95, y: topY + headRadius * 0.35)
            )
            cone.closeSubpath()

            ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: NSColor.black.withAlphaComponent(0.22).cgColor)
            ctx.addPath(cone)
            ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.12, blue: 0.18, alpha: 1.0).cgColor)
            ctx.fillPath()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)

            // Пушистая меховая опушка из мягких кружочков-облачков
            ctx.setFillColor(NSColor.white.cgColor)
            let puffCount = 7
            for p in 0..<puffCount {
                let frac = CGFloat(p) / CGFloat(puffCount - 1)
                let px = (headCenter.x - headRadius * 0.88) + frac * (headRadius * 1.76)
                let py = topY + sin(frac * .pi) * 2.5
                let pr = max(4.2, headRadius * 0.23)
                ctx.fillEllipse(in: CGRect(x: px - pr, y: py - pr * 0.8, width: pr * 2, height: pr * 1.7))
            }

            // Большой пушистый помпон
            let pomR = max(5.2, headRadius * 0.30)
            ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 4, color: NSColor(calibratedRed: 0.55, green: 0.68, blue: 0.85, alpha: 0.4).cgColor)
            ctx.fillEllipse(in: CGRect(x: tipPoint.x - pomR, y: tipPoint.y - pomR, width: pomR * 2, height: pomR * 2))

        case .bucket:
            // Обаятельное жестяное ведёрко набекрень со снежной шапочкой сверху
            ctx.translateBy(x: headCenter.x, y: topY)
            ctx.rotate(by: -0.16)
            let bw = headRadius * 1.56
            let bh = headRadius * 1.20
            let bucket = CGMutablePath()
            bucket.move(to: CGPoint(x: -bw * 0.54, y: -3))
            bucket.addLine(to: CGPoint(x: -bw * 0.38, y: bh))
            bucket.addLine(to: CGPoint(x: bw * 0.38, y: bh))
            bucket.addLine(to: CGPoint(x: bw * 0.54, y: -3))
            bucket.closeSubpath()

            ctx.saveGState()
            ctx.addPath(bucket)
            ctx.clip()
            let cs = CGColorSpaceCreateDeviceRGB()
            let metalColors = [
                NSColor(calibratedRed: 0.48, green: 0.56, blue: 0.68, alpha: 1.0).cgColor,
                NSColor(calibratedRed: 0.84, green: 0.90, blue: 0.96, alpha: 1.0).cgColor,
                NSColor(calibratedRed: 0.52, green: 0.60, blue: 0.72, alpha: 1.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: metalColors, locations: [0, 0.42, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: -bw * 0.5, y: 0), end: CGPoint(x: bw * 0.5, y: 0), options: [])
            }
            ctx.restoreGState()

            ctx.addPath(bucket)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.36, green: 0.44, blue: 0.54, alpha: 1.0).cgColor)
            ctx.setLineWidth(1.4)
            ctx.strokePath()

            // Снежок на макушке ведра
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -bw * 0.34, y: bh - 3, width: bw * 0.68, height: 7))

        case .beanie:
            // Тёплая скандинавская вязаная шапка в полоску с пышным помпоном
            let domeRect = CGRect(x: headCenter.x - headRadius * 0.90, y: topY - headRadius * 0.42, width: headRadius * 1.80, height: headRadius * 1.56)
            ctx.saveGState()
            ctx.clip(to: CGRect(x: domeRect.minX - 4, y: topY - 2, width: domeRect.width + 8, height: headRadius * 1.6))
            ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.48, blue: 0.82, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: domeRect)

            // Белая и золотая полоски на шапке
            ctx.addEllipse(in: domeRect)
            ctx.clip()
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.90).cgColor)
            ctx.fill(CGRect(x: domeRect.minX, y: topY + headRadius * 0.34, width: domeRect.width, height: 4.5))
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.24, alpha: 1.0).cgColor)
            ctx.fill(CGRect(x: domeRect.minX, y: topY + headRadius * 0.52, width: domeRect.width, height: 3.5))
            ctx.restoreGState()

            // Рельефный отворот шапки
            let cuffRect = CGRect(x: headCenter.x - headRadius * 0.95, y: topY - 4, width: headRadius * 1.90, height: 8.5)
            let cuffPath = CGPath(roundedRect: cuffRect, cornerWidth: 4.2, cornerHeight: 4.2, transform: nil)
            ctx.addPath(cuffPath)
            ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.76, blue: 0.24, alpha: 1.0).cgColor)
            ctx.fillPath()
            // Рельеф вязки на отвороте
            ctx.setStrokeColor(NSColor(calibratedRed: 0.76, green: 0.56, blue: 0.12, alpha: 0.5).cgColor)
            ctx.setLineWidth(1.1)
            for rx in stride(from: cuffRect.minX + 6, to: cuffRect.maxX - 4, by: 6) {
                ctx.move(to: CGPoint(x: rx, y: cuffRect.minY + 1.5))
                ctx.addLine(to: CGPoint(x: rx, y: cuffRect.maxY - 1.5))
            }
            ctx.strokePath()

            // Пышный помпон сверху
            let pomR = max(5.2, headRadius * 0.28)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - pomR, y: topY + headRadius * 1.02 - pomR, width: pomR * 2, height: pomR * 2))

        case .antlers:
            // Красный ободок с оленьими рожками и золотыми бубенцами!
            ctx.setStrokeColor(NSColor(calibratedRed: 0.86, green: 0.16, blue: 0.22, alpha: 1.0).cgColor)
            ctx.setLineWidth(3.2)
            ctx.addArc(center: CGPoint(x: headCenter.x, y: headCenter.y + headRadius * 0.10), radius: headRadius * 0.92, startAngle: 0.16 * .pi, endAngle: 0.84 * .pi, clockwise: false)
            ctx.strokePath()

            ctx.setStrokeColor(NSColor(calibratedRed: 0.54, green: 0.34, blue: 0.16, alpha: 1.0).cgColor)
            ctx.setLineWidth(max(2.8, headRadius * 0.15))
            ctx.setLineCap(.round)
            for sign in [-1.0, 1.0] as [CGFloat] {
                let start = CGPoint(x: headCenter.x + sign * headRadius * 0.42, y: topY)
                let tip = CGPoint(x: headCenter.x + sign * headRadius * 1.08, y: topY + headRadius * 1.02)
                ctx.move(to: start)
                ctx.addQuadCurve(to: tip, control: CGPoint(x: headCenter.x + sign * headRadius * 0.85, y: topY + headRadius * 0.38))
                ctx.move(to: CGPoint(x: headCenter.x + sign * headRadius * 0.72, y: topY + headRadius * 0.50))
                ctx.addLine(to: CGPoint(x: headCenter.x + sign * headRadius * 0.54, y: topY + headRadius * 0.94))
                ctx.move(to: CGPoint(x: headCenter.x + sign * headRadius * 0.86, y: topY + headRadius * 0.66))
                ctx.addLine(to: CGPoint(x: headCenter.x + sign * headRadius * 1.24, y: topY + headRadius * 0.70))
            }
            ctx.strokePath()

            // Золотые бубенчики на ободке
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - headRadius * 0.42 - 3.5, y: topY - 3, width: 7, height: 7))
            ctx.fillEllipse(in: CGRect(x: headCenter.x + headRadius * 0.42 - 3.5, y: topY - 3, width: 7, height: 7))

        case .none:
            break
        }

        ctx.restoreGState()
    }

    // MARK: - 4. Полёт Санты на санях с оленями и Рудольфом

    private func drawSleighSparkles(in ctx: CGContext) {
        ctx.saveGState()
        for sp in engine.sleighSparkles {
            let alpha = max(0, min(1, sp.life))
            let color = sp.isGold
                ? NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.32, alpha: alpha)
                : NSColor(calibratedWhite: 1.0, alpha: alpha)
            ctx.setFillColor(color.cgColor)
            let r = sp.size * alpha
            ctx.fillEllipse(in: CGRect(x: sp.x - r, y: sp.y - r, width: r * 2, height: r * 2))
        }
        ctx.restoreGState()
    }

    private func drawSantaSleigh(_ flight: SantaSleighFlight, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: flight.x, y: flight.y)

        // Отражаем по горизонтали, если Санта летит справа налево (базовая отрисовка — вправо +X)
        if flight.direction < 0 {
            ctx.scaleBy(x: -1, y: 1)
        }

        let tilt = cos(flight.elapsed * 2.7) * 0.08
        ctx.rotate(by: tilt)

        // Золотые вожжи к двум оленям впереди
        ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.82, blue: 0.30, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.8)
        ctx.move(to: CGPoint(x: 18, y: 8))
        ctx.addQuadCurve(to: CGPoint(x: 155, y: 14), control: CGPoint(x: 86, y: -4))
        ctx.strokePath()

        // Два скачущих оленя (задний и впереди Рудольф с красным светящимся носом!)
        drawReindeer(at: CGPoint(x: 88, y: 4), phase: flight.elapsed * 10.0, isRudolph: false, in: ctx)
        drawReindeer(at: CGPoint(x: 156, y: 10), phase: flight.elapsed * 10.0 + 1.4, isRudolph: true, in: ctx)

        // Золотые полозья саней
        ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.24, alpha: 1.0).cgColor)
        ctx.setLineWidth(3.2)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -64, y: -20))
        ctx.addLine(to: CGPoint(x: 26, y: -20))
        ctx.addQuadCurve(to: CGPoint(x: 42, y: -4), control: CGPoint(x: 40, y: -20))
        // Стойки полозьев
        ctx.move(to: CGPoint(x: -42, y: -20))
        ctx.addLine(to: CGPoint(x: -42, y: -8))
        ctx.move(to: CGPoint(x: 8, y: -20))
        ctx.addLine(to: CGPoint(x: 8, y: -8))
        ctx.strokePath()

        // Мешок с подарками в санях
        ctx.setFillColor(NSColor(calibratedRed: 0.68, green: 0.44, blue: 0.22, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: -58, y: -4, width: 34, height: 32))
        // Коробки, торчащие из мешка
        ctx.setFillColor(NSColor(calibratedRed: 0.20, green: 0.76, blue: 0.42, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: -48, y: 18, width: 13, height: 12))
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.20, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: -36, y: 15, width: 11, height: 11))

        // Санта Клаус в санях!
        // Шуба
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.14, blue: 0.18, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: -22, y: -4, width: 32, height: 30))
        // Лицо
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.73, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: -12, y: 20, width: 16, height: 16))
        // Пышная белая борода
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -13, y: 12, width: 19, height: 13))
        // Колпак Санты
        let hat = CGMutablePath()
        hat.move(to: CGPoint(x: -14, y: 31))
        hat.addLine(to: CGPoint(x: 4, y: 31))
        hat.addLine(to: CGPoint(x: -18, y: 44))
        hat.closeSubpath()
        ctx.addPath(hat)
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.14, blue: 0.18, alpha: 1.0).cgColor)
        ctx.fillPath()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -22, y: 41, width: 6, height: 6))

        // Машущая рука Санты
        let waveAngle = sin(flight.elapsed * 8.0) * 6.0
        ctx.setStrokeColor(NSColor(calibratedRed: 0.88, green: 0.14, blue: 0.18, alpha: 1.0).cgColor)
        ctx.setLineWidth(5.5)
        ctx.move(to: CGPoint(x: -4, y: 14))
        ctx.addLine(to: CGPoint(x: 12, y: 28 + waveAngle))
        ctx.strokePath()

        // Корпус красных резных саней
        let sleighBody = CGMutablePath()
        sleighBody.move(to: CGPoint(x: -60, y: -10))
        sleighBody.addLine(to: CGPoint(x: 24, y: -10))
        sleighBody.addQuadCurve(to: CGPoint(x: 34, y: 12), control: CGPoint(x: 34, y: -8))
        sleighBody.addLine(to: CGPoint(x: 18, y: 10))
        sleighBody.addLine(to: CGPoint(x: 10, y: 2))
        sleighBody.addLine(to: CGPoint(x: -44, y: 2))
        sleighBody.addLine(to: CGPoint(x: -64, y: 18))
        sleighBody.closeSubpath()

        ctx.addPath(sleighBody)
        ctx.setFillColor(NSColor(calibratedRed: 0.82, green: 0.10, blue: 0.15, alpha: 1.0).cgColor)
        ctx.fillPath()
        ctx.addPath(sleighBody)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.25, alpha: 1.0).cgColor)
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        ctx.restoreGState()

        // Облачко с репликой Санты ("Хо-хо-хо!") — рисуем без зеркального отражения, чтобы текст всегда читался!
        drawSantaSpeechBubble(text: flight.speechText, at: CGPoint(x: flight.x, y: flight.y + 58), in: ctx)
    }

    private func drawReindeer(at pos: CGPoint, phase: CGFloat, isRudolph: Bool, in ctx: CGContext) {
        ctx.saveGState()
        let bounce = sin(phase) * 3.5
        ctx.translateBy(x: pos.x, y: pos.y + bounce)

        let furColor = NSColor(calibratedRed: 0.56, green: 0.36, blue: 0.20, alpha: 1.0)
        let darkLegColor = NSColor(calibratedRed: 0.42, green: 0.26, blue: 0.13, alpha: 1.0)

        // Скачущие ножки
        let legSwing = sin(phase) * 11.0
        ctx.setStrokeColor(darkLegColor.cgColor)
        ctx.setLineWidth(3.0)
        ctx.setLineCap(.round)
        // Задние ноги
        ctx.move(to: CGPoint(x: -12, y: -2))
        ctx.addLine(to: CGPoint(x: -18 - legSwing, y: -17))
        ctx.move(to: CGPoint(x: -8, y: -2))
        ctx.addLine(to: CGPoint(x: -12 + legSwing * 0.5, y: -16))
        // Передние ноги
        ctx.move(to: CGPoint(x: 11, y: -2))
        ctx.addLine(to: CGPoint(x: 18 + legSwing, y: -16))
        ctx.move(to: CGPoint(x: 8, y: -2))
        ctx.addLine(to: CGPoint(x: 12 - legSwing * 0.5, y: -17))
        ctx.strokePath()

        // Туловище и хвостик
        ctx.setFillColor(furColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: -17, y: -5, width: 34, height: 17))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -21, y: 3, width: 7, height: 6))

        // Шея и голова
        ctx.setFillColor(furColor.cgColor)
        let neck = CGMutablePath()
        neck.move(to: CGPoint(x: 8, y: 4))
        neck.addLine(to: CGPoint(x: 18, y: 18))
        neck.addLine(to: CGPoint(x: 24, y: 14))
        neck.addLine(to: CGPoint(x: 15, y: 1))
        neck.closeSubpath()
        ctx.addPath(neck)
        ctx.fillPath()
        ctx.fillEllipse(in: CGRect(x: 15, y: 13, width: 17, height: 11))

        // Ветвистые рога
        ctx.setStrokeColor(NSColor(calibratedRed: 0.85, green: 0.72, blue: 0.52, alpha: 1.0).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 20, y: 22))
        ctx.addLine(to: CGPoint(x: 16, y: 33))
        ctx.move(to: CGPoint(x: 18, y: 28))
        ctx.addLine(to: CGPoint(x: 23, y: 32))
        ctx.strokePath()

        // Глазик
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: 24, y: 18, width: 2.6, height: 2.6))

        if isRudolph {
            // Светящийся красный нос Рудольфа + конус света вперёд!
            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: 33, y: 18))
            cone.addLine(to: CGPoint(x: 82, y: 30))
            cone.addLine(to: CGPoint(x: 82, y: 4))
            cone.closeSubpath()
            ctx.addPath(cone)
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.25, blue: 0.25, alpha: 0.18).cgColor)
            ctx.fillPath()

            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 8, color: NSColor.red.cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.15, blue: 0.18, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: 30, y: 15.5, width: 6.5, height: 6.5))
            ctx.restoreGState()
        } else {
            ctx.setFillColor(NSColor(calibratedWhite: 0.15, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: 30, y: 16.5, width: 4.0, height: 4.0))
        }

        ctx.restoreGState()
    }

    private func drawSantaSpeechBubble(text: String, at anchor: CGPoint, in ctx: CGContext) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .bold),
            .foregroundColor: NSColor(calibratedRed: 0.55, green: 0.10, blue: 0.14, alpha: 1.0)
        ]
        let ns = text as NSString
        let size = ns.size(withAttributes: attrs)
        let bubbleRect = CGRect(
            x: max(12, min(bounds.width - size.width - 36, anchor.x - size.width * 0.5 - 12)),
            y: min(bounds.height - 46, anchor.y),
            width: size.width + 24,
            height: size.height + 10
        )

        ctx.saveGState()
        let path = CGPath(roundedRect: bubbleRect, cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 8, color: NSColor.black.withAlphaComponent(0.22).cgColor)
        ctx.addPath(path)
        ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.96).cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        ns.draw(at: CGPoint(x: bubbleRect.minX + 12, y: bubbleRect.minY + 5), withAttributes: attrs)
    }

    // MARK: - 5. Падающие коробки с подарками на парашютах

    private func drawFallingGifts(in ctx: CGContext) {
        let palettes: [(box: NSColor, ribbon: NSColor)] = [
            (NSColor(calibratedRed: 0.88, green: 0.16, blue: 0.22, alpha: 1.0), NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.22, alpha: 1.0)),
            (NSColor(calibratedRed: 0.15, green: 0.62, blue: 0.36, alpha: 1.0), NSColor(calibratedRed: 0.96, green: 0.24, blue: 0.28, alpha: 1.0)),
            (NSColor(calibratedRed: 0.22, green: 0.52, blue: 0.88, alpha: 1.0), .white),
            (NSColor(calibratedRed: 0.62, green: 0.28, blue: 0.78, alpha: 1.0), NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.30, alpha: 1.0)),
            (NSColor(calibratedRed: 0.95, green: 0.65, blue: 0.14, alpha: 1.0), NSColor(calibratedRed: 0.85, green: 0.15, blue: 0.20, alpha: 1.0))
        ]

        for gift in engine.fallingGifts {
            let palette = palettes[gift.paletteIndex % palettes.count]
            let s = gift.size

            ctx.saveGState()
            ctx.translateBy(x: gift.x, y: gift.y + s * 0.5)
            ctx.rotate(by: gift.rotation)

            // Парашют над подарком во время полёта
            if gift.hasParachute {
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
                ctx.setLineWidth(1.3)
                ctx.move(to: CGPoint(x: -s * 0.35, y: s * 0.5))
                ctx.addLine(to: CGPoint(x: -s * 0.72, y: s * 1.32))
                ctx.move(to: CGPoint(x: s * 0.35, y: s * 0.5))
                ctx.addLine(to: CGPoint(x: s * 0.72, y: s * 1.32))
                ctx.move(to: CGPoint(x: 0, y: s * 0.5))
                ctx.addLine(to: CGPoint(x: 0, y: s * 1.40))
                ctx.strokePath()

                // Купол парашюта
                let canopy = CGMutablePath()
                canopy.addArc(center: CGPoint(x: 0, y: s * 1.28), radius: s * 0.76, startAngle: 0, endAngle: .pi, clockwise: false)
                canopy.closeSubpath()
                ctx.addPath(canopy)
                ctx.setFillColor(palette.ribbon.withAlphaComponent(0.92).cgColor)
                ctx.fillPath()
                ctx.addPath(canopy)
                ctx.setStrokeColor(palette.box.cgColor)
                ctx.setLineWidth(2.0)
                ctx.strokePath()
            }

            // Сама подарочная коробка
            let boxRect = CGRect(x: -s * 0.5, y: -s * 0.5, width: s, height: s * 0.90)
            ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 8, color: NSColor.black.withAlphaComponent(0.28).cgColor)
            ctx.addPath(CGPath(roundedRect: boxRect, cornerWidth: 5, cornerHeight: 5, transform: nil))
            ctx.setFillColor(palette.box.cgColor)
            ctx.fillPath()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)

            // Крышка коробки
            let lidRect = CGRect(x: -s * 0.55, y: s * 0.26, width: s * 1.10, height: s * 0.22)
            ctx.addPath(CGPath(roundedRect: lidRect, cornerWidth: 3, cornerHeight: 3, transform: nil))
            ctx.setFillColor(palette.box.blended(withFraction: 0.14, of: .white)?.cgColor ?? palette.box.cgColor)
            ctx.fillPath()

            // Ленточки крест-накрест и пышный бантик
            ctx.setFillColor(palette.ribbon.cgColor)
            ctx.fill(CGRect(x: -s * 0.11, y: -s * 0.5, width: s * 0.22, height: s * 0.98))
            ctx.fill(CGRect(x: -s * 0.5, y: -s * 0.10, width: s, height: s * 0.18))

            ctx.setStrokeColor(palette.ribbon.cgColor)
            ctx.setLineWidth(3.0)
            ctx.strokeEllipse(in: CGRect(x: -s * 0.34, y: s * 0.45, width: s * 0.32, height: s * 0.22))
            ctx.strokeEllipse(in: CGRect(x: s * 0.02, y: s * 0.45, width: s * 0.32, height: s * 0.22))

            ctx.restoreGState()
        }
    }

    // MARK: - 6. Снежинки и частицы (только настоящие кристаллические снежинки, без точек)

    private func drawSnowflakes(in ctx: CGContext) {
        let sizeScale = CGFloat(engine.settings.snowflakeSize)
        ctx.saveGState()
        for flake in engine.snowflakes {
            drawCrystalSnowflake(flake, sizeScale: sizeScale, in: ctx)
        }
        ctx.restoreGState()
    }

    private func drawCrystalSnowflake(_ flake: Snowflake, sizeScale: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: flake.x, y: flake.y)
        ctx.rotate(by: flake.rotation)

        let r = max(2.8, flake.radius * sizeScale)
        let lineWidth = max(0.85, min(2.3, r * 0.145))

        ctx.setShadow(
            offset: .zero,
            blur: 2.0,
            color: NSColor(calibratedRed: 0.65, green: 0.85, blue: 1.0, alpha: flake.opacity * 0.45).cgColor
        )
        ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: flake.opacity).cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)

        for arm in 0..<6 {
            let a = CGFloat(arm) * (.pi / 3.0)
            let dx = cos(a) * r
            let dy = sin(a) * r
            ctx.move(to: .zero)
            ctx.addLine(to: CGPoint(x: dx, y: dy))

            // Внешние веточки на каждом луче
            let bx1 = cos(a) * r * 0.62
            let by1 = sin(a) * r * 0.62
            let leftA = a + 0.58
            let rightA = a - 0.58
            let branchLen1 = r * 0.34
            ctx.move(to: CGPoint(x: bx1, y: by1))
            ctx.addLine(to: CGPoint(x: bx1 + cos(leftA) * branchLen1, y: by1 + sin(leftA) * branchLen1))
            ctx.move(to: CGPoint(x: bx1, y: by1))
            ctx.addLine(to: CGPoint(x: bx1 + cos(rightA) * branchLen1, y: by1 + sin(rightA) * branchLen1))

            if flake.crystalVariant == 1 {
                // Вторая пара внутренних веточек (ажурный кристалл)
                let bx2 = cos(a) * r * 0.36
                let by2 = sin(a) * r * 0.36
                let branchLen2 = r * 0.24
                ctx.move(to: CGPoint(x: bx2, y: by2))
                ctx.addLine(to: CGPoint(x: bx2 + cos(leftA) * branchLen2, y: by2 + sin(leftA) * branchLen2))
                ctx.move(to: CGPoint(x: bx2, y: by2))
                ctx.addLine(to: CGPoint(x: bx2 + cos(rightA) * branchLen2, y: by2 + sin(rightA) * branchLen2))
            } else if flake.crystalVariant == 2 {
                // Внутренний ледяной шестиугольник (звёздная снежинка)
                let nextA = CGFloat(arm + 1) * (.pi / 3.0)
                let hexR = r * 0.34
                ctx.move(to: CGPoint(x: cos(a) * hexR, y: sin(a) * hexR))
                ctx.addLine(to: CGPoint(x: cos(nextA) * hexR, y: sin(nextA) * hexR))
            }
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawPuffs(in ctx: CGContext) {
        ctx.saveGState()
        for p in engine.puffs {
            let alpha = max(0, min(1, p.life / p.maxLife))
            ctx.setFillColor(p.color.withAlphaComponent(alpha).cgColor)
            let r = p.radius * (0.4 + 0.6 * alpha)
            ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        }
        ctx.restoreGState()
    }
}
