import AppKit

enum Palette {
    static let body = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)   // Clawd orange
    static let bodyShade = NSColor(srgbRed: 180 / 255, green: 92 / 255, blue: 66 / 255, alpha: 1)
    static let eye = NSColor(white: 0.08, alpha: 1)
    static let tired = NSColor(srgbRed: 160 / 255, green: 130 / 255, blue: 120 / 255, alpha: 1)
}

final class ClawdView: NSView {
    weak var clawd: Clawd?
    let P: CGFloat = 6     // one "pixel" of Clawd
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var headTop: CGFloat { bounds.height - 10 * P }
    var cloudBottom: CGFloat { headTop - 6.4 * P }

    // Only Clawd's body is clickable; the rest of the window lets clicks through.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let hit = NSRect(x: (bounds.width - 16 * P) / 2 - 4, y: headTop - 8, width: 16 * P + 8, height: 10 * P + 8)
        return hit.contains(local) ? self : nil
    }

    override func mouseDown(with e: NSEvent) { clawd?.mouseDown(e) }
    override func mouseDragged(with e: NSEvent) { clawd?.mouseDragged(e) }
    override func mouseUp(with e: NSEvent) { clawd?.mouseUp(e) }
    override func rightMouseDown(with e: NSEvent) {
        guard let menu = (NSApp.delegate as? AppDelegate)?.buildMenu() else { return }
        NSMenu.popUpContextMenu(menu, with: e, for: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = clawd else { return }
        NSGraphicsContext.current?.shouldAntialias = false
        render(c)
    }

    private func render(_ c: Clawd) {
        let W = bounds.width
        let t = c.t
        let act = c.act
        let sitting = [.sit, .sleep, .work, .eat].contains(act)
        let drop: CGFloat = sitting ? 1 : 0
        let ox = (W - 16 * P) / 2
        let oy = headTop

        func px(_ col: CGFloat, _ row: CGFloat, _ w: CGFloat = 1, _ h: CGFloat = 1, _ color: NSColor) {
            color.setFill()
            NSRect(x: ox + col * P, y: oy + row * P, width: w * P, height: h * P).fill(using: .sourceOver)
        }

        // ---------- world accessories behind Clawd ----------
        let weather = c.visibleWeather
        let temp = c.tempC ?? 15
        if weather == .rain || weather == .storm || weather == .snow {
            let dark = weather == .storm
            let cloud = dark ? NSColor(white: 0.45, alpha: 0.95) : NSColor(white: 0.93, alpha: 0.95)
            let drift = CGFloat(sin(t * 0.8)) * 0.5
            px(4 + drift, -8.4, 8, 1.4, cloud)
            px(5.5 + drift, -9.4, 3, 1.2, cloud)
            px(8.2 + drift, -9.8, 2.6, 1.6, cloud)
            px(3.2 + drift, -7.6, 9.8, 1.2, cloud)
            if t < c.lightningUntil {
                let y: NSColor = .systemYellow
                px(8, -6.4, 0.6, 1, y); px(7.5, -5.5, 0.6, 1, y); px(8, -4.6, 0.6, 1, y)
            }
        }
        if weather == .clear && !c.isNight && act != .sleep {
            let sun = NSColor.systemYellow
            let spin = Int(t * 2) % 2 == 0
            px(13, -6, 2, 2, sun)
            if spin { px(12.4, -6.6, 0.5, 0.5, sun); px(15.1, -6.6, 0.5, 0.5, sun); px(12.4, -3.9, 0.5, 0.5, sun); px(15.1, -3.9, 0.5, 0.5, sun) }
            else { px(13.75, -7, 0.5, 0.6, sun); px(13.75, -3.6, 0.5, 0.6, sun); px(11.9, -5.25, 0.6, 0.5, sun); px(15.5, -5.25, 0.6, 0.5, sun) }
        }

        // ---------- particles (weather behind body) ----------
        for p in c.particles where p.kind == .rain || p.kind == .snow {
            p.color.setFill()
            let limit = (weather == .rain || weather == .storm) ? oy - 3.2 * P : oy + drop * P
            guard p.p.y < limit else { continue }
            let r = p.kind == .rain ? NSRect(x: p.p.x, y: p.p.y, width: 1.5, height: 5) : NSRect(x: p.p.x, y: p.p.y, width: 3, height: 3)
            r.fill(using: .sourceOver)
        }

        // ---------- body ----------
        let e = c.energy
        var body = Palette.body
        if e < 0.35 { body = Palette.body.blended(withFraction: CGFloat((0.35 - e) / 0.35) * 0.55, of: Palette.tired) ?? body }
        let shade = body.blended(withFraction: 0.25, of: .black) ?? Palette.bodyShade

        // squash when tired: sag one half-pixel
        let sag: CGFloat = (e < 0.2 && !sitting) ? 0.5 : 0
        let breathe: CGFloat = act == .sleep ? (sin(t * 2) > 0 ? 0.25 : 0) : 0
        let d = drop + sag + breathe

        // Legs
        let legs: [CGFloat] = [3, 5, 10, 12]
        switch act {
        case .dragged:
            for (i, l) in legs.enumerated() {
                let swing: CGFloat = (Int(t * 6) + i) % 2 == 0 ? 0.25 : -0.25
                px(l + swing, 8, 1, 2.6, shade)
            }
        case .walk, .chase, .follow:
            let f = Int(t * (act == .walk ? 8 : 14)) % 2
            for (i, l) in legs.enumerated() { px(l, 8, 1, (i % 2 == f) ? 2 : 1.3, shade) }
        case .fall, .jump, .celebrate, .alert:
            if !c.grounded { for l in legs { px(l, 8, 1, 1.4, shade) } } else { for l in legs { px(l, 8, 1, 2, shade) } }
        case .dance:
            let f = Int(t * 6) % 2
            for (i, l) in legs.enumerated() { px(l + (f == 0 ? 0.3 : -0.3), 8, 1, i % 2 == f ? 2 : 1.5, shade) }
        default:
            if sitting { for l in legs { px(l, 9, 1, 1, shade) } } else { for l in legs { px(l, 8, 1, 2, shade) } }
        }

        // Torso
        px(2, d, 12, 8 - drop - sag + (sitting ? 1 : 0), body)

        // Arms
        let wave = act == .wave || act == .alert
        let cheer = act == .celebrate || act == .giggle || (act == .dance && Int(t * 3) % 2 == 0) || act == .dragged
        if cheer {
            px(0, 1.5 + d, 2, 2, body); px(14, 1.5 + d, 2, 2, body)
        } else if wave {
            px(0, 4 + d, 2, 2, body)
            px(14, (Int(t * 5) % 2 == 0 ? 1.5 : 2.5) + d, 2, 2, body)
        } else if act == .work {
            let k = Int(t * 9) % 2 == 0
            px(0, (k ? 4.4 : 4.9) + d, 2, 1.6, body); px(14, (k ? 4.9 : 4.4) + d, 2, 1.6, body)
        } else {
            px(0, 4 + d, 2, 2, body); px(14, 4 + d, 2, 2, body)
        }

        // Eyes
        let m = NSEvent.mouseLocation
        let me = CGPoint(x: c.pos.x, y: c.pos.y + 40)
        let lookX: CGFloat = (act == .walk || act == .follow) ? c.facing * 0.5 : (m.x - me.x > 60 ? 0.5 : m.x - me.x < -60 ? -0.5 : 0)
        let lookY: CGFloat = (act == .walk || act == .follow) ? 0 : (m.y - me.y > 80 ? -0.5 : m.y - me.y < -80 ? 0.25 : 0)
        for ex in [CGFloat(4), 11] {
            let x = ex + lookX
            let y = 2 + d + lookY
            switch act {
            case .sleep:
                px(ex - 0.25, 3.25 + d, 1.5, 0.5, Palette.eye)
            case .celebrate, .eat, .wave, .dance, .giggle:
                px(ex - 0.5, 2.5 + d, 2, 0.5, Palette.eye)
                px(ex - 0.5, 3 + d, 0.5, 0.75, Palette.eye)
                px(ex + 1, 3 + d, 0.5, 0.75, Palette.eye)
            case .dizzy:
                for (a, b) in [(-0.5, 2.0), (0.5, 2.0), (0.0, 2.5), (-0.5, 3.0), (0.5, 3.0)] {
                    px(ex + CGFloat(a), CGFloat(b) + d, 0.5, 0.5, Palette.eye)
                }
            case .alert, .dragged, .chase:
                px(x - 0.25, y - 0.25, 1.5, 2.5, Palette.eye)
                px(x, y, 0.5, 0.5, .white)
            case .yawn:
                px(ex - 0.25, 3 + d, 1.5, 0.5, Palette.eye)
            default:
                if t < c.blinkUntil {
                    px(x - 0.25, 3.25 + d, 1.5, 0.5, Palette.eye)
                } else if e < 0.35 {
                    px(x, y + 1, 1, 1, Palette.eye)        // droopy, half-closed
                    px(x - 0.25, y + 0.75, 1.5, 0.3, shade) // eyelid
                } else {
                    px(x, y, 1, 2, Palette.eye)
                }
            }
        }
        if act == .yawn {
            let open = CGFloat(min(1, sin(min(1, (c.actUntil - t) / 2) * .pi) * 1.4))
            px(7, 5 + d, 2, 0.4 + open * 1.4, Palette.eye)
        }
        if act == .eat {
            let chew = Int(t * 8) % 2 == 0
            px(7, 5.2 + d, 2, chew ? 0.6 : 1.2, Palette.eye)
        }
        if c.happiness > 0.85 || act == .eat {
            let blush = NSColor.systemPink.withAlphaComponent(0.55)
            px(2.6, 4 + d, 1, 0.5, blush); px(12.4, 4 + d, 1, 0.5, blush)
        }

        // ---------- worn accessories ----------
        if weather == .clear && !c.isNight && act != .sleep && ![.celebrate, .wave, .dance, .dizzy, .alert].contains(act) {
            let g = NSColor(white: 0.05, alpha: 1)
            px(3, 1.9 + d, 3, 1.5, g); px(10, 1.9 + d, 3, 1.5, g); px(6, 2.1 + d, 4, 0.4, g)
            px(3.3, 2.1 + d, 0.6, 0.4, NSColor(white: 1, alpha: 0.6)); px(10.3, 2.1 + d, 0.6, 0.4, NSColor(white: 1, alpha: 0.6))
        }
        if (temp <= 5 && c.showWeather) || weather == .snow {
            let hat = NSColor.systemIndigo, band = NSColor(white: 0.95, alpha: 1)
            px(3, -2 + d, 10, 1.2, hat); px(4, -2.8 + d, 8, 1, hat)
            px(2, -0.8 + d, 12, 0.8, band)
            px(7, -3.8 + d, 2, 1.1, band)
        }
        if weather == .rain || weather == .storm {
            let u1 = NSColor.systemBlue, u2 = NSColor.systemTeal
            px(4, -5.2, 8, 0.8, u1); px(2, -4.4, 12, 0.8, u1); px(1, -3.6, 14, 0.7, u2)
            px(5, -4.4, 1.5, 0.8, u2); px(9.5, -4.4, 1.5, 0.8, u2)
            px(15.2, -2.9, 0.4, 5.4 + d, NSColor.brown)
        }
        if act == .work {
            // laptop
            px(3.5, 3.6 + d, 9, 4.4, NSColor(white: 0.72, alpha: 1))
            px(3.8, 3.9 + d, 8.4, 3.8, NSColor(white: 0.62, alpha: 1))
            px(7.4, 5.2 + d, 1.2, 1.2, Palette.body.blended(withFraction: 0.3, of: .white) ?? .white)
            px(2.5, 8 + d, 11, 0.6, NSColor(white: 0.45, alpha: 1))
        }
        if act == .alert || c.alertMessage != nil {
            let bounce = CGFloat(sin(t * 10)) * 0.3
            let ex = NSColor.systemYellow
            px(7.1, -4.8 + bounce, 1.8, 3, NSColor.black); px(7.1, -1.5 + bounce, 1.8, 1.1, NSColor.black)
            px(7.35, -4.55 + bounce, 1.3, 2.5, ex); px(7.35, -1.3 + bounce, 1.3, 0.7, ex)
        }
        if c.hot && act != .sleep {
            let k = CGFloat((t * 0.8).truncatingRemainder(dividingBy: 1))
            px(14.3, 0.2 + k * 2 + d, 0.7, 1, NSColor(srgbRed: 0.55, green: 0.8, blue: 1, alpha: 1 - k))
        }
        if c.hungry && Int(t) % 4 < 2 {
            let red = NSColor.systemRed
            px(5.5, -2.6, 4.6, 0.25, .white); px(5.5, -1.2, 4.6, 0.25, .white)
            px(5.5, -2.6, 0.25, 1.6, .white); px(9.85, -2.6, 0.25, 1.6, .white); px(10.1, -2.1, 0.4, 0.6, .white)
            px(5.8, -2.3, 0.8, 1, red)
        }
        if act == .dizzy {
            for i in 0..<3 {
                let a = t * 5 + Double(i) * 2.1
                let sx = 8 + CGFloat(cos(a)) * 5, sy = -1.2 + CGFloat(sin(a)) * 0.8
                px(sx, sy, 0.6, 0.6, .systemYellow)
            }
        }
        if weather == .fog {
            for i in 0..<3 {
                let x = CGFloat((t * 6 + Double(i) * 30).truncatingRemainder(dividingBy: 40)) - 12
                px(x, CGFloat(i) * 2.6 + 0.5, 10, 0.8, NSColor(white: 1, alpha: 0.35))
            }
        }

        // ---------- foreground particles ----------
        for p in c.particles {
            let a = CGFloat(max(0, 1 - p.life / p.maxLife))
            switch p.kind {
            case .confetti:
                p.color.withAlphaComponent(a).setFill()
                NSRect(x: p.p.x, y: p.p.y, width: p.size, height: p.size).fill(using: .sourceOver)
            case .text:
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.boldSystemFont(ofSize: p.size),
                    .foregroundColor: p.color.withAlphaComponent(a),
                ]
                (p.text as NSString).draw(at: p.p, withAttributes: attrs)
            default: break
            }
        }

        // ---------- speech bubble ----------
        if let b = c.bubble {
            NSGraphicsContext.current?.shouldAntialias = true
            drawBubble(b.text, above: oy - (weather == .rain || weather == .storm || weather == .snow ? 10 * P : 4 * P))
        }
    }

    private func drawBubble(_ text: String, above bottomY: CGFloat) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor(white: 0.1, alpha: 1),
            .paragraphStyle: para,
        ]
        let s = NSAttributedString(string: text, attributes: attrs)
        let maxW = bounds.width - 24
        var r = s.boundingRect(with: NSSize(width: maxW, height: 200), options: [.usesLineFragmentOrigin, .usesFontLeading])
        r.size.width = ceil(min(maxW, r.width)) + 18
        r.size.height = ceil(r.height) + 12
        r.origin.x = (bounds.width - r.width) / 2
        r.origin.y = max(2, bottomY - r.height - 8)
        let path = NSBezierPath(roundedRect: r, xRadius: 10, yRadius: 10)
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: bounds.midX - 7, y: r.maxY - 1))
        tail.line(to: NSPoint(x: bounds.midX + 7, y: r.maxY - 1))
        tail.line(to: NSPoint(x: bounds.midX + 1, y: r.maxY + 7))
        tail.close()
        NSColor.white.setFill()
        path.fill(); tail.fill()
        Palette.body.setStroke()
        path.lineWidth = 2
        path.stroke()
        NSColor.white.setFill()
        NSRect(x: bounds.midX - 6, y: r.maxY - 2, width: 12, height: 2.5).fill()
        s.draw(with: r.insetBy(dx: 9, dy: 6), options: [.usesLineFragmentOrigin, .usesFontLeading])
    }
}
