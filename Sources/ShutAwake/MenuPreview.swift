import AppKit

/// Draws the real menu (the same items, strings and states the app builds) into PNGs without showing
/// anything on screen: no menu bar item, no window, no menu tracking. Used for README / PR images.
/// It is a drawing of the menu's contents in the system menu font, not a screen capture.
@MainActor
enum MenuPreview {
    static func render(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let c = StatusController(preview: true)
        c.fillForPreview()
        let lang = L.zh ? "zh" : "en"
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            guard let ap = NSAppearance(named: appearance) else { continue }
            let url = dir.appendingPathComponent("menu-agent-\(lang)-\(name).png")
            try draw(c.menu, appearance: ap).write(to: url)
            print(url.path)
        }
    }

    private enum Row {
        case item(String, checked: Bool, submenu: Bool, shortcut: String?)
        case info(String, NSFont, NSColor)
        case separator
    }

    private static func rows(_ menu: NSMenu) -> [Row] {
        menu.items.filter { !$0.isHidden }.map { it in
            if it.isSeparatorItem { return .separator }
            if let info = it as? InfoLine, let l = info.label { return .info(l.stringValue, l.font ?? .menuFont(ofSize: 0), l.textColor ?? .labelColor) }
            return .item(it.title, checked: it.state == .on, submenu: it.submenu != nil,
                         shortcut: it.keyEquivalent.isEmpty ? nil : "⌘" + it.keyEquivalent.uppercased())
        }
    }

    private static func draw(_ menu: NSMenu, appearance: NSAppearance) throws -> Data {
        let rs = rows(menu)
        let font = NSFont.menuFont(ofSize: 0)
        var width: CGFloat = 260
        var height: CGFloat = 10
        for r in rs {
            switch r {
            case .item(let t, _, _, _): width = max(width, (t as NSString).size(withAttributes: [.font: font]).width + 90); height += 22
            case .info(let t, let f, _): width = max(width, (t as NSString).size(withAttributes: [.font: f]).width + 48); height += 20
            case .separator: height += 11
            }
        }
        let size = NSSize(width: ceil(width), height: ceil(height))
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        appearance.performAsCurrentDrawingAppearance {
            let dark = appearance.name == .darkAqua
            let bg = NSBezierPath(roundedRect: NSRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
            (dark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.95, alpha: 1)).setFill()
            bg.fill()
            (dark ? NSColor(white: 0.32, alpha: 1) : NSColor(white: 0.78, alpha: 1)).setStroke()
            bg.stroke()
            var y = size.height - 5
            for r in rs {
                switch r {
                case .separator:
                    y -= 11
                    NSColor.separatorColor.setFill()
                    NSRect(x: 14, y: y + 5, width: size.width - 28, height: 1).fill()
                case .info(let t, let f, let color):
                    y -= 20
                    (t as NSString).draw(at: NSPoint(x: 24, y: y + (20 - f.capHeight) / 2 - 3), withAttributes: [.font: f, .foregroundColor: color])
                case .item(let t, let checked, let submenu, let shortcut):
                    y -= 22
                    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
                    let baseY = y + 4
                    if checked { ("✓" as NSString).draw(at: NSPoint(x: 8, y: baseY), withAttributes: attrs) }
                    (t as NSString).draw(at: NSPoint(x: 24, y: baseY), withAttributes: attrs)
                    let right = submenu ? "›" : (shortcut ?? "")
                    if !right.isEmpty {
                        let sa: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.secondaryLabelColor]
                        let w = (right as NSString).size(withAttributes: sa).width
                        (right as NSString).draw(at: NSPoint(x: size.width - 14 - w, y: baseY), withAttributes: sa)
                    }
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        return png
    }
}
