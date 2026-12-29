import AppKit
import CoreGraphics
import Foundation

/// Zero-permission `CGWindowListCopyWindowInfo` helper for:
/// 1. Finding a cozy window-top perch point (avoiding traffic-light buttons & full-width browser tab bars).
/// 2. Detecting fullscreen apps/videos so Jeff politely auto-hides while you watch movies or game.
enum WindowPerchTracker {

    /// Returns `true` when the active foreground application has a native/video fullscreen window covering a display.
    static func isFrontmostWindowFullscreen() -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              frontApp.bundleIdentifier != "com.apple.finder",
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        let pid = frontApp.processIdentifier
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return false }

        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict) else {
                continue
            }

            // Matches full screen dimensions (native macOS fullscreen space or borderless fullscreen video/game)
            for screen in screens {
                let sf = screen.frame
                if cgRect.width >= sf.width - 4.0 && cgRect.height >= sf.height - 4.0 {
                    return true
                }
            }
        }
        return false
    }

    static func perchPoint(near currentPos: CGPoint) -> CGPoint? {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? 900.0
        let pid = frontApp.processIdentifier

        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (info[kCGWindowLayer as String] as? Int ?? -1) == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict),
                  cgRect.width >= 280,
                  cgRect.height >= 160 else {
                continue
            }

            // Convert CG top-left coordinates to AppKit global bottom-left coordinates
            let topY = primaryHeight - cgRect.origin.y
            let midX = cgRect.origin.x + cgRect.width * 0.5
            let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: midX, y: topY - 20)) }) ?? NSScreen.main
            let screenVisMaxY = targetScreen?.visibleFrame.maxY ?? (primaryHeight - 28.0)
            let screenWidth = targetScreen?.frame.width ?? 1440.0

            // Skip maximized/full-width windows flush with the menu bar so Jeff never covers browser tabs!
            if topY >= screenVisMaxY - 6.0 && cgRect.width >= screenWidth * 0.85 {
                return nil
            }

            // Stay clear of top-left macOS traffic-light buttons (close/min/zoom)
            let minX = cgRect.origin.x + 128.0
            let maxX = cgRect.origin.x + cgRect.width - 85.0
            guard maxX > minX else { continue }

            let perchX = min(max(currentPos.x, minX), maxX)
            let perchY = min(topY + 26.0, screenVisMaxY - 16.0)
            return CGPoint(x: perchX, y: perchY)
        }
        return nil
    }
}
