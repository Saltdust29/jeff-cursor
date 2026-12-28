import AppKit
import Foundation

// Support headless preview & icon generation flags for visual QA and bundling
let args = CommandLine.arguments
if let idx = args.firstIndex(of: "--render-preview"), idx + 1 < args.count {
    let out = args[idx + 1]
    do {
        try PreviewExporter.renderPreviewSheet(to: out)
        print("Rendered preview sheet to \(out)")
        exit(0)
    } catch {
        fputs("Failed to render preview: \(error)\n", stderr)
        exit(1)
    }
}

if let idx = args.firstIndex(of: "--render-icon"), idx + 1 < args.count {
    let out = args[idx + 1]
    do {
        try PreviewExporter.renderAppIcon(to: out)
        print("Rendered app icon to \(out)")
        exit(0)
    } catch {
        fputs("Failed to render icon: \(error)\n", stderr)
        exit(1)
    }
}

// Launch native macOS menu bar app
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
