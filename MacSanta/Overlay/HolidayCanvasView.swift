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
        drawDraggedPropIfNeeded(in: ctx)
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

        let text = "Зажми снег над Dock и покатай ком, чтобы слепить снеговика"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.0, weight: .bold),
            .foregroundColor: HolidayPalette.inkNS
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
        let shadowRect = pillRect.offsetBy(dx: 0, dy: -2.5)
        ctx.addPath(CGPath(roundedRect: shadowRect, cornerWidth: 11, cornerHeight: 11, transform: nil))
        ctx.setFillColor(HolidayPalette.inkNS.withAlphaComponent(0.28).cgColor)
        ctx.fillPath()

        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 11, cornerHeight: 11, transform: nil)
        ctx.addPath(pillPath)
        ctx.setFillColor(HolidayPalette.paperNS.cgColor)
        ctx.fillPath()

        ctx.addPath(pillPath)
        ctx.setStrokeColor(HolidayPalette.inkNS.cgColor)
        ctx.setLineWidth(2.0)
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

    // MARK: - 3. Снеговики в живом 2D-мультяшном стиле (единый стиль с 2D-иконкой Санты)

    private func drawSnowmen(in ctx: CGContext) {
        for snowman in engine.snowmen {
            let isSelected = (snowman.id == engine.selectedSnowmanID)
            let isDropTarget = (snowman.id == engine.dropTargetSnowmanID)
            drawSingleSnowman(snowman, isSelected: isSelected, isDropTarget: isDropTarget, in: ctx)
        }
    }

    private func drawSingleSnowman(_ snowman: Snowman, isSelected: Bool, isDropTarget: Bool, in ctx: CGContext) {
        let tiers = snowman.tierCenters()
        guard tiers.count >= 2 else { return }

        ctx.saveGState()

        // Живая мультяшная пружинка при смене вещи или наведении при перетаскивании
        let dropBoost: CGFloat = isDropTarget ? 1.07 : 1.0
        let scale = (0.86 + 0.14 * snowman.popAnimation) * dropBoost
        let gentleTilt = sin(snowman.swayPhase) * 0.025

        ctx.translateBy(x: snowman.x, y: snowman.baseY)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: gentleTilt)
        ctx.translateBy(x: -snowman.x, y: -snowman.baseY)

        let bottomTier = tiers[0]
        let bodyTierIndex = tiers.count == 3 ? 1 : 0
        let headTierIndex = tiers.count - 1
        let bodyTier = tiers[bodyTierIndex]
        let headTier = tiers[headTierIndex]
        let ink = HolidayPalette.inkNS.cgColor
        let inkW: CGFloat = 2.4

        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        // 1. Плоская 2D-тень посадки в сугроб (без размытого неона!)
        let shadowRect = CGRect(
            x: snowman.x - bottomTier.radius * 1.12,
            y: snowman.baseY - 4,
            width: bottomTier.radius * 2.24,
            height: max(9, bottomTier.radius * 0.36)
        )
        ctx.setFillColor(HolidayPalette.snowShadowNS.cgColor)
        ctx.fillEllipse(in: shadowRect)

        // Аккуратная 2D-пунктирная отметка при выборе или наведении вещи для перетаскивания
        if isDropTarget || isSelected {
            ctx.saveGState()
            let frameRect = snowman.boundingRect.insetBy(dx: -4, dy: -2)
            let stampPath = CGPath(roundedRect: frameRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
            ctx.addPath(stampPath)
            ctx.setStrokeColor(isDropTarget ? HolidayPalette.greenNS.cgColor : HolidayPalette.inkNS.withAlphaComponent(0.42).cgColor)
            ctx.setLineWidth(isDropTarget ? 2.6 : 1.6)
            ctx.setLineDash(phase: 0, lengths: [6, 5])
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 2. Руки позади туловища
        if snowman.decorations.arms != .garland {
            draw2DCartoonArms(
                snowman.decorations.arms,
                bodyCenter: bodyTier.center,
                bodyRadius: bodyTier.radius,
                time: snowman.swayPhase,
                ink: ink,
                inkW: inkW,
                in: ctx
            )
        }

        // 3. Ярусы снежного туловища — чёткий 2D-контур и плоский cel-shading!
        for (idx, tier) in tiers.enumerated() {
            let isHead = (idx == headTierIndex)
            draw2DCartoonSnowBall(
                in: ctx,
                center: tier.center,
                radius: tier.radius,
                isHead: isHead,
                ink: ink,
                inkW: inkW
            )
        }

        // 4. Пуговки-угольки на животе
        draw2DCoalButtons(on: tiers, headIndex: headTierIndex, ink: ink, in: ctx)

        // 5. Гирлянда рисуется спереди поверх животика
        if snowman.decorations.arms == .garland {
            draw2DCartoonArms(
                .garland,
                bodyCenter: bodyTier.center,
                bodyRadius: bodyTier.radius,
                time: snowman.swayPhase,
                ink: ink,
                inkW: inkW,
                in: ctx
            )
        }

        // 6. 2D-шарф с чётким контуром, узлом и бахромой
        draw2DCartoonScarf(
            snowman.decorations.scarf,
            neckPoint: CGPoint(x: headTier.center.x, y: headTier.center.y - headTier.radius * 0.78),
            headRadius: headTier.radius,
            sway: snowman.swayPhase,
            ink: ink,
            inkW: inkW,
            in: ctx
        )

        // 7. Живое мультяшное 2D-лицо (без мыльного румянца)
        let blinkCycle = (engine.timeElapsed + snowman.blinkOffset).truncatingRemainder(dividingBy: 4.5)
        let isBlinking = blinkCycle > 4.32
        draw2DCartoonFace(
            face: snowman.decorations.face,
            nose: snowman.decorations.nose,
            headCenter: headTier.center,
            headRadius: headTier.radius,
            isBlinking: isBlinking,
            ink: ink,
            inkW: inkW,
            in: ctx
        )

        // 8. 2D-шапка с чётким контуром
        draw2DCartoonHat(
            snowman.decorations.hat,
            headCenter: headTier.center,
            headRadius: headTier.radius,
            sway: snowman.swayPhase,
            ink: ink,
            inkW: inkW,
            in: ctx
        )

        ctx.restoreGState()
    }

    private func draw2DCartoonSnowBall(in ctx: CGContext, center: CGPoint, radius: CGFloat, isHead: Bool, ink: CGColor, inkW: CGFloat) {
        ctx.saveGState()
        let rx = isHead ? radius * 1.05 : radius * 1.12
        let ry = isHead ? radius * 0.96 : radius * 0.92
        let rect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)

        // Базовая плоская заливка тёплым снегом
        ctx.setFillColor(HolidayPalette.snowNS.cgColor)
        ctx.fillEllipse(in: rect)

        // Плоский cel-shading серп тени справа снизу (как на бороде в нашей 2D-иконке Санты!)
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        let shadowOffsetRect = CGRect(
            x: center.x - rx * 0.75,
            y: center.y - ry * 1.45,
            width: rx * 2.1,
            height: ry * 1.35
        )
        ctx.setFillColor(HolidayPalette.snowShadowNS.cgColor)
        ctx.fillEllipse(in: shadowOffsetRect)
        ctx.restoreGState()

        // Чёткий тёплый чернильный контур #2C1A18
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(inkW)
        ctx.strokeEllipse(in: rect)
        ctx.restoreGState()
    }

    private func draw2DCoalButtons(on tiers: [(center: CGPoint, radius: CGFloat)], headIndex: Int, ink: CGColor, in ctx: CGContext) {
        ctx.saveGState()
        for idx in 0..<headIndex {
            let tier = tiers[idx]
            let offsets: [CGFloat] = (idx == 0 && tiers.count == 2) ? [-0.25, 0.08, 0.38] : (idx == 1 ? [-0.20, 0.22] : [0.04])
            for off in offsets {
                let by = tier.center.y + tier.radius * off
                let r = max(2.8, tier.radius * 0.12)
                ctx.setFillColor(ink)
                ctx.fillEllipse(in: CGRect(x: tier.center.x - r, y: by - r, width: r * 2, height: r * 2))
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: tier.center.x - r * 0.45, y: by + r * 0.08, width: r * 0.55, height: r * 0.55))
            }
        }
        ctx.restoreGState()
    }

    private func draw2DCartoonArms(
        _ style: SnowmanArmStyle,
        bodyCenter: CGPoint,
        bodyRadius: CGFloat,
        time: CGFloat,
        ink: CGColor,
        inkW: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()
        let wave = sin(time * 1.6) * 4.0

        let leftStart = CGPoint(x: bodyCenter.x - bodyRadius * 0.88, y: bodyCenter.y + bodyRadius * 0.12)
        let leftEnd = CGPoint(x: bodyCenter.x - bodyRadius * 1.68, y: bodyCenter.y + bodyRadius * 0.58 + wave)
        let rightStart = CGPoint(x: bodyCenter.x + bodyRadius * 0.88, y: bodyCenter.y + bodyRadius * 0.12)
        let rightEnd = CGPoint(x: bodyCenter.x + bodyRadius * 1.68, y: bodyCenter.y + bodyRadius * 0.52 - wave)

        // Внешний чернильный контур веточек + коричневая начинка
        let branchW = max(3.6, bodyRadius * 0.14)
        for pass in 0..<2 {
            ctx.setStrokeColor(pass == 0 ? ink : NSColor(calibratedRed: 136/255, green: 84/255, blue: 48/255, alpha: 1).cgColor)
            ctx.setLineWidth(pass == 0 ? branchW + 3.2 : branchW)
            ctx.move(to: leftStart)
            ctx.addLine(to: leftEnd)
            ctx.move(to: rightStart)
            ctx.addLine(to: rightEnd)
            if style != .mittens && style != .garland {
                ctx.move(to: CGPoint(x: (leftStart.x + leftEnd.x) * 0.55, y: (leftStart.y + leftEnd.y) * 0.55))
                ctx.addLine(to: CGPoint(x: leftEnd.x + 6, y: leftEnd.y + 9))
                ctx.move(to: CGPoint(x: (rightStart.x + rightEnd.x) * 0.55, y: (rightStart.y + rightEnd.y) * 0.55))
                ctx.addLine(to: CGPoint(x: rightEnd.x - 6, y: rightEnd.y + 9))
            }
            ctx.strokePath()
        }

        if style == .mittens || style == .garland {
            draw2DMitten(at: leftEnd, facingLeft: true, scale: max(0.88, bodyRadius / 25.0), ink: ink, inkW: inkW * 0.85, in: ctx)
            draw2DMitten(at: rightEnd, facingLeft: false, scale: max(0.88, bodyRadius / 25.0), ink: ink, inkW: inkW * 0.85, in: ctx)
        }

        if style == .broom {
            let handleBottom = CGPoint(x: rightEnd.x + 6, y: bodyCenter.y - bodyRadius * 1.15)
            let handleTop = CGPoint(x: rightEnd.x - 4, y: rightEnd.y + 20)
            for pass in 0..<2 {
                ctx.setStrokeColor(pass == 0 ? ink : NSColor(calibratedRed: 156/255, green: 100/255, blue: 52/255, alpha: 1).cgColor)
                ctx.setLineWidth(pass == 0 ? 6.4 : 3.4)
                ctx.move(to: handleBottom)
                ctx.addLine(to: handleTop)
                ctx.strokePath()
            }

            let brush = CGMutablePath()
            brush.move(to: handleTop)
            brush.addLine(to: CGPoint(x: handleTop.x - 13, y: handleTop.y + 21))
            brush.addLine(to: CGPoint(x: handleTop.x + 10, y: handleTop.y + 23))
            brush.closeSubpath()
            ctx.addPath(brush)
            ctx.setFillColor(HolidayPalette.goldNS.cgColor)
            ctx.fillPath()
            ctx.addPath(brush)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW)
            ctx.strokePath()
        } else if style == .garland {
            let sagPoint = CGPoint(x: bodyCenter.x, y: bodyCenter.y - bodyRadius * 0.42)
            let wire = CGMutablePath()
            wire.move(to: leftEnd)
            wire.addQuadCurve(to: rightEnd, control: sagPoint)
            ctx.addPath(wire)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.2)
            ctx.strokePath()

            let bulbs: [NSColor] = [HolidayPalette.redNS, HolidayPalette.goldNS, HolidayPalette.greenNS, NSColor(calibratedRed: 68/255, green: 162/255, blue: 242/255, alpha: 1)]
            for i in 0...5 {
                let t = CGFloat(i) / 5.0
                let bx = pow(1 - t, 2) * leftEnd.x + 2 * (1 - t) * t * sagPoint.x + pow(t, 2) * rightEnd.x
                let by = pow(1 - t, 2) * leftEnd.y + 2 * (1 - t) * t * sagPoint.y + pow(t, 2) * rightEnd.y
                let color = bulbs[(i + Int(time * 2.0)) % bulbs.count]
                let bRect = CGRect(x: bx - 4.2, y: by - 4.2, width: 8.4, height: 8.4)
                ctx.setFillColor(color.cgColor)
                ctx.fillEllipse(in: bRect)
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(1.6)
                ctx.strokeEllipse(in: bRect)
            }
        }

        ctx.restoreGState()
    }

    private func draw2DMitten(at pos: CGPoint, facingLeft: Bool, scale: CGFloat, ink: CGColor, inkW: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: pos.x, y: pos.y)
        ctx.rotate(by: facingLeft ? 0.34 : -0.34)
        ctx.scaleBy(x: scale, y: scale)

        let body = CGRect(x: -6.5, y: -5, width: 13, height: 15)
        let thumb = CGRect(x: facingLeft ? 3.5 : -9.0, y: -1, width: 6, height: 8)
        ctx.setFillColor(HolidayPalette.redNS.cgColor)
        ctx.fillEllipse(in: thumb)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(inkW / scale)
        ctx.strokeEllipse(in: thumb)

        ctx.fillEllipse(in: body)
        ctx.strokeEllipse(in: body)

        let cuff = CGPath(roundedRect: CGRect(x: -7.5, y: -8, width: 15, height: 5.5), cornerWidth: 2.7, cornerHeight: 2.7, transform: nil)
        ctx.addPath(cuff)
        ctx.setFillColor(HolidayPalette.snowNS.cgColor)
        ctx.fillPath()
        ctx.addPath(cuff)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func draw2DCartoonScarf(
        _ style: SnowmanScarfStyle,
        neckPoint: CGPoint,
        headRadius: CGFloat,
        sway: CGFloat,
        ink: CGColor,
        inkW: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()

        let colors = Holiday2DArtwork.scarfColors(for: style)
        let breeze = CGFloat(engine.settings.windStrength) * 7 + sin(sway * 2.0) * 3.0
        let tx = neckPoint.x + headRadius * 0.44
        let tailWidth = max(10, headRadius * 0.46)
        let tailLen = headRadius * 1.10
        let tailEnd = CGPoint(x: tx + 4 + breeze, y: neckPoint.y - tailLen)

        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: tx - tailWidth * 0.45, y: neckPoint.y))
        tail.addQuadCurve(
            to: CGPoint(x: tailEnd.x - tailWidth * 0.45, y: tailEnd.y),
            control: CGPoint(x: tx - tailWidth * 0.3 + breeze * 0.45, y: neckPoint.y - tailLen * 0.5)
        )
        tail.addLine(to: CGPoint(x: tailEnd.x + tailWidth * 0.55, y: tailEnd.y + 1))
        tail.addQuadCurve(
            to: CGPoint(x: tx + tailWidth * 0.48, y: neckPoint.y),
            control: CGPoint(x: tx + tailWidth * 0.48 + breeze * 0.45, y: neckPoint.y - tailLen * 0.48)
        )
        tail.closeSubpath()

        ctx.saveGState()
        ctx.addPath(tail)
        ctx.setFillColor(colors.primary.cgColor)
        ctx.fillPath()
        ctx.addPath(tail)
        ctx.clip()
        ctx.setFillColor(colors.stripe.cgColor)
        ctx.fill(CGRect(x: tailEnd.x - 16, y: tailEnd.y + 7, width: 34, height: 4))
        ctx.restoreGState()

        ctx.addPath(tail)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(inkW)
        ctx.strokePath()

        // Воротник
        let w = headRadius * 1.76
        let h = max(9.5, headRadius * 0.46)
        let collarRect = CGRect(x: neckPoint.x - w * 0.5, y: neckPoint.y - h * 0.5, width: w, height: h)
        let collarPath = CGPath(roundedRect: collarRect, cornerWidth: h * 0.48, cornerHeight: h * 0.48, transform: nil)

        ctx.saveGState()
        ctx.addPath(collarPath)
        ctx.clip()
        ctx.setFillColor(colors.primary.cgColor)
        ctx.fill(collarRect)
        ctx.setFillColor(colors.stripe.cgColor)
        for sx in stride(from: collarRect.minX + 6, to: collarRect.maxX - 4, by: 10) {
            ctx.fill(CGRect(x: sx, y: collarRect.minY, width: 3.4, height: collarRect.height))
        }
        ctx.setFillColor(colors.dark.withAlphaComponent(0.35).cgColor)
        ctx.fill(CGRect(x: collarRect.minX, y: collarRect.minY, width: collarRect.width, height: 3))
        ctx.restoreGState()

        ctx.addPath(collarPath)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(inkW)
        ctx.strokePath()

        // Узел шарфа
        let knotR = max(5, h * 0.55)
        let knotRect = CGRect(x: tx - knotR * 0.85, y: neckPoint.y - knotR * 0.85, width: knotR * 1.7, height: knotR * 1.65)
        ctx.setFillColor(colors.primary.cgColor)
        ctx.fillEllipse(in: knotRect)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(inkW)
        ctx.strokeEllipse(in: knotRect)

        ctx.restoreGState()
    }

    private func draw2DCartoonFace(
        face: SnowmanFaceStyle,
        nose: SnowmanNoseStyle,
        headCenter: CGPoint,
        headRadius: CGFloat,
        isBlinking: Bool,
        ink: CGColor,
        inkW: CGFloat,
        in ctx: CGContext
    ) {
        ctx.saveGState()
        let eyeY = headCenter.y + headRadius * 0.22
        let eyeOffset = headRadius * 0.34
        let eyeR = max(2.6, headRadius * 0.145)

        // Плоские мультяшные щёчки (точно как в 2D-иконке Санты!)
        let cheekY = headCenter.y - headRadius * 0.05
        let cheekX = headRadius * 0.50
        ctx.setFillColor(NSColor(calibratedRed: 255/255, green: 132/255, blue: 142/255, alpha: 0.65).cgColor)
        ctx.fillEllipse(in: CGRect(x: headCenter.x - cheekX - headRadius * 0.18, y: cheekY - headRadius * 0.11, width: headRadius * 0.36, height: headRadius * 0.22))
        ctx.fillEllipse(in: CGRect(x: headCenter.x + cheekX - headRadius * 0.18, y: cheekY - headRadius * 0.11, width: headRadius * 0.36, height: headRadius * 0.22))

        // Глазки
        switch face {
        case .classic:
            if isBlinking {
                draw2DArcEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, ink: ink, in: ctx)
                draw2DArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY), radius: eyeR, ink: ink, in: ctx)
            } else {
                draw2DOvalEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, ink: ink, in: ctx)
                draw2DOvalEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY), radius: eyeR, ink: ink, in: ctx)
            }

        case .joyful:
            draw2DArcEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY - 1), radius: eyeR * 1.1, ink: ink, in: ctx)
            draw2DArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY - 1), radius: eyeR * 1.1, ink: ink, in: ctx)

        case .wink:
            draw2DOvalEye(at: CGPoint(x: headCenter.x - eyeOffset, y: eyeY), radius: eyeR, ink: ink, in: ctx)
            draw2DArcEye(at: CGPoint(x: headCenter.x + eyeOffset, y: eyeY - 1), radius: eyeR * 1.15, ink: ink, in: ctx)

        case .sunglasses:
            let gw = headRadius * 0.64
            let gh = headRadius * 0.42
            let leftRect = CGRect(x: headCenter.x - eyeOffset - gw * 0.54, y: eyeY - gh * 0.5, width: gw, height: gh)
            let rightRect = CGRect(x: headCenter.x + eyeOffset - gw * 0.46, y: eyeY - gh * 0.5, width: gw, height: gh)
            ctx.setFillColor(ink)
            ctx.addPath(CGPath(roundedRect: leftRect, cornerWidth: 4, cornerHeight: 4, transform: nil))
            ctx.addPath(CGPath(roundedRect: rightRect, cornerWidth: 4, cornerHeight: 4, transform: nil))
            ctx.fillPath()
            // Чёткий 2D-блик полоской
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
            ctx.setLineWidth(1.8)
            ctx.move(to: CGPoint(x: leftRect.minX + 3, y: leftRect.minY + 3))
            ctx.addLine(to: CGPoint(x: leftRect.midX, y: leftRect.maxY - 2))
            ctx.move(to: CGPoint(x: rightRect.minX + 3, y: rightRect.minY + 3))
            ctx.addLine(to: CGPoint(x: rightRect.midX, y: rightRect.maxY - 2))
            ctx.strokePath()
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.4)
            ctx.move(to: CGPoint(x: leftRect.maxX - 1, y: eyeY + 1))
            ctx.addLine(to: CGPoint(x: rightRect.minX + 1, y: eyeY + 1))
            ctx.strokePath()
        }

        // Весёлая мультяшная дуга улыбки
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(max(2.0, headRadius * 0.095))
        ctx.addArc(center: CGPoint(x: headCenter.x, y: headCenter.y - headRadius * 0.08), radius: headRadius * 0.34, startAngle: 1.15 * .pi, endAngle: 1.85 * .pi, clockwise: false)
        ctx.strokePath()

        // 2D-нос с чётким контуром
        let noseY = headCenter.y + headRadius * 0.02
        switch nose {
        case .carrot:
            let carrot = CGMutablePath()
            let baseH = headRadius * 0.19
            carrot.move(to: CGPoint(x: headCenter.x - 2, y: noseY + baseH))
            carrot.addLine(to: CGPoint(x: headCenter.x + headRadius * 0.90, y: noseY + 1))
            carrot.addLine(to: CGPoint(x: headCenter.x - 2, y: noseY - baseH * 0.9))
            carrot.closeSubpath()

            ctx.saveGState()
            ctx.addPath(carrot)
            ctx.setFillColor(HolidayPalette.orangeNS.cgColor)
            ctx.fillPath()
            ctx.addPath(carrot)
            ctx.clip()
            ctx.setFillColor(HolidayPalette.orangeDarkNS.cgColor)
            ctx.fill(CGRect(x: headCenter.x - 3, y: noseY - baseH, width: headRadius, height: baseH))
            ctx.restoreGState()

            ctx.addPath(carrot)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW * 0.85)
            ctx.strokePath()

        case .redButton:
            let r = max(4.0, headRadius * 0.21)
            let rect = CGRect(x: headCenter.x - r, y: noseY - r, width: r * 2, height: r * 2)
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillEllipse(in: rect)
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.75).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - r * 0.45, y: noseY + r * 0.12, width: r * 0.55, height: r * 0.45))
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW * 0.85)
            ctx.strokeEllipse(in: rect)

        case .pinecone:
            let r = max(4.2, headRadius * 0.21)
            let rect = CGRect(x: headCenter.x - r * 0.6, y: noseY - r * 0.85, width: r * 2.1, height: r * 1.65)
            ctx.setFillColor(NSColor(calibratedRed: 132/255, green: 80/255, blue: 42/255, alpha: 1).cgColor)
            ctx.fillEllipse(in: rect)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW * 0.85)
            ctx.strokeEllipse(in: rect)
        }

        ctx.restoreGState()
    }

    private func draw2DOvalEye(at center: CGPoint, radius: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.setFillColor(ink)
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.88, y: center.y - radius * 1.08, width: radius * 1.76, height: radius * 2.16))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.42, y: center.y + radius * 0.12, width: radius * 0.66, height: radius * 0.72))
    }

    private func draw2DArcEye(at center: CGPoint, radius: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(max(2.2, radius * 0.68))
        ctx.addArc(center: CGPoint(x: center.x, y: center.y - radius * 0.2), radius: radius * 1.05, startAngle: 0.15 * .pi, endAngle: 0.85 * .pi, clockwise: false)
        ctx.strokePath()
    }

    private func draw2DCartoonHat(
        _ style: SnowmanHatStyle,
        headCenter: CGPoint,
        headRadius: CGFloat,
        sway: CGFloat,
        ink: CGColor,
        inkW: CGFloat,
        in ctx: CGContext
    ) {
        guard style != .none else { return }
        ctx.saveGState()
        let topY = headCenter.y + headRadius * 0.72

        switch style {
        case .topHat:
            ctx.translateBy(x: headCenter.x, y: topY)
            ctx.rotate(by: -0.10)

            let cw = headRadius * 1.28
            let ch = headRadius * 1.18
            let crown = CGPath(roundedRect: CGRect(x: -cw * 0.5, y: 1, width: cw, height: ch), cornerWidth: 4, cornerHeight: 4, transform: nil)
            ctx.saveGState()
            ctx.addPath(crown)
            ctx.clip()
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 44/255, blue: 54/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: -cw, y: 0, width: cw * 2, height: ch + 4))
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fill(CGRect(x: -cw, y: 2, width: cw * 2, height: 7))
            ctx.restoreGState()
            ctx.addPath(crown)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW)
            ctx.strokePath()

            let brim = CGPath(roundedRect: CGRect(x: -headRadius * 1.04, y: -3.5, width: headRadius * 2.08, height: 7), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)
            ctx.addPath(brim)
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 44/255, blue: 54/255, alpha: 1).cgColor)
            ctx.fillPath()
            ctx.addPath(brim)
            ctx.strokePath()

            // Остролист с чётким контуром
            ctx.setFillColor(HolidayPalette.greenNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: cw * 0.12, y: 4, width: 10, height: 5.5))
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: cw * 0.20, y: 4.5, width: 5, height: 5))
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.4)
            ctx.strokeEllipse(in: CGRect(x: cw * 0.20, y: 4.5, width: 5, height: 5))

        case .santaHat:
            let tipPoint = CGPoint(x: headCenter.x + headRadius * 1.12, y: topY + headRadius * 0.54 + sin(sway * 1.8) * 2.5)
            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: headCenter.x - headRadius * 0.90, y: topY))
            cone.addCurve(
                to: tipPoint,
                control1: CGPoint(x: headCenter.x - headRadius * 0.42, y: topY + headRadius * 1.56),
                control2: CGPoint(x: headCenter.x + headRadius * 0.86, y: topY + headRadius * 1.48)
            )
            cone.addQuadCurve(to: CGPoint(x: headCenter.x + headRadius * 0.86, y: topY), control: CGPoint(x: headCenter.x + headRadius * 0.94, y: topY + headRadius * 0.34))
            cone.closeSubpath()

            ctx.saveGState()
            ctx.addPath(cone)
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillPath()
            ctx.addPath(cone)
            ctx.clip()
            ctx.setFillColor(HolidayPalette.redDarkNS.cgColor)
            ctx.fill(CGRect(x: headCenter.x + headRadius * 0.36, y: topY, width: headRadius, height: headRadius * 1.6))
            ctx.restoreGState()

            ctx.addPath(cone)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW)
            ctx.strokePath()

            // Чёткая 2D-опушка
            let fur = CGPath(roundedRect: CGRect(x: headCenter.x - headRadius * 0.96, y: topY - 4, width: headRadius * 1.92, height: max(8.5, headRadius * 0.38)), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
            ctx.addPath(fur)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillPath()
            ctx.addPath(fur)
            ctx.strokePath()

            // Большой 2D-помпон
            let pomR = max(5.4, headRadius * 0.30)
            let pomRect = CGRect(x: tipPoint.x - pomR, y: tipPoint.y - pomR, width: pomR * 2, height: pomR * 2)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: pomRect)
            ctx.strokeEllipse(in: pomRect)

        case .bucket:
            ctx.translateBy(x: headCenter.x, y: topY)
            ctx.rotate(by: -0.15)
            let bw = headRadius * 1.54
            let bh = headRadius * 1.18
            let b = CGMutablePath()
            b.move(to: CGPoint(x: -bw * 0.54, y: -3))
            b.addLine(to: CGPoint(x: -bw * 0.38, y: bh))
            b.addLine(to: CGPoint(x: bw * 0.38, y: bh))
            b.addLine(to: CGPoint(x: bw * 0.54, y: -3))
            b.closeSubpath()

            ctx.saveGState()
            ctx.addPath(b)
            ctx.setFillColor(NSColor(calibratedRed: 158/255, green: 178/255, blue: 198/255, alpha: 1).cgColor)
            ctx.fillPath()
            ctx.addPath(b)
            ctx.clip()
            ctx.setFillColor(NSColor(calibratedRed: 124/255, green: 146/255, blue: 168/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: bw * 0.10, y: -4, width: bw * 0.5, height: bh + 8))
            ctx.restoreGState()

            ctx.addPath(b)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW)
            ctx.strokePath()

            let snow = CGRect(x: -bw * 0.34, y: bh - 3.5, width: bw * 0.68, height: 7.5)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: snow)
            ctx.strokeEllipse(in: snow)

        case .beanie:
            let dome = CGMutablePath()
            dome.addArc(center: CGPoint(x: headCenter.x, y: topY), radius: headRadius * 0.90, startAngle: 0, endAngle: .pi, clockwise: false)
            dome.closeSubpath()
            ctx.saveGState()
            ctx.addPath(dome)
            ctx.clip()
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 120/255, blue: 204/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: headCenter.x - headRadius, y: topY, width: headRadius * 2, height: headRadius))
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fill(CGRect(x: headCenter.x - headRadius, y: topY + headRadius * 0.36, width: headRadius * 2, height: 5))
            ctx.restoreGState()
            ctx.addPath(dome)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(inkW)
            ctx.strokePath()

            let cuff = CGPath(roundedRect: CGRect(x: headCenter.x - headRadius * 0.96, y: topY - 4.5, width: headRadius * 1.92, height: 9), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
            ctx.addPath(cuff)
            ctx.setFillColor(HolidayPalette.goldNS.cgColor)
            ctx.fillPath()
            ctx.addPath(cuff)
            ctx.strokePath()

            let pomR = max(5.2, headRadius * 0.28)
            let pom = CGRect(x: headCenter.x - pomR, y: topY + headRadius * 0.92 - pomR, width: pomR * 2, height: pomR * 2)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: pom)
            ctx.strokeEllipse(in: pom)

        case .antlers:
            for pass in 0..<2 {
                ctx.setStrokeColor(pass == 0 ? ink : HolidayPalette.redNS.cgColor)
                ctx.setLineWidth(pass == 0 ? 6.0 : 3.2)
                ctx.addArc(center: CGPoint(x: headCenter.x, y: headCenter.y + headRadius * 0.12), radius: headRadius * 0.92, startAngle: 0.16 * .pi, endAngle: 0.84 * .pi, clockwise: false)
                ctx.strokePath()
            }

            for pass in 0..<2 {
                ctx.setStrokeColor(pass == 0 ? ink : NSColor(calibratedRed: 142/255, green: 88/255, blue: 46/255, alpha: 1).cgColor)
                ctx.setLineWidth(pass == 0 ? max(5.4, headRadius * 0.24) : max(3.0, headRadius * 0.14))
                for sign in [-1.0, 1.0] as [CGFloat] {
                    ctx.move(to: CGPoint(x: headCenter.x + sign * headRadius * 0.42, y: topY))
                    ctx.addLine(to: CGPoint(x: headCenter.x + sign * headRadius * 1.06, y: topY + headRadius * 1.00))
                    ctx.move(to: CGPoint(x: headCenter.x + sign * headRadius * 0.72, y: topY + headRadius * 0.50))
                    ctx.addLine(to: CGPoint(x: headCenter.x + sign * headRadius * 0.54, y: topY + headRadius * 0.92))
                    ctx.move(to: CGPoint(x: headCenter.x + sign * headRadius * 0.84, y: topY + headRadius * 0.64))
                    ctx.addLine(to: CGPoint(x: headCenter.x + sign * headRadius * 1.22, y: topY + headRadius * 0.68))
                }
                ctx.strokePath()
            }

            for sign in [-1.0, 1.0] as [CGFloat] {
                let bRect = CGRect(x: headCenter.x + sign * headRadius * 0.42 - 4, y: topY - 3.5, width: 8, height: 8)
                ctx.setFillColor(HolidayPalette.goldNS.cgColor)
                ctx.fillEllipse(in: bRect)
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(1.6)
                ctx.strokeEllipse(in: bRect)
            }

        case .none:
            break
        }

        ctx.restoreGState()
    }

    private func drawDraggedPropIfNeeded(in ctx: CGContext) {
        guard let prop = engine.draggedProp,
              let pt = engine.draggedPropViewPoint
        else { return }

        ctx.saveGState()
        let badgeSize: CGFloat = 58
        let rect = CGRect(x: pt.x - badgeSize * 0.5, y: pt.y - badgeSize * 0.5, width: badgeSize, height: badgeSize)

        // Плоская мультяшная бумажная карточка-наклейка под перетаскиваемой вещью
        let shadowRect = rect.offsetBy(dx: 2, dy: -3)
        ctx.addPath(CGPath(roundedRect: shadowRect, cornerWidth: 14, cornerHeight: 14, transform: nil))
        ctx.setFillColor(HolidayPalette.inkNS.withAlphaComponent(0.28).cgColor)
        ctx.fillPath()

        let bgPath = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        ctx.addPath(bgPath)
        ctx.setFillColor(HolidayPalette.paperNS.cgColor)
        ctx.fillPath()

        ctx.addPath(bgPath)
        ctx.setStrokeColor(engine.dropTargetSnowmanID != nil ? HolidayPalette.greenNS.cgColor : HolidayPalette.inkNS.cgColor)
        ctx.setLineWidth(2.4)
        ctx.strokePath()

        Holiday2DArtwork.drawProp(prop, in: ctx, rect: rect.insetBy(dx: 5, dy: 8))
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
