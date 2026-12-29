import AppKit
import SwiftUI

struct MenuBarControlView: View {
    @ObservedObject var settings: HolidaySettings

    var body: some View {
        VStack(spacing: 0) {
            // 1. Хвойно-зелёная «открыточная» шапка в точном стиле 2D-иконки Санты
            postcardHeader

            Rectangle()
                .fill(HolidayPalette.ink)
                .frame(height: 2)

            // 2. Тёплая кремовая бумага с тактильными 2D-контролами (без неона и без эмодзи)
            VStack(alignment: .leading, spacing: 11) {
                santaSection

                snowSection

                dockSection

                footerRow
            }
            .padding(13)
            .background(HolidayPalette.paper)
        }
        .frame(width: 332)
        .background(HolidayPalette.paper)
    }

    // MARK: - Шапка

    private var postcardHeader: some View {
        ZStack {
            // Хвойно-зелёный фон с едва заметными диагональными полосами (как на иконке приложения)
            HolidayPalette.green

            Canvas { ctx, size in
                var stripeCtx = ctx
                stripeCtx.translateBy(x: size.width * 0.5, y: size.height * 0.5)
                stripeCtx.rotate(by: .radians(-0.45))
                for sx in stride(from: -300.0, through: 300.0, by: 36.0) {
                    stripeCtx.fill(
                        Path(CGRect(x: sx, y: -120, width: 14, height: 240)),
                        with: .color(Color.white.opacity(0.07))
                    )
                }
            }

            HStack(spacing: 10) {
                // Мини-портрет нашей настоящей 2D-иконки Санты!
                if let appIcon = NSImage(named: NSImage.applicationIconName) {
                    Image(nsImage: appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 46, height: 46)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("MacSanta")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(HolidayPalette.paper)
                    Text("Снег, снеговики и подарки")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(HolidayPalette.paper.opacity(0.86))
                }

                Spacer()

                // Бумажная почтовая марка со счётчиком
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Снеговики: \(settings.snowmenBuiltCount)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                    Text("Подарки: \(settings.giftsDeliveredCount)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundStyle(HolidayPalette.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(HolidayPalette.paper)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(HolidayPalette.ink, lineWidth: 1.6)
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(height: 66)
    }

    // MARK: - Санта

    private var santaSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                PaperButton(
                    title: "Вызвать Санту",
                    fill: HolidayPalette.red,
                    foreground: HolidayPalette.paper,
                    fullWidth: true
                ) {
                    settings.onSummonSanta?()
                }

                PaperButton(
                    title: "Подарок",
                    fill: HolidayPalette.gold,
                    foreground: HolidayPalette.ink,
                    fullWidth: false
                ) {
                    settings.onSpawnTestGift?()
                }
            }

            PaperSectionBox {
                VStack(spacing: 8) {
                    PaperToggleRow(title: "Санта прилетает сам", isOn: $settings.autoSantaEnabled)

                    if settings.autoSantaEnabled {
                        HStack(spacing: 5) {
                            ForEach([(30.0, "30 с"), (60.0, "1 мин"), (120.0, "2 мин"), (300.0, "5 мин")], id: \.0) { item in
                                let selected = abs(settings.santaIntervalSeconds - item.0) < 1
                                PaperTabButton(title: item.1, isSelected: selected) {
                                    settings.santaIntervalSeconds = item.0
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Снегопад

    private var snowSection: some View {
        PaperSectionBox {
            VStack(spacing: 9) {
                PaperToggleRow(title: "Снегопад на экране", isOn: $settings.isSnowing)

                PaperSliderRow(
                    title: "Густота",
                    valueLabel: "\(Int(settings.snowIntensity))",
                    value: $settings.snowIntensity,
                    range: 30...300,
                    step: 10,
                    fillColor: HolidayPalette.green
                )

                PaperSliderRow(
                    title: "Размер снежинок",
                    valueLabel: String(format: "%.1f×", settings.snowflakeSize),
                    value: $settings.snowflakeSize,
                    range: 0.5...2.2,
                    step: 0.1,
                    fillColor: HolidayPalette.green
                )

                PaperSliderRow(
                    title: "Ветер",
                    valueLabel: windLabel,
                    value: $settings.windStrength,
                    range: -1.4...1.4,
                    step: 0.1,
                    fillColor: HolidayPalette.green
                )
            }
        }
    }

    private var windLabel: String {
        if abs(settings.windStrength) < 0.15 { return "Штиль" }
        return settings.windStrength > 0 ? "Вправо" : "Влево"
    }

    // MARK: - Сугроб и снеговики

    private var dockSection: some View {
        PaperSectionBox {
            VStack(spacing: 9) {
                PaperToggleRow(title: "Лепка снеговиков мышкой", isOn: $settings.interactiveSnowEnabled)

                HStack(spacing: 5) {
                    PaperTabButton(title: "На Dock", isSelected: settings.dockSnowMode == .autoDock) {
                        settings.dockSnowMode = .autoDock
                    }
                    PaperTabButton(title: "Над Dock", isSelected: settings.dockSnowMode == .fullBottomShelf) {
                        settings.dockSnowMode = .fullBottomShelf
                    }
                    PaperTabButton(title: "Внизу", isSelected: settings.dockSnowMode == .screenBottomOnly) {
                        settings.dockSnowMode = .screenBottomOnly
                    }
                }

                if settings.dockSnowMode == .autoDock {
                    PaperSliderRow(
                        title: "Ширина на Dock",
                        valueLabel: settings.dockWidthAdjustment == 0 ? "Авто" : String(format: "%+.0f", settings.dockWidthAdjustment),
                        value: $settings.dockWidthAdjustment,
                        range: -260...260,
                        step: 10,
                        fillColor: HolidayPalette.green
                    )
                }

                HStack(spacing: 6) {
                    PaperMiniAction(title: "Насыпать снег") {
                        settings.onAddFreshSnow?()
                    }
                    PaperMiniAction(title: "Сброс") {
                        settings.onResetSnowmen?()
                    }
                    PaperMiniAction(title: "Закрыть окна") {
                        settings.onCloseAllGifts?()
                    }
                }
            }
        }
    }

    // MARK: - Подвал

    private var footerRow: some View {
        HStack {
            Text("~/Pictures/MacSantaGifts")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(HolidayPalette.ink.opacity(0.55))
                .lineLimit(1)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Выйти")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(HolidayPalette.redDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(HolidayPalette.paperRecessed)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(HolidayPalette.ink, lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Тактильные 2D-элементы в стиле бумажной открытки

private struct PaperSectionBox<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(10)
            .background(HolidayPalette.paperRecessed)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(HolidayPalette.ink.opacity(0.85), lineWidth: 1.6)
            )
    }
}

private struct PaperButton: View {
    let title: String
    let fill: Color
    let foreground: Color
    let fullWidth: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(foreground)
                .padding(.horizontal, 14)
                .padding(.vertical, 8.5)
                .frame(maxWidth: fullWidth ? .infinity : nil)
                .background(fill)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(HolidayPalette.ink, lineWidth: 1.8)
                )
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(HolidayPalette.ink)
                        .offset(x: 0, y: 2.5)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PaperTabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(isSelected ? HolidayPalette.green : HolidayPalette.paper)
                .foregroundStyle(isSelected ? HolidayPalette.paper : HolidayPalette.ink)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(HolidayPalette.ink, lineWidth: isSelected ? 1.7 : 1.2)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PaperMiniAction: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(HolidayPalette.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5.5)
                .background(HolidayPalette.paper)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(HolidayPalette.ink, lineWidth: 1.4)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PaperToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.16)) {
                isOn.toggle()
            }
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(HolidayPalette.ink)
                Spacer()

                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? HolidayPalette.green : HolidayPalette.paper)
                        .frame(width: 38, height: 21)
                        .overlay(Capsule().strokeBorder(HolidayPalette.ink, lineWidth: 1.6))

                    Circle()
                        .fill(HolidayPalette.paper)
                        .frame(width: 15, height: 15)
                        .overlay(Circle().strokeBorder(HolidayPalette.ink, lineWidth: 1.5))
                        .padding(3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct PaperSliderRow: View {
    let title: String
    let valueLabel: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let fillColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(HolidayPalette.ink.opacity(0.85))
                Spacer()
                Text(valueLabel)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(HolidayPalette.ink)
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let fraction = max(0, min(1, (value - range.lowerBound) / (range.upperBound - range.lowerBound)))
                let thumbX = fraction * (width - 16) + 8

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(HolidayPalette.paper)
                        .frame(height: 8)
                        .overlay(Capsule().strokeBorder(HolidayPalette.ink, lineWidth: 1.5))

                    Capsule()
                        .fill(fillColor)
                        .frame(width: max(8, thumbX), height: 8)
                        .overlay(Capsule().strokeBorder(HolidayPalette.ink, lineWidth: 1.5))

                    Circle()
                        .fill(HolidayPalette.paper)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(HolidayPalette.ink, lineWidth: 1.8))
                        .offset(x: thumbX - 8)
                }
                .frame(height: 18)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let rawFraction = max(0, min(1, drag.location.x / width))
                            let rawVal = range.lowerBound + rawFraction * (range.upperBound - range.lowerBound)
                            let stepped = (rawVal / step).rounded() * step
                            value = max(range.lowerBound, min(range.upperBound, stepped))
                        }
                )
            }
            .frame(height: 18)
        }
    }
}
