import AppKit
import SwiftUI

@main
struct MacSantaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = HolidaySettings()
    private var engine: SnowSimulationEngine?
    private var overlayController: OverlayWindowController?
    private var giftManager: GiftWindowManager?
    private var customizerManager: SnowmanCustomizerManager?

    private var statusItem: NSStatusItem?
    private let popover = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let simEngine = SnowSimulationEngine(settings: settings)
        let gifts = GiftWindowManager(settings: settings)
        let customizer = SnowmanCustomizerManager(engine: simEngine)
        let overlay = OverlayWindowController(engine: simEngine)

        simEngine.onGiftOpened = { [weak gifts] point in
            gifts?.spawnGiftPopup(near: point)
        }
        simEngine.onSnowmanSelectionChanged = { [weak customizer] snowman in
            customizer?.update(for: snowman)
        }

        overlay.shouldYieldMouseToTopWindow = { [weak self, weak gifts, weak customizer] globalPoint in
            if customizer?.isMouseOverPanel(globalPoint) == true {
                return true
            }
            if gifts?.isMouseOverAnyGiftWindow(globalPoint) == true {
                return true
            }
            if let popWin = self?.popover.contentViewController?.view.window,
               popWin.isVisible,
               popWin.frame.contains(globalPoint) {
                return true
            }
            return false
        }

        settings.onSummonSanta = { [weak simEngine] in
            simEngine?.summonSantaNow()
        }
        settings.onAddFreshSnow = { [weak simEngine] in
            simEngine?.addFreshSnowLayer()
        }
        settings.onResetSnowmen = { [weak simEngine] in
            simEngine?.clearSnowmenAndSnowballs()
        }
        settings.onCloseAllGifts = { [weak gifts] in
            gifts?.closeAllGifts()
        }
        settings.onSpawnTestGift = { [weak gifts, weak self] in
            self?.settings.giftsDeliveredCount += 1
            gifts?.spawnGiftPopup(near: nil)
        }

        self.engine = simEngine
        self.giftManager = gifts
        self.customizerManager = customizer
        self.overlayController = overlay

        setupMenuBarItem()
        overlay.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        customizerManager?.hide()
        giftManager?.closeAllGifts()
        overlayController?.stop()
    }

    private func setupMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            if let symbol = NSImage(systemSymbolName: "snowflake", accessibilityDescription: "MacSanta") {
                symbol.isTemplate = true
                button.image = symbol
                button.imagePosition = .imageLeading
            }
            button.title = " 🎅"
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        self.statusItem = item

        popover.behavior = .transient
        popover.animates = true
        popover.appearance = NSAppearance(named: .darkAqua)
        let hostingController = NSHostingController(rootView: MenuBarControlView(settings: settings))
        hostingController.sizingOptions = .preferredContentSize
        popover.contentViewController = hostingController
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
