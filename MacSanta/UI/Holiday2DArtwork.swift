import AppKit
import CoreGraphics
import SwiftUI

/// Единая 2D-мультяшная палитра и векторные рисунки (в точном стиле иконки Санты:
/// тёплая кремовая бумага, чёткий контур #2C1A18, плоские тени, хвойный зелёный и алый красный).
enum HolidayPalette {
    static let inkNS = NSColor(calibratedRed: 44/255, green: 26/255, blue: 24/255, alpha: 1.0)
    static let paperNS = NSColor(calibratedRed: 250/255, green: 245/255, blue: 232/255, alpha: 1.0)
    static let snowNS = NSColor(calibratedRed: 255/255, green: 253/255, blue: 247/255, alpha: 1.0)
    static let snowShadowNS = NSColor(calibratedRed: 215/255, green: 230/255, blue: 246/255, alpha: 1.0)
    static let greenNS = NSColor(calibratedRed: 31/255, green: 138/255, blue: 76/255, alpha: 1.0)
    static let redNS = NSColor(calibratedRed: 224/255, green: 45/255, blue: 55/255, alpha: 1.0)
    static let redDarkNS = NSColor(calibratedRed: 184/255, green: 28/255, blue: 38/255, alpha: 1.0)
    static let goldNS = NSColor(calibratedRed: 245/255, green: 193/255, blue: 59/255, alpha: 1.0)
    static let orangeNS = NSColor(calibratedRed: 244/255, green: 120/255, blue: 36/255, alpha: 1.0)
    static let orangeDarkNS = NSColor(calibratedRed: 210/255, green: 88/255, blue: 18/255, alpha: 1.0)

    static let ink = Color(nsColor: inkNS)
    static let paper = Color(nsColor: paperNS)
    static let paperRecessed = Color(red: 239/255, green: 231/255, blue: 213/255)
    static let paperHover = Color(red: 245/255, green: 239/255, blue: 224/255)
    static let green = Color(nsColor: greenNS)
    static let greenDark = Color(red: 21/255, green: 104/255, blue: 56/255)
    static let red = Color(nsColor: redNS)
    static let redDark = Color(nsColor: redDarkNS)
    static let gold = Color(nsColor: goldNS)
    static let iceBlue = Color(red: 205/255, green: 226/255, blue: 247/255)
}

enum Holiday2DArtwork {
    static func scarfColors(for style: SnowmanScarfStyle) -> (primary: NSColor, stripe: NSColor, dark: NSColor) {
        switch style {
        case .redStriped:
            return (
                HolidayPalette.redNS,
                HolidayPalette.snowNS,
                HolidayPalette.redDarkNS
            )
        case .emerald:
            return (
                HolidayPalette.greenNS,
                HolidayPalette.goldNS,
                NSColor(calibratedRed: 20/255, green: 96/255, blue: 52/255, alpha: 1.0)
            )
        case .nordicBlue:
            return (
                NSColor(calibratedRed: 46/255, green: 120/255, blue: 204/255, alpha: 1.0),
                HolidayPalette.snowNS,
                NSColor(calibratedRed: 30/255, green: 84/255, blue: 156/255, alpha: 1.0)
            )
        case .golden:
            return (
                HolidayPalette.goldNS,
                HolidayPalette.redNS,
                NSColor(calibratedRed: 204/255, green: 148/255, blue: 28/255, alpha: 1.0)
            )
        case .berryPlum:
            return (
                NSColor(calibratedRed: 152/255, green: 52/255, blue: 122/255, alpha: 1.0),
                NSColor(calibratedRed: 252/255, green: 212/255, blue: 228/255, alpha: 1.0),
                NSColor(calibratedRed: 112/255, green: 34/255, blue: 88/255, alpha: 1.0)
            )
        case .none:
            return (.clear, .clear, .clear)
        }
    }

