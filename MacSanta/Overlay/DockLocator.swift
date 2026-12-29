import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

struct DockShelfGeometry: Equatable {
    /// Высота верхней кромки плашки Dock относительно низа экрана (в координатах AppKit, где y=0 внизу)
    var dockTopY: CGFloat
    /// Горизонтальный диапазон плашки Dock в координатах экрана
    var dockMinX: CGFloat
    var dockMaxX: CGFloat
    /// Есть ли видимый нижний Dock
    var hasBottomDock: Bool
}

enum DockLocator {
    static func detect(for screen: NSScreen) -> DockShelfGeometry {
        let frame = screen.frame
        let visible = screen.visibleFrame
        let bottomInset = max(0, visible.minY - frame.minY)

        guard bottomInset >= 16 else {
            return DockShelfGeometry(
                dockTopY: 0,
                dockMinX: 0,
                dockMaxX: frame.width,
                hasBottomDock: false
            )
        }

        // На macOS visibleFrame.minY включает небольшой воздушный зазор (~6-8 pt) над стеклянной плашкой Dock.
        // Смещаем базовую линию сугроба чуть ниже, чтобы снег лежал вплотную на верхней кромке Dock, а не парил над ней.
        let visualDockTopY = max(4, bottomInset - 7)

        // 1. Если у приложения уже есть права Accessibility (без запроса диалога), берём 100% точный frame плашки Dock
        if let axRect = detectDockRectViaAccessibility(screen: screen) {
            return axRect
        }

        // 2. Пробуем найти узкое окно плашки Dock через CGWindowListCopyWindowInfo
        if let cgRect = detectDockRectViaWindowList(screen: screen, bottomInset: bottomInset, visualDockTopY: visualDockTopY) {
            return cgRect
        }

        // 3. Вычисляем реальную ширину плашки Dock по настройкам com.apple.dock + запущенным приложениям и bottomInset
        let estimatedWidth = estimateDockPillWidth(screenWidth: frame.width, bottomInset: bottomInset)
        let center = frame.width * 0.5
        return DockShelfGeometry(
            dockTopY: visualDockTopY,
            dockMinX: max(12, center - estimatedWidth * 0.5),
            dockMaxX: min(frame.width - 12, center + estimatedWidth * 0.5),
            hasBottomDock: true
        )
    }

    private static func detectDockRectViaAccessibility(screen: NSScreen) -> DockShelfGeometry? {
        guard AXIsProcessTrusted() else { return nil }
        guard let dockApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return nil
        }

