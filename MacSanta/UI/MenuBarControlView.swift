import AppKit
import SwiftUI

struct MenuBarControlView: View {
    @ObservedObject var settings: HolidaySettings

    var body: some View {
        ZStack(alignment: .top) {
            // 1. Ночное новогоднее небо + падающие снежинки на фоне
            FestiveBackdropView()

            VStack(alignment: .leading, spacing: 12) {
                // 2. Мерцающая ёлочная гирлянда сверху
                FestiveGarlandHeader()
                    .frame(height: 22)
                    .padding(.top, 2)

                headerBanner

                santaControlCard

                snowControlCard

                dockAndSnowmenCard

                footerBar
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .frame(width: 356)
        .background(Color(red: 0.06, green: 0.10, blue: 0.20))
    }

    // MARK: - Шапка приложения

    private var headerBanner: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.98, green: 0.24, blue: 0.28),
                                Color(red: 0.62, green: 0.08, blue: 0.14)
                            ],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: 28
                        )
                    )
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .strokeBorder(Color(red: 1.0, green: 0.86, blue: 0.42).opacity(0.85), lineWidth: 1.8)
                    )
                    .shadow(color: Color(red: 0.96, green: 0.24, blue: 0.28).opacity(0.45), radius: 8, y: 2)

                Text("🎅")
                    .font(.system(size: 24))
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text("MacSanta")
                        .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text("❄️")
                        .font(.system(size: 13))
                }
                Text("С Рождеством и Новым годом!")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(red: 0.78, green: 0.88, blue: 1.0).opacity(0.82))
            }

            Spacer()

            // Счётчики-значки
            VStack(alignment: .trailing, spacing: 4) {
                statChip(icon: "⛄", count: settings.snowmenBuiltCount, tint: Color(red: 0.32, green: 0.72, blue: 1.0))
                statChip(icon: "🎁", count: settings.giftsDeliveredCount, tint: Color(red: 1.0, green: 0.76, blue: 0.24))
            }
        }
    }

    private func statChip(icon: String, count: Int, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(icon)
                .font(.system(size: 10.5))
            Text("\(count)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2.5)
        .background(tint.opacity(0.22))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.45), lineWidth: 0.9))
    }

    // MARK: - Блок управления Сантой

    private var santaControlCard: some View {
        FestiveGlassCard(title: "САНТА И ПОДАРКИ", accent: Color(red: 0.96, green: 0.30, blue: 0.32)) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        settings.onSummonSanta?()
                    } label: {
                        HStack(spacing: 7) {
                            Text("🛷")
                                .font(.system(size: 15))
                            Text("Вызвать Санту!")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.92, green: 0.18, blue: 0.24),
                                    Color(red: 0.72, green: 0.08, blue: 0.16)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color(red: 1.0, green: 0.85, blue: 0.42).opacity(0.65), lineWidth: 1.2)
                        )
                        .shadow(color: Color(red: 0.90, green: 0.18, blue: 0.22).opacity(0.45), radius: 7, y: 2)
                    }
                    .buttonStyle(.plain)

                    Button {
                        settings.onSpawnTestGift?()
                    } label: {
                        HStack(spacing: 5) {
                            Text("🎁")
                                .font(.system(size: 14))
                            Text("Подарок")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.16, green: 0.62, blue: 0.38),
                                    Color(red: 0.10, green: 0.44, blue: 0.28)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color(red: 0.56, green: 0.96, blue: 0.72).opacity(0.45), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Сразу открыть случайную открытку или записку")
                }

                FestiveToggleRow(
                    icon: "✨",
                    title: "Санта прилетает сам",
                    isOn: $settings.autoSantaEnabled,
                    activeColor: Color(red: 0.92, green: 0.24, blue: 0.28)
                )

                if settings.autoSantaEnabled {
                    HStack(spacing: 5) {
                        ForEach([(30.0, "30с"), (60.0, "1м"), (120.0, "2м"), (300.0, "5м")], id: \.0) { item in
                            let selected = abs(settings.santaIntervalSeconds - item.0) < 1
                            Button {
                                settings.santaIntervalSeconds = item.0
                            } label: {
                                Text(item.1)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(selected ? Color(red: 0.96, green: 0.74, blue: 0.22) : Color.white.opacity(0.07))
                                    .foregroundStyle(selected ? Color(red: 0.14, green: 0.08, blue: 0.04) : .white.opacity(0.80))
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Блок снегопада

    private var snowControlCard: some View {
        FestiveGlassCard(title: "СНЕГОПАД", accent: Color(red: 0.45, green: 0.80, blue: 1.0)) {
            VStack(spacing: 10) {
                FestiveToggleRow(
                    icon: "❄️",
                    title: "Идёт снег на экране",
                    isOn: $settings.isSnowing,
                    activeColor: Color(red: 0.26, green: 0.68, blue: 0.98)
                )

                FestiveSlider(
                    title: "Густота снега",
                    valueText: "\(Int(settings.snowIntensity)) шт",
                    value: $settings.snowIntensity,
                    range: 30...300,
                    step: 10,
                    fillColors: [Color(red: 0.30, green: 0.70, blue: 1.0), Color(red: 0.78, green: 0.94, blue: 1.0)]
                )

                FestiveSlider(
                    title: "Размер снежинок",
                    valueText: String(format: "%.1f×", settings.snowflakeSize),
                    value: $settings.snowflakeSize,
                    range: 0.5...2.2,
                    step: 0.1,
                    fillColors: [Color(red: 0.48, green: 0.76, blue: 1.0), Color.white]
                )

                FestiveSlider(
                    title: "Ветер",
                    valueText: windDescription,
                    value: $settings.windStrength,
                    range: -1.4...1.4,
                    step: 0.1,
                    fillColors: [Color(red: 0.35, green: 0.84, blue: 0.86), Color(red: 0.62, green: 0.94, blue: 1.0)]
                )
            }
        }
    }

    private var windDescription: String {
        if abs(settings.windStrength) < 0.15 { return "Штиль" }
        return settings.windStrength > 0 ? "Вправо →" : "← Влево"
    }

    // MARK: - Блок сугробов и снеговиков

    private var dockAndSnowmenCard: some View {
        FestiveGlassCard(title: "СУГРОБ И СНЕГОВИКИ", accent: Color(red: 0.32, green: 0.86, blue: 0.58)) {
            VStack(spacing: 10) {
                FestiveToggleRow(
                    icon: "⛄",
                    title: "Лепка снеговиков мышкой",
                    isOn: $settings.interactiveSnowEnabled,
                    activeColor: Color(red: 0.18, green: 0.72, blue: 0.46)
                )

                // Кастомный переключатель расположения сугроба
                HStack(spacing: 5) {
                    dockModePill(.autoDock, label: "На Dock")
                    dockModePill(.fullBottomShelf, label: "Над Dock")
                    dockModePill(.screenBottomOnly, label: "Внизу")
                }

                if settings.dockSnowMode == .autoDock {
                    FestiveSlider(
                        title: "Ширина на Dock",
                        valueText: settings.dockWidthAdjustment == 0 ? "Авто" : String(format: "%+.0f pt", settings.dockWidthAdjustment),
                        value: $settings.dockWidthAdjustment,
                        range: -260...260,
                        step: 10,
                        fillColors: [Color(red: 0.24, green: 0.76, blue: 0.54), Color(red: 0.68, green: 0.96, blue: 0.82)]
                    )
                }

                // Быстрые кнопки действий
                HStack(spacing: 6) {
                    festiveActionChip(icon: "🌨️", label: "Сугроб") {
                        settings.onAddFreshSnow?()
                    }
                    festiveActionChip(icon: "🧹", label: "Убрать ⛄") {
                        settings.onResetSnowmen?()
                    }
                    festiveActionChip(icon: "✕", label: "Подарки") {
                        settings.onCloseAllGifts?()
                    }
                }
            }
        }
    }

    private func dockModePill(_ mode: DockSnowMode, label: String) -> some View {
        let selected = settings.dockSnowMode == mode
        return Button {
            settings.dockSnowMode = mode
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5.5)
                .background(selected ? Color(red: 0.20, green: 0.68, blue: 0.46) : Color.white.opacity(0.07))
                .foregroundStyle(selected ? .white : .white.opacity(0.76))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(selected ? Color(red: 0.62, green: 0.98, blue: 0.78).opacity(0.6) : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func festiveActionChip(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(icon)
                    .font(.system(size: 11))
                Text(label)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6.5)
            .background(Color.white.opacity(0.09))
            .foregroundStyle(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.9)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Нижняя строка

    private var footerBar: some View {
        HStack {
            Text("📁 ~/Pictures/MacSantaGifts")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.50))
                .lineLimit(1)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Выйти")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4.5)
                    .background(Color(red: 0.90, green: 0.22, blue: 0.26).opacity(0.24))
                    .foregroundStyle(Color(red: 1.0, green: 0.74, blue: 0.76))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(Color(red: 0.95, green: 0.30, blue: 0.34).opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }
}

// MARK: - Кастомные новогодние UI-компоненты

private struct FestiveGlassCard<Content: View>: View {
    let title: String
    let accent: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                    .shadow(color: accent, radius: 4)
                Text(title)
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                    .tracking(0.9)
                    .foregroundStyle(Color.white.opacity(0.70))
            }

            content()
        }
        .padding(11)
        .background(Color.white.opacity(0.065))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.white.opacity(0.13), lineWidth: 1)
        )
    }
}

