import AppKit
import Combine
import SwiftUI

enum PropTrayCategory: String, CaseIterable, Identifiable {
    case hats = "Шапки"
    case scarves = "Шарфы"
    case face = "Лицо"
    case arms = "Руки"

    var id: String { rawValue }
}

final class SnowmanWorkshopPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class SnowmanCustomizerState: ObservableObject {
    @Published var snowmanID: UUID?
    @Published var decorations: SnowmanDecorations = SnowmanDecorations()
    @Published var tierCount: Int = 2
    @Published var activeCategory: PropTrayCategory = .hats
    @Published var isDraggingProp: Bool = false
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

        let panelSize = NSSize(width: 312, height: 274)
        let targetOrigin = computeOrigin(for: snowman, panelSize: panelSize)

        if let existing = panel {
            existing.setFrame(NSRect(origin: targetOrigin, size: panelSize), display: true, animate: existing.isVisible)
            if !existing.isVisible {
                existing.alphaValue = 0
                existing.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.18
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

        let view = SnowmanPropTrayView(
            state: state,
            onEquipProp: { [weak self] prop in
                guard let id = self?.state.snowmanID else { return }
                self?.engine?.applyProp(prop, to: id)
            },
            onDragPropChanged: { [weak self] prop in
                self?.state.isDraggingProp = true
                self?.engine?.updateDraggedProp(prop, globalScreenPoint: NSEvent.mouseLocation)
            },
            onDragPropEnded: { [weak self] prop in
                guard let self else { return }
                self.state.isDraggingProp = false
                let globalPt = NSEvent.mouseLocation
                let droppedOnAny = self.engine?.finishDraggingProp(prop, atGlobalScreenPoint: globalPt) ?? false
                // Если отпустили недалеко/внутри лотка, всё равно надеваем на выбранного снеговика
                if !droppedOnAny, let id = self.state.snowmanID, self.isMouseOverPanel(globalPt) {
                    self.engine?.applyProp(prop, to: id)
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
            ctx.duration = 0.18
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
        let desiredY = frame.minY + snowman.baseY + snowman.totalHeight + 28

        let clampedX = max(visible.minX + 14, min(visible.maxX - panelSize.width - 14, desiredX))
        let clampedY = max(visible.minY + 20, min(visible.maxY - panelSize.height - 16, desiredY))
        return CGPoint(x: clampedX, y: clampedY)
    }
}

// MARK: - 2D-лоток с нарисованными вещами (клик или перетаскивание на любого снеговика)

struct SnowmanPropTrayView: View {
    @ObservedObject var state: SnowmanCustomizerState

    let onEquipProp: (SnowmanPropItem) -> Void
    let onDragPropChanged: (SnowmanPropItem) -> Void
    let onDragPropEnded: (SnowmanPropItem) -> Void
    let onAddTier: () -> Void
    let onScale: (CGFloat) -> Void
    let onDestroy: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Хвойно-зелёная шапка в стиле нашей 2D-иконки
            HStack(spacing: 8) {
                Text("Вещи для снеговика")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(HolidayPalette.paper)

                Spacer()

                Text("клик или перетащи")
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(HolidayPalette.paper.opacity(0.82))

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(HolidayPalette.ink)
                        .frame(width: 20, height: 20)
                        .background(HolidayPalette.paper)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(HolidayPalette.ink, lineWidth: 1.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(HolidayPalette.green)

            Rectangle()
                .fill(HolidayPalette.ink)
                .frame(height: 2)

            VStack(spacing: 10) {
                // Вкладки категорий
                HStack(spacing: 5) {
                    ForEach(PropTrayCategory.allCases) { cat in
                        let selected = state.activeCategory == cat
                        Button {
                            state.activeCategory = cat
                        } label: {
                            Text(cat.rawValue)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(selected ? HolidayPalette.red : HolidayPalette.paperRecessed)
                                .foregroundStyle(selected ? HolidayPalette.paper : HolidayPalette.ink)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(HolidayPalette.ink, lineWidth: selected ? 1.8 : 1.3)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Лоток с нарисованными 2D-предметами
                propGrid
                    .frame(maxHeight: .infinity)

                // Нижняя строка: размер, 3-й ком, рассыпать
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        paperActionButton("−", width: 28) { onScale(0.90) }
                        paperActionButton("+", width: 28) { onScale(1.10) }
                    }

                    if state.tierCount < 3 {
                        Button(action: onAddTier) {
                            Text("+ 3-й ком")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .frame(height: 26)
                                .background(HolidayPalette.green)
                                .foregroundStyle(HolidayPalette.paper)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(HolidayPalette.ink, lineWidth: 1.6)
                                )
                        }
                        .buttonStyle(.plain)
                    } else {
                        Spacer()
                    }

                    Button(action: onDestroy) {
                        Text("Рассыпать")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(HolidayPalette.paperRecessed)
                            .foregroundStyle(HolidayPalette.redDark)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(HolidayPalette.ink, lineWidth: 1.6)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
        }
        .background(HolidayPalette.paper)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(HolidayPalette.ink, lineWidth: 2.2)
        )
    }

    @ViewBuilder
    private var propGrid: some View {
        let items = currentProps
        let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: items.count > 6 ? 4 : 3)
        LazyVGrid(columns: columns, spacing: 7) {
            ForEach(items, id: \.self) { prop in
                PropTileView(
                    prop: prop,
                    isEquipped: isPropEquipped(prop),
                    onTap: { onEquipProp(prop) },
                    onDragChanged: { onDragPropChanged(prop) },
                    onDragEnded: { onDragPropEnded(prop) }
                )
            }
        }
    }

    private var currentProps: [SnowmanPropItem] {
        switch state.activeCategory {
        case .hats:
            return SnowmanHatStyle.allCases.map { .hat($0) }
        case .scarves:
            return SnowmanScarfStyle.allCases.map { .scarf($0) }
        case .face:
            return SnowmanFaceStyle.allCases.map { .face($0) } + SnowmanNoseStyle.allCases.map { .nose($0) }
        case .arms:
            return SnowmanArmStyle.allCases.map { .arms($0) }
        }
    }

    private func isPropEquipped(_ prop: SnowmanPropItem) -> Bool {
        switch prop {
        case .hat(let s): return state.decorations.hat == s
        case .scarf(let s): return state.decorations.scarf == s
        case .nose(let s): return state.decorations.nose == s
        case .face(let s): return state.decorations.face == s
        case .arms(let s): return state.decorations.arms == s
        }
    }

    private func paperActionButton(_ title: String, width: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .frame(width: width, height: 26)
                .background(HolidayPalette.paperRecessed)
                .foregroundStyle(HolidayPalette.ink)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(HolidayPalette.ink, lineWidth: 1.6)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PropTileView: View {
    let prop: SnowmanPropItem
    let isEquipped: Bool
    let onTap: () -> Void
    let onDragChanged: () -> Void
    let onDragEnded: () -> Void

    var body: some View {
        let img = Holiday2DArtwork.makePropImage(prop, size: NSSize(width: 56, height: 42))

        VStack(spacing: 2) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 34)

            Text(prop.title)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundStyle(HolidayPalette.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(isEquipped ? HolidayPalette.gold.opacity(0.42) : HolidayPalette.paperRecessed)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isEquipped ? HolidayPalette.ink : HolidayPalette.ink.opacity(0.45), lineWidth: isEquipped ? 2.0 : 1.3)
        )
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    if hypot(drag.translation.width, drag.translation.height) > 6 {
                        onDragChanged()
                    }
                }
                .onEnded { drag in
                    if hypot(drag.translation.width, drag.translation.height) <= 6 {
                        onTap()
                    } else {
                        onDragEnded()
                    }
                }
        )
    }
}
