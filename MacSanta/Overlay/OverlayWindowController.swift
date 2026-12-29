import AppKit
import Foundation

/// Прозрачное окно поверх главного экрана, не перехватывающее фокус у других приложений
final class HolidayOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class OverlayWindowController {
    let engine: SnowSimulationEngine
    private(set) var window: HolidayOverlayWindow?
    private(set) var canvasView: HolidayCanvasView?

    private var frameTimer: Timer?
    private var lastTickTimestamp: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var screenObserver: NSObjectProtocol?

    /// Проверка, не находится ли мышь над всплывающим окном подарка или поповером настроек
    var shouldYieldMouseToTopWindow: ((CGPoint) -> Bool)?

    init(engine: SnowSimulationEngine) {
        self.engine = engine
    }

    func start() {
        guard let mainScreen = NSScreen.screens.first ?? NSScreen.main else { return }
        engine.configure(for: mainScreen)

        let win = HolidayOverlayWindow(
            contentRect: mainScreen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = false
        win.level = .floating
        win.ignoresMouseEvents = true
        win.acceptsMouseMovedEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.isReleasedWhenClosed = false

        let view = HolidayCanvasView(frame: NSRect(origin: .zero, size: mainScreen.frame.size), engine: engine)
        view.autoresizingMask = [.width, .height]
        win.contentView = view

        self.window = win
        self.canvasView = view

        engine.onNeedsDisplay = { [weak view] in
            view?.needsDisplay = true
        }

        win.orderFrontRegardless()
        startAnimationLoop()
        observeScreenChanges()
    }

    func stop() {
        frameTimer?.invalidate()
        frameTimer = nil
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        window?.close()
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.realignToMainScreen()
            }
        }
    }

    func realignToMainScreen() {
        guard let screen = NSScreen.screens.first ?? NSScreen.main,
              let window
        else { return }
        window.setFrame(screen.frame, display: true)
        engine.sceneSize = screen.frame.size
        engine.dockGeometry = DockLocator.detect(for: screen)
    }

    private func startAnimationLoop() {
        lastTickTimestamp = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.frameTimer = timer
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = CGFloat(now - lastTickTimestamp)
        lastTickTimestamp = now

        let screen = NSScreen.screens.first ?? NSScreen.main
        updateMouseInteractivity()
        engine.step(dt: dt, currentScreen: screen)
    }

    private func updateMouseInteractivity() {
        guard let window else { return }
        let globalMouse = NSEvent.mouseLocation

        if shouldYieldMouseToTopWindow?(globalMouse) == true {
            if !window.ignoresMouseEvents {
                window.ignoresMouseEvents = true
            }
            engine.hoveredSnowdriftPoint = nil
            return
        }

        let localPoint = CGPoint(
            x: globalMouse.x - window.frame.minX,
            y: globalMouse.y - window.frame.minY
        )

        engine.handleMouseMoved(at: localPoint)
        let interactive = engine.isInteractivePoint(localPoint)

        if window.ignoresMouseEvents == interactive {
            window.ignoresMouseEvents = !interactive
            if interactive && engine.activeDragSnowballID == nil {
                NSCursor.openHand.set()
            } else if !interactive {
                NSCursor.arrow.set()
            }
        }
    }
}
