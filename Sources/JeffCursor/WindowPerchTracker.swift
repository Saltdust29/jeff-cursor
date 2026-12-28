import AppKit
import CoreGraphics
import Foundation

/// Finds a cozy perch point along the top edge of the current frontmost application window
/// using zero-permission `CGWindowListCopyWindowInfo`.
enum WindowPerchTracker {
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
                  cgRect.width >= 260,
                  cgRect.height >= 160 else {
                continue
            }

            // Convert CG top-left coordinates to AppKit global bottom-left coordinates
            let topY = primaryHeight - cgRect.origin.y
            let minX = cgRect.origin.x + 85.0
            let maxX = cgRect.origin.x + cgRect.width - 85.0
            guard maxX > minX else { continue }

            let perchX = min(max(currentPos.x, minX), maxX)
            // Keep Jeff's paws sitting nicely on the top window edge without clipping past screen top
            let screenTop = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: perchX, y: topY - 20)) })?.visibleFrame.maxY ?? (primaryHeight - 28.0)
            let perchY = min(topY + 26.0, screenTop - 16.0)
            return CGPoint(x: perchX, y: perchY)
        }
        return nil
    }
}
