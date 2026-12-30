import AppKit
import ShutAwakeCore

/// Menu bar looks. No text; every item is at most 38 pt wide including the menu bar's own padding
/// (Accessibility reports 2 pt more, so ≤ 40 pt there).
/// Two rules: **orange capsule = ShutAwake (lid) is ON**, **a display with a sun = Keep screen on is ON**.
///  all off      — outline moon-zzz (template: follows the light/dark menu bar)
///  lid only     — orange capsule with a white sun (not a template, stays orange on light and dark bars;
///                 white on #C2410C ≈ 5:1 contrast)
///  screen only  — outline display with a sun on it (template)
///  both         — orange capsule with the white display
///  unknown      — outline warning triangle (pmset can't be read); with Keep screen on, triangle + display
enum Icons {
    static let onColor = NSColor(srgbRed: 0xC2 / 255.0, green: 0x41 / 255.0, blue: 0x0C / 255.0, alpha: 1)

    /// The menu bar adds 8 pt on each side of the image; above this the item gets a fixed, tighter length.
    static let maxItemWidth: CGFloat = 38
    static let barPadding: CGFloat = 16

    static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight = .regular) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
    }

    static func image(for look: MenuBarLook) -> NSImage {
        let img: NSImage
        switch look {
        case .allOff: img = template(symbol("moon.zzz", pointSize: 15) ?? NSImage())
        case .lidOnly: img = capsule { tinted(symbol("sun.max.fill", pointSize: 11, weight: .bold), .white) }
        case .screenOnly: img = template(litDisplay(height: 15, color: .black))
        case .both: img = capsule { litDisplay(height: 12.5, color: .white) }
        case .unknown: img = template(symbol("exclamationmark.triangle", pointSize: 14) ?? NSImage())
        case .unknownScreenOn:
            img = template(row([symbol("exclamationmark.triangle", pointSize: 12) ?? NSImage(),
                                litDisplay(height: 13, color: .black)], gap: 2))
        }
        img.accessibilityDescription = nil   // the button's own label describes it
        return img
    }

    /// The status item length for an image: the menu bar's natural padding when it fits in 38 pt,
    /// otherwise exactly 38 pt (less padding) so the item never gets wider.
    static func itemLength(for img: NSImage) -> CGFloat {
        img.size.width + barPadding <= maxItemWidth ? NSStatusItem.variableLength : maxItemWidth
    }

    /// Width the item takes in the menu bar (for checks and the README).
    static func itemWidth(for img: NSImage) -> CGFloat {
        min(img.size.width + barPadding, maxItemWidth)
    }

    // MARK: Drawing

    private static func template(_ img: NSImage) -> NSImage {
        img.isTemplate = true
        return img
    }

    private static func tinted(_ img: NSImage?, _ color: NSColor) -> NSImage {
        guard let img else { return NSImage() }
        return NSImage(size: img.size, flipped: false) { r in
            img.draw(in: r)
            color.set()
            r.fill(using: .sourceAtop)
            return true
        }
    }

    /// A 24 × 18 orange capsule with one white glyph centred on it.
    private static func capsule(_ glyph: () -> NSImage) -> NSImage {
        let g = glyph()
        let size = NSSize(width: 24, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            onColor.setFill()
            NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2).fill()
            let gs = g.size
            g.draw(in: NSRect(x: ((rect.width - gs.width) / 2).rounded(), y: (rect.height - gs.height) / 2,
                              width: gs.width, height: gs.height))
            return true
        }
        img.isTemplate = false
        return img
    }

    private static func row(_ parts: [NSImage], gap: CGFloat) -> NSImage {
        let w = parts.reduce(0) { $0 + $1.size.width } + gap * CGFloat(max(0, parts.count - 1))
        let h = parts.map(\.size.height).max() ?? 0
        return NSImage(size: NSSize(width: ceil(w), height: ceil(h)), flipped: false) { _ in
            var x: CGFloat = 0
            for p in parts {
                p.draw(in: NSRect(x: x, y: (h - p.size.height) / 2, width: p.size.width, height: p.size.height))
                x += p.size.width + gap
            }
            return true
        }
    }

    /// A monitor outline with a small sun on its screen: "the screen stays lit".
    static func litDisplay(height h: CGFloat, color: NSColor) -> NSImage {
        let w = (h * 1.25).rounded()
        let lw = max(1.25, h * 0.09)
        return NSImage(size: NSSize(width: w, height: h), flipped: false) { _ in
            color.set()
            let standH = h * 0.22
            let screen = NSRect(x: lw / 2, y: standH + lw / 2, width: w - lw, height: h - standH - lw)
            let frame = NSBezierPath(roundedRect: screen, xRadius: h * 0.12, yRadius: h * 0.12)
            frame.lineWidth = lw
            frame.stroke()
            let neckW = w * 0.16
            NSRect(x: (w - neckW) / 2, y: standH * 0.35, width: neckW, height: standH * 0.65).fill()
            NSBezierPath(roundedRect: NSRect(x: w * 0.28, y: 0, width: w * 0.44, height: max(1.2, standH * 0.4)),
                         xRadius: 0.6, yRadius: 0.6).fill()
            let c = NSPoint(x: screen.midX, y: screen.midY)
            let r = min(screen.width, screen.height) * 0.15
            NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)).fill()
            let rays = NSBezierPath()
            rays.lineWidth = max(1, lw * 0.8)
            rays.lineCapStyle = .round
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4
                rays.move(to: NSPoint(x: c.x + cos(a) * r * 1.75, y: c.y + sin(a) * r * 1.75))
                rays.line(to: NSPoint(x: c.x + cos(a) * r * 2.4, y: c.y + sin(a) * r * 2.4))
            }
            rays.stroke()
            return true
        }
    }

    // MARK: Previews (README)

    /// `ShutAwake --render-preview <dir>`:
    ///  - menubar-<look>-<light|dark>.png  one fake menu bar strip per look
    ///  - menubar-states.png               every look on a light and a dark bar, with captions (UI language)
    /// Also prints each look's width in the menu bar.
    @MainActor
    static func renderPreviews(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for look in MenuBarLook.allCases {
            let img = image(for: look)
            print("\(look): image \(Int(img.size.width))×\(Int(img.size.height)) pt, menu bar item \(Int(itemWidth(for: img))) pt")
            for (name, appearanceName, bg) in bars {
                var png: Data?
                NSAppearance(named: appearanceName)!.performAsCurrentDrawingAppearance {
                    png = strip(look: look, background: bg)
                }
                try png?.write(to: dir.appendingPathComponent("menubar-\(look)-\(name).png"))
            }
        }
        try legend()?.write(to: dir.appendingPathComponent("menubar-states.png"))
    }

    private static let bars: [(String, NSAppearance.Name, NSColor)] = [
        ("light", .aqua, NSColor(white: 0.93, alpha: 1)),
        ("dark", .darkAqua, NSColor(white: 0.13, alpha: 1)),
    ]

    private static func bitmap(width w: CGFloat, height h: CGFloat, draw: () -> Void) -> Data? {
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: w, height: h)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    /// Draws the item as the menu bar would: templates in the bar's label colour, centred in its item width.
    private static func drawItem(_ look: MenuBarLook, centerX: CGFloat, centerY: CGFloat, label: NSColor) {
        let img = image(for: look)
        var drawn = img
        if img.isTemplate { drawn = tinted(img, label) }
        let s = img.size
        drawn.draw(in: NSRect(x: (centerX - s.width / 2).rounded(), y: centerY - s.height / 2, width: s.width, height: s.height))
    }

    /// A fake 24 pt menu bar strip with the item next to a clock-like label.
    private static func strip(look: MenuBarLook, background: NSColor) -> Data? {
        let w: CGFloat = 160, h: CGFloat = 24
        return bitmap(width: w, height: h) {
            background.setFill()
            NSRect(x: 0, y: 0, width: w, height: h).fill()
            let label = NSColor.labelColor
            drawItem(look, centerX: 8 + itemWidth(for: image(for: look)) / 2, centerY: h / 2, label: label)
            let clock = "Sat 11:30" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: label]
            let cs = clock.size(withAttributes: attrs)
            clock.draw(at: NSPoint(x: w - cs.width - 10, y: (h - cs.height) / 2), withAttributes: attrs)
        }
    }

    /// Every look on a light and a dark menu bar, captioned in the UI language.
    @MainActor
    private static func legend() -> Data? {
        let looks: [MenuBarLook] = [.allOff, .lidOnly, .screenOnly, .both, .unknown]
        let col: CGFloat = 112, barH: CGFloat = 24, capH: CGFloat = 34
        let w = col * CGFloat(looks.count), h = (barH + 4) * 2 + capH + 6
        return bitmap(width: w, height: h) {
            NSColor.white.setFill()
            NSRect(x: 0, y: 0, width: w, height: h).fill()
            for (row, bar) in bars.enumerated() {
                let y = h - CGFloat(row + 1) * (barH + 4)
                NSAppearance(named: bar.1)!.performAsCurrentDrawingAppearance {
                    bar.2.setFill()
                    NSRect(x: 0, y: y, width: w, height: barH).fill()
                    for (i, look) in looks.enumerated() {
                        drawItem(look, centerX: col * (CGFloat(i) + 0.5), centerY: y + barH / 2, label: .labelColor)
                    }
                }
            }
            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.black,
                                                        .paragraphStyle: para]
            for (i, look) in looks.enumerated() {
                let r = NSRect(x: col * CGFloat(i) + 2, y: 2, width: col - 4, height: capH)
                (L.lookCaption(look) as NSString).draw(in: r, withAttributes: attrs)
            }
        }
    }

    /// App icon (for Finder / Login Items): orange rounded square with a white sun.
    @MainActor
    static func writeIconset(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let px = base * scale
                guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
                let s = CGFloat(px)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                let inset = s * 0.1
                let rect = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
                onColor.setFill()
                NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225).fill()
                if let sun = symbol("sun.max.fill", pointSize: s * 0.45, weight: .bold) {
                    let ss = sun.size
                    tinted(sun, .white).draw(in: NSRect(x: (s - ss.width) / 2, y: (s - ss.height) / 2, width: ss.width, height: ss.height))
                }
                NSGraphicsContext.restoreGraphicsState()
                let suffix = scale == 2 ? "@2x" : ""
                try rep.representation(using: .png, properties: [:])?
                    .write(to: dir.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
            }
        }
    }
}