private struct FestiveToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool
    let activeColor: Color

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.75)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Text(icon)
                    .font(.system(size: 13))
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer()

                // Кастомный новогодний свитч
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? activeColor : Color.white.opacity(0.16))
                        .frame(width: 38, height: 21)
                        .overlay(
                            Capsule()
                                .strokeBorder(isOn ? Color.white.opacity(0.35) : Color.white.opacity(0.15), lineWidth: 1)
                        )

                    Circle()
                        .fill(Color.white)
                        .frame(width: 15, height: 15)
                        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                        .padding(3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct FestiveSlider: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let fillColors: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.80))
                Spacer()
                Text(valueText)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.84, green: 0.94, blue: 1.0))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1.5)
                    .background(Color.white.opacity(0.09))
                    .clipShape(Capsule())
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let fraction = max(0, min(1, (value - range.lowerBound) / (range.upperBound - range.lowerBound)))
                let thumbX = fraction * (width - 16) + 8

                ZStack(alignment: .leading) {
                    // Заснеженный трек
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                        .frame(height: 6)

                    // Светящаяся заполненная полоса
                    Capsule()
                        .fill(LinearGradient(colors: fillColors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, thumbX), height: 6)

                    // Снежный шарик-ползунок
                    Circle()
                        .fill(Color.white)
                        .frame(width: 15, height: 15)
                        .overlay(
                            Circle()
                                .strokeBorder(fillColors.first ?? .white, lineWidth: 2)
                        )
                        .shadow(color: (fillColors.first ?? .white).opacity(0.65), radius: 5)
                        .offset(x: thumbX - 7.5)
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

/// Живая мерцающая новогодняя гирлянда в шапке меню
private struct FestiveGarlandHeader: View {
    private let bulbColors: [Color] = [
        Color(red: 1.0, green: 0.28, blue: 0.30),
        Color(red: 1.0, green: 0.84, blue: 0.22),
        Color(red: 0.22, green: 0.90, blue: 0.54),
        Color(red: 0.34, green: 0.78, blue: 1.0),
        Color(red: 1.0, green: 0.48, blue: 0.76)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                var wire = Path()
                wire.move(to: CGPoint(x: 0, y: 4))
                wire.addQuadCurve(
                    to: CGPoint(x: size.width, y: 4),
                    control: CGPoint(x: size.width * 0.5, y: size.height + 2)
                )
                ctx.stroke(wire, with: .color(Color.white.opacity(0.24)), lineWidth: 1.4)

                let count = 11
                for i in 0..<count {
                    let frac = CGFloat(i) / CGFloat(count - 1)
                    let px = frac * size.width
                    let sag = 4 * frac * (1 - frac) * (size.height - 6)
                    let py = 6 + sag

                    let color = bulbColors[i % bulbColors.count]
                    let pulse = 0.62 + 0.38 * sin(t * 3.2 + Double(i) * 0.85)

                    // Мягкое свечение лампочки
                    let haloRect = CGRect(x: px - 7, y: py - 7, width: 14, height: 14)
                    ctx.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.26 * pulse)))

                    // Сама лампочка
                    let bulbRect = CGRect(x: px - 3.3, y: py - 3.3, width: 6.6, height: 6.6)
                    ctx.fill(Path(ellipseIn: bulbRect), with: .color(color.opacity(0.75 + 0.25 * pulse)))
                    let coreRect = CGRect(x: px - 1.2, y: py - 1.5, width: 2.4, height: 2.4)
                    ctx.fill(Path(ellipseIn: coreRect), with: .color(.white.opacity(0.85 * pulse)))
                }
            }
        }
    }
}