    /// Рендерит чёткую 2D-иконку предмета для лотка с вещами и предпросмотра перетаскивания
    static func makePropImage(_ prop: SnowmanPropItem, size: NSSize = NSSize(width: 52, height: 42)) -> NSImage {
        NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            drawProp(prop, in: ctx, rect: rect)
            return true
        }
    }

    static func drawProp(_ prop: SnowmanPropItem, in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        let cx = rect.midX
        let cy = rect.midY
        let ink = HolidayPalette.inkNS.cgColor
        let lw: CGFloat = max(1.8, min(rect.width, rect.height) * 0.048)

        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        switch prop {
        case .hat(let style):
            drawHatPreview(style, cx: cx, cy: cy, scale: min(rect.width, rect.height) / 42.0, lw: lw, ink: ink, in: ctx)
        case .scarf(let style):
            drawScarfPreview(style, cx: cx, cy: cy, scale: min(rect.width, rect.height) / 42.0, lw: lw, ink: ink, in: ctx)
        case .nose(let style):
            drawNosePreview(style, cx: cx, cy: cy, scale: min(rect.width, rect.height) / 42.0, lw: lw, ink: ink, in: ctx)
        case .face(let style):
            drawFacePreview(style, cx: cx, cy: cy, scale: min(rect.width, rect.height) / 42.0, lw: lw, ink: ink, in: ctx)
        case .arms(let style):
            drawArmsPreview(style, cx: cx, cy: cy, scale: min(rect.width, rect.height) / 42.0, lw: lw, ink: ink, in: ctx)
        }
        ctx.restoreGState()
    }

    private static func drawNoneBadge(cx: CGFloat, cy: CGFloat, r: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw)
        ctx.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        ctx.move(to: CGPoint(x: cx - r * 0.68, y: cy - r * 0.68))
        ctx.addLine(to: CGPoint(x: cx + r * 0.68, y: cy + r * 0.68))
        ctx.strokePath()
    }

    private static func drawHatPreview(_ style: SnowmanHatStyle, cx: CGFloat, cy: CGFloat, scale s: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: s, y: s)

        switch style {
        case .none:
            drawNoneBadge(cx: 0, cy: 0, r: 10, lw: lw / s, ink: ink, in: ctx)

        case .santaHat:
            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: -14, y: -6))
            cone.addCurve(to: CGPoint(x: 16, y: 2), control1: CGPoint(x: -6, y: 18), control2: CGPoint(x: 14, y: 16))
            cone.addLine(to: CGPoint(x: 11, y: -6))
            cone.closeSubpath()
            ctx.addPath(cone)
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillPath()
            ctx.addPath(cone)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(lw / s)
            ctx.strokePath()

            let brim = CGPath(roundedRect: CGRect(x: -16, y: -11, width: 29, height: 8), cornerWidth: 4, cornerHeight: 4, transform: nil)
            ctx.addPath(brim)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillPath()
            ctx.addPath(brim)
            ctx.strokePath()

            let pom = CGRect(x: 12, y: -3, width: 9, height: 9)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: pom)
            ctx.strokeEllipse(in: pom)

        case .topHat:
            ctx.rotate(by: -0.08)
            let crown = CGPath(roundedRect: CGRect(x: -11, y: -7, width: 22, height: 21), cornerWidth: 3, cornerHeight: 3, transform: nil)
            ctx.addPath(crown)
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 44/255, blue: 52/255, alpha: 1).cgColor)
            ctx.fillPath()
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fill(CGRect(x: -11, y: -6, width: 22, height: 5))
            ctx.addPath(crown)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(lw / s)
            ctx.strokePath()

            let brim = CGPath(roundedRect: CGRect(x: -17, y: -11, width: 34, height: 5.5), cornerWidth: 2.7, cornerHeight: 2.7, transform: nil)
            ctx.addPath(brim)
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 44/255, blue: 52/255, alpha: 1).cgColor)
            ctx.fillPath()
            ctx.addPath(brim)
            ctx.strokePath()

            // Остролист
            ctx.setFillColor(HolidayPalette.greenNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: 3, y: -4, width: 8, height: 4.5))
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: 5, y: -5, width: 4, height: 4))

        case .beanie:
            let dome = CGMutablePath()
            dome.addArc(center: CGPoint(x: 0, y: -5), radius: 13.5, startAngle: 0, endAngle: .pi, clockwise: false)
            dome.closeSubpath()
            ctx.saveGState()
            ctx.addPath(dome)
            ctx.clip()
            ctx.setFillColor(NSColor(calibratedRed: 46/255, green: 120/255, blue: 204/255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: -16, y: -6, width: 32, height: 22))
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fill(CGRect(x: -16, y: 1, width: 32, height: 4))
            ctx.restoreGState()

            ctx.addPath(dome)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(lw / s)
            ctx.strokePath()

            let cuff = CGPath(roundedRect: CGRect(x: -15, y: -11, width: 30, height: 7.5), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)
            ctx.addPath(cuff)
            ctx.setFillColor(HolidayPalette.goldNS.cgColor)
            ctx.fillPath()
            ctx.addPath(cuff)
            ctx.strokePath()

            let pom = CGRect(x: -4.5, y: 7, width: 9, height: 9)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: pom)
            ctx.strokeEllipse(in: pom)

        case .bucket:
            ctx.rotate(by: -0.12)
            let b = CGMutablePath()
            b.move(to: CGPoint(x: -13, y: -10))
            b.addLine(to: CGPoint(x: -9.5, y: 11))
            b.addLine(to: CGPoint(x: 9.5, y: 11))
            b.addLine(to: CGPoint(x: 13, y: -10))
            b.closeSubpath()
            ctx.addPath(b)
            ctx.setFillColor(NSColor(calibratedRed: 158/255, green: 178/255, blue: 198/255, alpha: 1).cgColor)
            ctx.fillPath()
            ctx.addPath(b)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(lw / s)
            ctx.strokePath()

            let snow = CGRect(x: -8, y: 8.5, width: 16, height: 5.5)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: snow)
            ctx.strokeEllipse(in: snow)

        case .antlers:
            ctx.setStrokeColor(HolidayPalette.redNS.cgColor)
            ctx.setLineWidth(3.2)
            ctx.addArc(center: CGPoint(x: 0, y: -11), radius: 13, startAngle: 0.12 * .pi, endAngle: 0.88 * .pi, clockwise: false)
            ctx.strokePath()

            ctx.setStrokeColor(NSColor(calibratedRed: 130/255, green: 80/255, blue: 42/255, alpha: 1).cgColor)
            ctx.setLineWidth(3.2)
            for sign in [-1.0, 1.0] as [CGFloat] {
                ctx.move(to: CGPoint(x: sign * 7, y: 0))
                ctx.addLine(to: CGPoint(x: sign * 15, y: 14))
                ctx.move(to: CGPoint(x: sign * 11, y: 7))
                ctx.addLine(to: CGPoint(x: sign * 7, y: 14))
                ctx.move(to: CGPoint(x: sign * 12, y: 8))
                ctx.addLine(to: CGPoint(x: sign * 18, y: 8))
            }
            ctx.strokePath()
            ctx.setFillColor(HolidayPalette.goldNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: -9.5, y: -3, width: 5, height: 5))
            ctx.fillEllipse(in: CGRect(x: 4.5, y: -3, width: 5, height: 5))
        }
    }

    private static func drawScarfPreview(_ style: SnowmanScarfStyle, cx: CGFloat, cy: CGFloat, scale s: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: s, y: s)

        guard style != .none else {
            drawNoneBadge(cx: 0, cy: 0, r: 10, lw: lw / s, ink: ink, in: ctx)
            return
        }

        let colors = scarfColors(for: style)
        // Хвостик
        let tail = CGPath(roundedRect: CGRect(x: 4, y: -14, width: 9, height: 18), cornerWidth: 3, cornerHeight: 3, transform: nil)
        ctx.addPath(tail)
        ctx.setFillColor(colors.primary.cgColor)
        ctx.fillPath()
        ctx.addPath(tail)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw / s)
        ctx.strokePath()

        // Воротник
        let collar = CGPath(roundedRect: CGRect(x: -17, y: 0, width: 34, height: 10), cornerWidth: 5, cornerHeight: 5, transform: nil)
        ctx.saveGState()
        ctx.addPath(collar)
        ctx.clip()
        ctx.setFillColor(colors.primary.cgColor)
        ctx.fill(CGRect(x: -18, y: -1, width: 36, height: 12))
        ctx.setFillColor(colors.stripe.cgColor)
        for sx in [-11.0, -3.0, 5.0, 13.0] as [CGFloat] {
            ctx.fill(CGRect(x: sx, y: -1, width: 3, height: 12))
        }
        ctx.restoreGState()
        ctx.addPath(collar)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw / s)
        ctx.strokePath()
    }

    private static func drawNosePreview(_ style: SnowmanNoseStyle, cx: CGFloat, cy: CGFloat, scale s: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: s, y: s)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw / s)

        switch style {
        case .carrot:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -13, y: 6))
            p.addLine(to: CGPoint(x: 15, y: 0))
            p.addLine(to: CGPoint(x: -13, y: -6))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.setFillColor(HolidayPalette.orangeNS.cgColor)
            ctx.fillPath()
            ctx.addPath(p)
            ctx.strokePath()

        case .redButton:
            let r = CGRect(x: -9, y: -9, width: 18, height: 18)
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillEllipse(in: r)
            ctx.strokeEllipse(in: r)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillEllipse(in: CGRect(x: -4, y: 1, width: 4.5, height: 4.5))

        case .pinecone:
            let r = CGRect(x: -11, y: -8, width: 22, height: 16)
            ctx.setFillColor(NSColor(calibratedRed: 132/255, green: 80/255, blue: 42/255, alpha: 1).cgColor)
            ctx.fillEllipse(in: r)
            ctx.strokeEllipse(in: r)
        }
    }

    private static func drawFacePreview(_ style: SnowmanFaceStyle, cx: CGFloat, cy: CGFloat, scale s: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: s, y: s)
        let r = CGRect(x: -13, y: -13, width: 26, height: 26)
        ctx.setFillColor(HolidayPalette.snowNS.cgColor)
        ctx.fillEllipse(in: r)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw / s)
        ctx.strokeEllipse(in: r)

        switch style {
        case .classic:
            ctx.setFillColor(ink)
            ctx.fillEllipse(in: CGRect(x: -7, y: 1, width: 4, height: 5))
            ctx.fillEllipse(in: CGRect(x: 3, y: 1, width: 4, height: 5))
        case .joyful:
            ctx.addArc(center: CGPoint(x: -5, y: 2), radius: 3, startAngle: 0.15 * .pi, endAngle: 0.85 * .pi, clockwise: false)
            ctx.strokePath()
            ctx.addArc(center: CGPoint(x: 5, y: 2), radius: 3, startAngle: 0.15 * .pi, endAngle: 0.85 * .pi, clockwise: false)
            ctx.strokePath()
        case .wink:
            ctx.setFillColor(ink)
            ctx.fillEllipse(in: CGRect(x: -7, y: 1, width: 4, height: 5))
            ctx.addArc(center: CGPoint(x: 5, y: 2), radius: 3, startAngle: 0.15 * .pi, endAngle: 0.85 * .pi, clockwise: false)
            ctx.strokePath()
        case .sunglasses:
            ctx.setFillColor(ink)
            ctx.fill(CGRect(x: -10, y: 0, width: 9, height: 6))
            ctx.fill(CGRect(x: 1, y: 0, width: 9, height: 6))
            ctx.move(to: CGPoint(x: -1, y: 3))
            ctx.addLine(to: CGPoint(x: 1, y: 3))
            ctx.strokePath()
        }
        // Улыбка
        ctx.addArc(center: CGPoint(x: 0, y: -3), radius: 5.5, startAngle: 1.15 * .pi, endAngle: 1.85 * .pi, clockwise: false)
        ctx.strokePath()
    }

    private static func drawArmsPreview(_ style: SnowmanArmStyle, cx: CGFloat, cy: CGFloat, scale s: CGFloat, lw: CGFloat, ink: CGColor, in ctx: CGContext) {
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: s, y: s)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw / s)

        switch style {
        case .none:
            drawNoneBadge(cx: 0, cy: 0, r: 10, lw: lw / s, ink: ink, in: ctx)

        case .mittens:
            let mit = CGRect(x: -8, y: -6, width: 15, height: 18)
            ctx.setFillColor(HolidayPalette.redNS.cgColor)
            ctx.fillEllipse(in: mit)
            ctx.strokeEllipse(in: mit)
            let thumb = CGRect(x: 4, y: -2, width: 7, height: 9)
            ctx.fillEllipse(in: thumb)
            ctx.strokeEllipse(in: thumb)
            let cuff = CGPath(roundedRect: CGRect(x: -9, y: -11, width: 17, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil)
            ctx.addPath(cuff)
            ctx.setFillColor(HolidayPalette.snowNS.cgColor)
            ctx.fillPath()
            ctx.addPath(cuff)
            ctx.strokePath()

        case .twigs:
            ctx.setStrokeColor(NSColor(calibratedRed: 112/255, green: 68/255, blue: 38/255, alpha: 1).cgColor)
            ctx.setLineWidth(3.2)
            ctx.move(to: CGPoint(x: -14, y: -8))
            ctx.addLine(to: CGPoint(x: 13, y: 8))
            ctx.move(to: CGPoint(x: 2, y: 1))
            ctx.addLine(to: CGPoint(x: 3, y: 12))
            ctx.move(to: CGPoint(x: 5, y: 3))
            ctx.addLine(to: CGPoint(x: 15, y: -2))
            ctx.strokePath()

        case .broom:
            ctx.setStrokeColor(NSColor(calibratedRed: 122/255, green: 76/255, blue: 38/255, alpha: 1).cgColor)
            ctx.setLineWidth(3.0)
            ctx.move(to: CGPoint(x: -10, y: -12))
            ctx.addLine(to: CGPoint(x: 6, y: 5))
            ctx.strokePath()
            let brush = CGMutablePath()
            brush.move(to: CGPoint(x: 3, y: 2))
            brush.addLine(to: CGPoint(x: 4, y: 15))
            brush.addLine(to: CGPoint(x: 16, y: 11))
            brush.closeSubpath()
            ctx.addPath(brush)
            ctx.setFillColor(HolidayPalette.goldNS.cgColor)
            ctx.fillPath()
            ctx.addPath(brush)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(lw / s)
            ctx.strokePath()

        case .garland:
            ctx.move(to: CGPoint(x: -16, y: 4))
            ctx.addQuadCurve(to: CGPoint(x: 16, y: 4), control: CGPoint(x: 0, y: -8))
            ctx.strokePath()
            let bulbs: [(CGFloat, CGFloat, NSColor)] = [
                (-10, -1, HolidayPalette.redNS),
                (0, -4, HolidayPalette.goldNS),
                (10, -1, HolidayPalette.greenNS)
            ]
            for (bx, by, col) in bulbs {
                let br = CGRect(x: bx - 4, y: by - 4, width: 8, height: 8)
                ctx.setFillColor(col.cgColor)
                ctx.fillEllipse(in: br)
                ctx.strokeEllipse(in: br)
            }
        }
    }
}
