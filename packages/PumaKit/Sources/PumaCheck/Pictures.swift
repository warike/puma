#if os(macOS)
import AppKit

/// Pictures of windows that nobody sees, drawn by the windows themselves.
@MainActor struct Pictures {
    let folder: URL

    init(folder: URL) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    /// `behind`: what the window floats over. False: there was nothing to draw.
    func take(_ name: String, of window: NSWindow?, over behind: NSColor? = nil) -> Bool {
        guard let view = window?.contentView, let drawn = sharp(view.bounds.size), let whole = sharp(view.bounds.size) else { return false }
        hideScrollBlur(in: view)
        view.cacheDisplay(in: view.bounds, to: drawn)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: whole)
        if let behind {
            behind.setFill()
            view.bounds.fill()
        }
        drawn.draw(in: view.bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = whole.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: folder.appendingPathComponent(name + ".png"))) != nil
    }

    /// Two pixels for a point, also on a Mac without such a screen.
    private func sharp(_ size: CGSize) -> NSBitmapImageRep? {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        bitmap?.size = size
        return bitmap
    }

    /// macOS lays a blur over the edge of scrolling text. Drawn into a picture it wipes out what is under it.
    private func hideScrollBlur(in view: NSView) {
        for part in view.subviews { if part.className.hasSuffix("NSScrollPocket") { part.isHidden = true } else { hideScrollBlur(in: part) } }
    }
}
#endif
