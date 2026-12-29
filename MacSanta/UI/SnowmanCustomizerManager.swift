import AppKit
import Combine
import SwiftUI

final class SnowmanWorkshopPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class SnowmanCustomizerState: ObservableObject {
    @Published var snowmanID: UUID?
    @Published var decorations: SnowmanDecorations = SnowmanDecorations()
    @Published var tierCount: Int = 2
}

@MainActor
final class SnowmanCustomizerManager {
    private let state = SnowmanCustomizerState()
    private var panel: SnowmanWorkshopPanel?
    private weak var engine: SnowSimulationEngine?

    init(engine: SnowSimulationEngine) {
        self.engine = engine
    }

    func isMouseOverPanel(_ screenPoint: CGPoint) -> Bool {
        guard let panel, panel.isVisible else { return false }
        return panel.frame.insetBy(dx: -6, dy: -6).contains(screenPoint)
    }

    func update(for snowman: Snowman?) {
        guard let snowman else {
            hide()
            return
        }

        state.snowmanID = snowman.id
        state.decorations = snowman.decorations
        state.tierCount = snowman.tierRadii.count

        let panelSize = NSSize(width: 318, height: 342)
        let targetOrigin = computeOrigin(for: snowman, panelSize: panelSize)

        if let existing = panel {
            existing.setFrame(NSRect(origin: targetOrigin, size: panelSize), display: true, animate: existing.isVisible)
            if !existing.isVisible {
                existing.alphaValue = 0
                existing.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.20
                    existing.animator().alphaValue = 1
                }
            }
            return
        }

        let newPanel = SnowmanWorkshopPanel(
            contentRect: NSRect(origin: targetOrigin, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.isMovableByWindowBackground = true
        newPanel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 2)
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.isReleasedWhenClosed = false

        let view = SnowmanCustomizerView(
            state: state,
            onMutate: { [weak self] mutate in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.updateDecorations(for: id, mutate: mutate)
            },
            onRandomize: { [weak self] in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.updateDecorations(for: id) { dec in
                    dec = SnowmanDecorations.randomizedStyle()
                }
            },
            onAddTier: { [weak self] in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.addThirdTier(to: id)
            },
            onScale: { [weak self] factor in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.scaleSnowman(id: id, by: factor)
            },
            onDestroy: { [weak self] in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.destroySnowman(id: id)
            },
            onClose: { [weak self] in
                self?.engine?.selectSnowman(id: nil)
            }
        )

        newPanel.contentView = NSHostingView(rootView: view)
        self.panel = newPanel

        newPanel.alphaValue = 0
        newPanel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            newPanel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            panel.animator().alphaValue = 0
        } completionHandler: {
            Task { @MainActor in
                panel.orderOut(nil)
            }
        }
    }

    private func computeOrigin(for snowman: Snowman, panelSize: NSSize) -> CGPoint {
        let screen = NSScreen.screens.first ?? NSScreen.main
        let frame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let visible = screen?.visibleFrame ?? frame

        let desiredX = frame.minX + snowman.x - panelSize.width * 0.5
        let desiredY = frame.minY + snowman.baseY + snowman.totalHeight + 34

        let clampedX = max(visible.minX + 14, min(visible.maxX - panelSize.width - 14, desiredX))
        let clampedY = max(visible.minY + 20, min(visible.maxY - panelSize.height - 16, desiredY))
        return CGPoint(x: clampedX, y: clampedY)
    }
}

// MARK: - SwiftUI «Мастерская снеговика»

struct SnowmanCustomizerView: View {
    @ObservedObject var state: SnowmanCustomizerState