        let appElement = AXUIElementCreateApplication(dockApp.processIdentifier)
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement]
        else { return nil }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height

        for child in children {
            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            guard (roleRef as? String) == (kAXListRole as String) else { continue }

            var posRef: CFTypeRef?
            var sizeRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(child, kAXPositionAttribute as CFString, &posRef) == .success,
                  AXUIElementCopyAttributeValue(child, kAXSizeAttribute as CFString, &sizeRef) == .success,
                  let posVal = posRef, let sizeVal = sizeRef,
                  CFGetTypeID(posVal) == AXValueGetTypeID(),
                  CFGetTypeID(sizeVal) == AXValueGetTypeID()
            else { continue }

            var cgPos = CGPoint.zero
            var cgSize = CGSize.zero
            AXValueGetValue(posVal as! AXValue, .cgPoint, &cgPos)
            AXValueGetValue(sizeVal as! AXValue, .cgSize, &cgSize)

            guard cgSize.width >= 100 && cgSize.height >= 24 && cgSize.height < screen.frame.height * 0.35 else {
                continue
            }

            let localMinX = max(0, cgPos.x - screen.frame.minX)
            let localMaxX = min(screen.frame.width, cgPos.x + cgSize.width - screen.frame.minX)
            let appKitTopY = (primaryHeight - cgPos.y) - screen.frame.minY

            if localMaxX - localMinX >= 100 && appKitTopY >= 16 && appKitTopY <= screen.frame.height * 0.35 {
                return DockShelfGeometry(
                    dockTopY: max(4, appKitTopY - 2),
                    dockMinX: localMinX,
                    dockMaxX: localMaxX,
                    hasBottomDock: true
                )
            }
        }
        return nil
    }

    private static func detectDockRectViaWindowList(
        screen: NSScreen,
        bottomInset: CGFloat,
        visualDockTopY: CGFloat
    ) -> DockShelfGeometry? {
        let frame = screen.frame
        let primaryHeight = NSScreen.screens.first?.frame.height ?? frame.height
        let screenCGMaxY = primaryHeight - frame.minY

        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        var bestRect: CGRect?
        for entry in infoList {
            guard let owner = entry[kCGWindowOwnerName as String] as? String,
                  owner == "Dock",
                  let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict)
            else { continue }

            let isReasonableHeight = cgRect.height >= 28 && cgRect.height <= bottomInset + 40 && cgRect.height < frame.height * 0.35
            let isNearBottom = abs(cgRect.maxY - screenCGMaxY) <= 40
            let isWithinScreenX = cgRect.maxX > frame.minX && cgRect.minX < frame.maxX
            // Отсекаем системное окно Dock, растянутое на всю ширину экрана (у реальной плашки всегда есть отступы)
            let isDockPillWidth = cgRect.width >= 120 && cgRect.width < frame.width - 12

            if isReasonableHeight && isNearBottom && isWithinScreenX && isDockPillWidth {
                if let current = bestRect {
                    if cgRect.width > current.width {
                        bestRect = cgRect
                    }
                } else {
                    bestRect = cgRect
                }
            }
        }

        guard let dockCGRect = bestRect else { return nil }
        let localMinX = max(0, dockCGRect.minX - frame.minX)
        let localMaxX = min(frame.width, dockCGRect.maxX - frame.minX)
        guard localMaxX - localMinX >= 100 else { return nil }

        return DockShelfGeometry(
            dockTopY: visualDockTopY,
            dockMinX: localMinX,
            dockMaxX: localMaxX,
            hasBottomDock: true
        )
    }

    private static func estimateDockPillWidth(screenWidth: CGFloat, bottomInset: CGFloat) -> CGFloat {
        let dockDefaults = UserDefaults(suiteName: "com.apple.dock")

        let persistentApps = (dockDefaults?.array(forKey: "persistent-apps") as? [[String: Any]]) ?? []
        let persistentOthers = (dockDefaults?.array(forKey: "persistent-others") as? [[String: Any]]) ?? []
        let showRecents = (dockDefaults?.object(forKey: "show-recents") as? Bool) ?? true
        let recentApps = showRecents ? ((dockDefaults?.array(forKey: "recent-apps") as? [[String: Any]]) ?? []) : []

        // Собираем bundleIDs приложений, уже присутствующих в Dock, чтобы точно посчитать временные иконки запущенных программ
        var knownBundleIDs = Set<String>(["com.apple.finder"])
        for entry in persistentApps + recentApps {
            if let tileData = entry["tile-data"] as? [String: Any],
               let bundleID = tileData["bundle-identifier"] as? String {
                knownBundleIDs.insert(bundleID.lowercased())
            }
        }

        let extraRunningApps = NSWorkspace.shared.runningApplications.filter { app in
            guard app.activationPolicy == .regular else { return false }
            guard let bid = app.bundleIdentifier?.lowercased() else { return false }
            return !knownBundleIDs.contains(bid)
        }.count

        // Если com.apple.dock прочитался — считаем точное число иконок (Finder + закреплённые + открытые + недавние + папки + Корзина)
        let hasDockPrefs = !persistentApps.isEmpty || !persistentOthers.isEmpty
        if hasDockPrefs {
            let totalIcons = 1 + persistentApps.count + extraRunningApps + recentApps.count + persistentOthers.count + 1
            let dividersCount = (recentApps.isEmpty ? 0 : 1) + 1 // минимум 1 разделитель перед папками/Корзиной
            // На macOS шаг одной ячейки иконки линейно связан с высотой видимого отступа Dock (bottomInset)
            let cellPitch = max(34, bottomInset * 0.78 + 2.0)
            let dividerWidth: CGFloat = 20.0
            let horizontalPadding: CGFloat = 24.0
            let rawWidth = CGFloat(totalIcons) * cellPitch + CGFloat(dividersCount) * dividerWidth + horizontalPadding
            return max(200, min(screenWidth - 28, rawWidth))
        }

        // Запасной вариант, если настройки Dock недоступны
        return min(screenWidth - 48, max(screenWidth * 0.78, 960))
    }
}
