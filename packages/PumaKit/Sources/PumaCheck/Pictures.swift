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
        guard let view = window?.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
        hideScrollBlur(in: view)
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let image = NSImage(size: view.bounds.size, flipped: false) { area in
            if let behind {
                behind.setFill()
                area.fill()
            }
            return bitmap.draw(in: area, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        let whole = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))
        guard let png = whole?.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: folder.appendingPathComponent(name + ".png"))) != nil
    }

    /// macOS lays a blur over the edge of scrolling text. Drawn into a picture it wipes out what is under it.
    private func hideScrollBlur(in view: NSView) {
        for part in view.subviews { if part.className.hasSuffix("NSScrollPocket") { part.isHidden = true } else { hideScrollBlur(in: part) } }
    }
}