    let onMutate: ((inout SnowmanDecorations) -> Void) -> Void
    let onRandomize: () -> Void
    let onAddTier: () -> Void
    let onScale: (CGFloat) -> Void
    let onDestroy: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Заголовок мастерской
            HStack(spacing: 8) {
                Text("⛄")
                    .font(.system(size: 16))
                Text("Мастерская снеговика")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Button(action: onRandomize) {
                    HStack(spacing: 4) {
                        Text("🎲")
                            .font(.system(size: 11))
                        Text("Образ")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.96, green: 0.76, blue: 0.24).opacity(0.22))
                    .foregroundStyle(Color(red: 1.0, green: 0.90, blue: 0.55))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(Color(red: 1.0, green: 0.84, blue: 0.35).opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Случайный праздничный наряд")

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.10))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            // 1. Шапки
            sectionBlock(title: "ШАПКА") {
                HStack(spacing: 5) {
                    ForEach(SnowmanHatStyle.allCases) { hat in
                        let selected = state.decorations.hat == hat
                        Button {
                            onMutate { $0.hat = hat }
                        } label: {
                            VStack(spacing: 2) {
                                Text(hat.icon)
                                    .font(.system(size: 15))
                                Text(hat.title)
                                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(selected ? Color(red: 0.88, green: 0.20, blue: 0.26).opacity(0.88) : Color.white.opacity(0.08))
                            .foregroundStyle(selected ? .white : .white.opacity(0.82))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color(red: 1.0, green: 0.84, blue: 0.36) : Color.white.opacity(0.10), lineWidth: selected ? 1.4 : 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 2. Цветные свотчи шарфов
            sectionBlock(title: "ШАРФ") {
                HStack(spacing: 8) {
                    ForEach(SnowmanScarfStyle.allCases) { scarf in
                        let selected = state.decorations.scarf == scarf
                        Button {
                            onMutate { $0.scarf = scarf }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(scarfColor(scarf))
                                    .frame(width: 26, height: 26)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(selected ? Color(red: 1.0, green: 0.86, blue: 0.34) : Color.white.opacity(0.32), lineWidth: selected ? 2.4 : 1)
                                    )

                                if scarf == .none {
                                    Image(systemName: "nosign")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.75))
                                } else if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .black))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .help(scarf.title)
                    }
                    Spacer()
                    Text(state.decorations.scarf.title)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }

            // 3. Лицо и Нос в одной аккуратной строке
            HStack(spacing: 10) {
                sectionBlock(title: "ЛИЦО") {
                    HStack(spacing: 4) {
                        ForEach(SnowmanFaceStyle.allCases) { face in
                            let selected = state.decorations.face == face
                            Button {
                                onMutate { $0.face = face }
                            } label: {
                                Text(face.icon)
                                    .font(.system(size: 15))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(selected ? Color(red: 0.22, green: 0.56, blue: 0.90).opacity(0.85) : Color.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(selected ? Color.white.opacity(0.85) : Color.white.opacity(0.10), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(face.title)
                        }
                    }
                }

                sectionBlock(title: "НОС") {
                    HStack(spacing: 4) {
                        ForEach(SnowmanNoseStyle.allCases) { nose in
                            let selected = state.decorations.nose == nose
                            Button {
                                onMutate { $0.nose = nose }
                            } label: {
                                Text(nose.icon)
                                    .font(.system(size: 15))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(selected ? Color(red: 0.92, green: 0.48, blue: 0.14).opacity(0.88) : Color.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(selected ? Color.white.opacity(0.85) : Color.white.opacity(0.10), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(nose.title)
                        }
                    }
                }
                .frame(width: 112)
            }

            // 4. Руки и аксессуар
            sectionBlock(title: "РУКИ И АКСЕССУАР") {
                HStack(spacing: 5) {
                    ForEach(SnowmanArmStyle.allCases) { arm in
                        let selected = state.decorations.arms == arm
                        Button {
                            onMutate { $0.arms = arm }
                        } label: {
                            VStack(spacing: 2) {
                                Text(arm.icon)
                                    .font(.system(size: 14))
                                Text(arm.title)
                                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(selected ? Color(red: 0.16, green: 0.62, blue: 0.40).opacity(0.90) : Color.white.opacity(0.08))
                            .foregroundStyle(selected ? .white : .white.opacity(0.82))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color(red: 0.56, green: 0.96, blue: 0.72) : Color.white.opacity(0.10), lineWidth: selected ? 1.3 : 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 5. Размер, 3-й шар и рассыпание
            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    Button {
                        onScale(0.90)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 10.5, weight: .bold))
                            .frame(width: 26, height: 26)
                            .background(Color.white.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Уменьшить снеговика")

                    Button {
                        onScale(1.10)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10.5, weight: .bold))
                            .frame(width: 26, height: 26)
                            .background(Color.white.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Увеличить снеговика")
                }
                .foregroundStyle(.white)

                if state.tierCount < 3 {
                    Button(action: onAddTier) {
                        HStack(spacing: 4) {
                            Text("⛄")
                                .font(.system(size: 11))
                            Text("+ 3-й шар")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.24, green: 0.62, blue: 0.94), Color(red: 0.16, green: 0.44, blue: 0.80)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer()
                }

                Button(action: onDestroy) {
                    HStack(spacing: 4) {
                        Text("💥")
                            .font(.system(size: 11))
                        Text("Рассыпать")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Color(red: 0.88, green: 0.20, blue: 0.24).opacity(0.28))
                    .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.74))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color(red: 0.95, green: 0.30, blue: 0.34).opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.13, blue: 0.24).opacity(0.96),
                    Color(red: 0.12, green: 0.16, blue: 0.30).opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color(red: 1.0, green: 0.86, blue: 0.46).opacity(0.65), Color.white.opacity(0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.3
                )
        )
    }

    private func sectionBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Color(red: 0.74, green: 0.86, blue: 1.0).opacity(0.75))
            content()
        }
    }

    private func scarfColor(_ style: SnowmanScarfStyle) -> Color {
        switch style {
        case .redStriped: return Color(red: 0.88, green: 0.16, blue: 0.22)
        case .emerald: return Color(red: 0.14, green: 0.60, blue: 0.36)
        case .nordicBlue: return Color(red: 0.20, green: 0.52, blue: 0.88)
        case .golden: return Color(red: 0.95, green: 0.70, blue: 0.18)
        case .berryPlum: return Color(red: 0.62, green: 0.20, blue: 0.55)
        case .none: return Color.white.opacity(0.12)
        }
    }
}
