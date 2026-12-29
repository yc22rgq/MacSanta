import AppKit
import SwiftUI

/// Плавающее окно-подарок в стиле Desktop Goose (не крадёт фокус клавиатуры при появлении, свободно перетаскивается мышкой)
final class GiftFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class GiftWindowManager {
    let settings: HolidaySettings
    private var openWindows: [GiftFloatingPanel] = []

    init(settings: HolidaySettings) {
        self.settings = settings
    }

    func isMouseOverAnyGiftWindow(_ screenPoint: CGPoint) -> Bool {
        openWindows.contains { $0.isVisible && $0.frame.insetBy(dx: -4, dy: -4).contains(screenPoint) }
    }

    func closeAllGifts() {
        let windows = openWindows
        openWindows.removeAll()
        for w in windows {
            w.close()
        }
    }

    func spawnGiftPopup(near landingPoint: CGPoint? = nil) {
        // Ограничиваем максимальное число открытых подарков, чтобы экран оставался аккуратным
        while openWindows.count >= max(1, settings.maxOpenGifts) {
            let oldest = openWindows.removeFirst()
            oldest.close()
        }

        let payload = GiftContentCatalog.randomGift()
        let panelSize: NSSize = {
            switch payload {
            case .textNote:
                return NSSize(width: 342, height: 248)
            case .pictureCard(_, _, let image):
                // Подбираем высоту карточки точно под пропорции картинки + заголовок и подпись
                let contentWidth: CGFloat = 320
                let aspect = image.size.width > 1 ? (image.size.height / image.size.width) : (220.0 / 320.0)
                let clampedImageHeight = max(140, min(260, contentWidth * aspect))
                return NSSize(width: contentWidth + 24, height: clampedImageHeight + 88)
            }
        }()

        let screen = NSScreen.screens.first ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 80, width: 1440, height: 820)

        let targetOrigin: CGPoint = {
            if let pt = landingPoint {
                let globalX = (screen?.frame.minX ?? 0) + pt.x - panelSize.width * 0.5 + CGFloat.random(in: -50...50)
                let globalY = (screen?.frame.minY ?? 0) + pt.y + CGFloat.random(in: 30...190)
                return CGPoint(
                    x: max(visible.minX + 16, min(visible.maxX - panelSize.width - 16, globalX)),
                    y: max(visible.minY + 24, min(visible.maxY - panelSize.height - 24, globalY))
                )
            } else {
                return CGPoint(
                    x: CGFloat.random(in: (visible.minX + 40)...max(visible.minX + 50, visible.maxX - panelSize.width - 40)),
                    y: CGFloat.random(in: (visible.minY + 60)...max(visible.minY + 70, visible.maxY - panelSize.height - 50))
                )
            }
        }()

        let panel = GiftFloatingPanel(
            contentRect: NSRect(origin: targetOrigin, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false

        let cardView = GiftPopupCardView(
            payload: payload,
            onClose: { [weak self, weak panel] in
                guard let panel else { return }
                self?.dismiss(panel)
            }
        )

        panel.contentView = NSHostingView(rootView: cardView)
        openWindows.append(panel)

        panel.alphaValue = 0.0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.24
            panel.animator().alphaValue = 1.0
        }
    }

    private func dismiss(_ panel: GiftFloatingPanel) {
        openWindows.removeAll { $0 === panel }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            panel.animator().alphaValue = 0.0
        } completionHandler: {
            Task { @MainActor in
                panel.close()
            }
        }
    }
}

// MARK: - SwiftUI оформление карточек подарков (чистый минималистичный стиль Desktop Goose)

struct GiftPopupCardView: View {
    let payload: HolidayGiftPayload
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            titleBar

            switch payload {
            case .textNote(_, let badge, let bodyText):
                textNoteContent(badge: badge, bodyText: bodyText)
            case .pictureCard(_, let caption, let image):
                pictureCardContent(caption: caption, image: image)
            }
        }
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(borderTint, lineWidth: 1.2)
        )
    }

    private var isTextNote: Bool {
        if case .textNote = payload { return true }
        return false
    }

    private var filenameTitle: String {
        switch payload {
        case .textNote(let filename, _, _):
            return "📝 \(filename)"
        case .pictureCard(let filename, _, _):
            return "🖼️ \(filename)"
        }
    }

    private var cardBackground: Color {
        isTextNote
            ? Color(nsColor: NSColor(calibratedRed: 0.99, green: 0.97, blue: 0.90, alpha: 0.98))
            : Color(nsColor: NSColor(calibratedRed: 0.12, green: 0.15, blue: 0.22, alpha: 0.98))
    }

    private var borderTint: Color {
        isTextNote
            ? Color(red: 0.84, green: 0.72, blue: 0.45)
            : Color.white.opacity(0.20)
    }

    private var titleBar: some View {
        HStack(spacing: 7) {
            Button(action: onClose) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.95, green: 0.30, blue: 0.28))
                        .frame(width: 12.5, height: 12.5)
                    Image(systemName: "xmark")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .buttonStyle(.plain)
            .help("Закрыть")

            Circle()
                .fill(Color(red: 0.96, green: 0.76, blue: 0.22))
                .frame(width: 11, height: 11)
            Circle()
                .fill(Color(red: 0.22, green: 0.78, blue: 0.42))
                .frame(width: 11, height: 11)

            Text(filenameTitle)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(isTextNote ? Color.black.opacity(0.80) : Color.white.opacity(0.92))
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            isTextNote
                ? Color(red: 0.94, green: 0.89, blue: 0.76)
                : Color.white.opacity(0.07)
        )
    }

    private func textNoteContent(badge: String, bodyText: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(badge)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 0.68, green: 0.16, blue: 0.18))

            ScrollView {
                Text(bodyText)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.black.opacity(0.86))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .padding(12)
    }

    private func pictureCardContent(caption: String, image: NSImage) -> some View {
        let ratio = image.size.height > 1 ? (image.size.width / image.size.height) : (320.0 / 220.0)

        return VStack(spacing: 10) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(ratio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )

            Text(caption)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .padding(12)
    }
}