/// Тёмно-зимний фон меню с мягко плывущими снежинками
private struct FestiveBackdropView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.11, blue: 0.22),
                    Color(red: 0.10, green: 0.15, blue: 0.29),
                    Color(red: 0.13, green: 0.11, blue: 0.24)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    for i in 0..<24 {
                        let seed = Double(i)
                        let speed = 14.0 + (seed.truncatingRemainder(dividingBy: 5.0)) * 5.0
                        let baseX = ((seed * 67.3).truncatingRemainder(dividingBy: max(1, size.width)))
                        let x = baseX + sin(t * 0.9 + seed) * 10.0
                        let y = (t * speed + seed * 41.0).truncatingRemainder(dividingBy: max(1, size.height + 20)) - 10
                        let r: CGFloat = CGFloat(2.2 + (seed.truncatingRemainder(dividingBy: 3.0)) * 1.1)

                        var star = Path()
                        for arm in 0..<3 {
                            let a = CGFloat(arm) * (.pi / 3.0) + CGFloat(t * 0.4 + seed)
                            star.move(to: CGPoint(x: x - cos(a) * r, y: y - sin(a) * r))
                            star.addLine(to: CGPoint(x: x + cos(a) * r, y: y + sin(a) * r))
                        }
                        ctx.stroke(star, with: .color(Color.white.opacity(0.16)), lineWidth: 0.9)
                    }
                }
            }
        }
    }
}
