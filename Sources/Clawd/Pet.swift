import AppKit

/// Bit: Clawd's own pet, a tiny Clawd that tags along behind him.
final class Pet: NSObject {
    enum Mode { case follow, sit, sleep, zoomies, dragged }

    static let W: CGFloat = 200, H: CGFloat = 130
    weak var clawd: Clawd?
    let window: PanelWindow
    let view: PetView

    var pos = CGPoint.zero
    var vel = CGVector.zero
    var grounded = false
    var facing: CGFloat = 1
    var mode: Mode = .follow
    var moving = false
    var t: Double = 0
    var zoomiesUntil: Double = 0
    var nextZoomies: Double = Double.random(in: 60...120)
    var separatedSince: Double?
    var lastHop: Double = 0
    var happyUntil: Double = 0
    var particles: [(text: String, p: CGPoint, v: CGVector, life: Double, color: NSColor)] = []
    var bubble: (text: String, until: Double)?
    var nextChat: Double = Double.random(in: 25...45)

    static let chatter = [
        "squeak! ✻", "hi hi hi", "i'm Bit! 🥹", "Clawd is my best friend", "*tiny boop*", "mrrp?",
        "i want fish 🐟", "my legs are so small", "is it snack time", "i'm helping!",
        "Fact: i was made in like 5 minutes", "big Clawd, small Bit ✻", "i can see my house from here",
    ]
    static let reactions: [String: [String]] = [
        "petted": ["squeak! ♥", "hehe ♥", "more pets pls 🥹", "♥♥♥"],
        "dragged": ["wheee!", "put me down!! 😆", "i'm flying!"],
        "zoomies": ["ZOOM ZOOM 🏃", "nyoooom", "can't stop!!"],
        "celebrate": ["yay Clawd!! 🎉", "yippee!", "woohoo!"],
        "fishGift": ["fishy!! 🐟", "for me?! 🥹", "nom nom nom"],
        "fishDrop": ["FISH!! 🐟", "ooh ooh fish!"],
        "golden": ["SHINY!! ✨", "so pretty ✨"],
        "clawdHurt": ["Clawd ok?? 🥺", "i'll kiss it better ♥", "nooo Clawd!"],
        "clawdDizzy": ["spinny… 🌀", "Clawd is wobbly"],
        "sleep": ["nini 💤", "sleepy too…"],
        "wake": ["morning!! ☀️", "i'm up i'm up"],
        "warp": ["found you! ✦", "wait for me!"],
        "alert": ["Clawd! Claude needs you!", "!!!"],
        "working": ["tap tap tap ⌨️", "Clawd is so smart"],
    ]

    // drag
    var mouseDownAt: CGPoint?
    var didDrag = false
    var grabOffset = CGPoint.zero
    var dragHistory: [(Double, CGPoint)] = []

    var enabled: Bool {
        get { !UserDefaults.standard.bool(forKey: "hidePet") }
        set { UserDefaults.standard.set(!newValue, forKey: "hidePet"); newValue ? show() : window.orderOut(nil) }
    }

    init(clawd: Clawd) {
        self.clawd = clawd
        window = PanelWindow(contentRect: NSRect(x: 0, y: 0, width: Self.W, height: Self.H),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        view = PetView(frame: NSRect(x: 0, y: 0, width: Self.W, height: Self.H))
        super.init()
        view.pet = self
        window.contentView = view
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    func say(_ text: String, _ secs: Double = 2.6) {
        guard enabled, window.isVisible else { return }
        bubble = (text, t + secs)
        nextChat = t + Double.random(in: 30...70)
    }

    /// React to something, usually (not always) and with a short delay so it reads like a reply.
    func react(_ event: String, chance: Double = 0.75, delay: Double = 0.7) {
        guard Double.random(in: 0...1) < chance, let line = Self.reactions[event]?.randomElement() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.say(line) }
    }

    func sayLater(_ text: String, after: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + after) { [weak self] in self?.say(text, 3) }
    }

    func show() {
        guard let c = clawd else { return }
        pos = CGPoint(x: c.pos.x - 70, y: c.pos.y + 150)
        vel = .zero
        grounded = false
        place()
        window.orderFrontRegardless()
        puff("✦", .systemYellow, 4)
    }

    func place() {
        window.setFrameOrigin(NSPoint(x: round(pos.x - Self.W / 2), y: round(pos.y)))
    }

    // MARK: tick

    func step(_ dt: Double) {
        guard enabled, window.isVisible, let c = clawd else { return }
        t += dt
        moving = false

        if mode != .dragged {
            if grounded { behave(dt, c) } else { fall(dt, c) }
        }

        for i in particles.indices {
            particles[i].life += dt
            particles[i].p.x += particles[i].v.dx * dt
            particles[i].p.y += particles[i].v.dy * dt
        }
        particles.removeAll { $0.life > 1.4 }
        if let b = bubble, t > b.until { bubble = nil }
        if c.chatty && bubble == nil && c.bubble == nil && t > nextChat && mode != .sleep && mode != .dragged {
            say(Self.chatter.randomElement()!)
        }
        place()
        view.needsDisplay = true
        if ProcessInfo.processInfo.environment["CLAWD_DEBUG"] != nil, Int(t * 0.5) != Int((t - dt) * 0.5) {
            NSLog("Bit at (%.0f,%.0f) grounded=%d · Clawd at (%.0f,%.0f) %@", pos.x, pos.y, grounded ? 1 : 0, c.pos.x, c.pos.y, c.act.rawValue)
        }
    }

    private func fall(_ dt: Double, _ c: Clawd) {
        let b = c.screenBounds
        vel.dy -= 1900 * dt
        let oldY = pos.y
        pos.x = min(max(pos.x + vel.dx * dt, b.minX), b.maxX)
        pos.y += vel.dy * dt
        vel.dx *= pow(0.5, dt)
        if vel.dy <= 0, let s = c.surfaces
            .filter({ pos.x >= $0.minX && pos.x <= $0.maxX && $0.y <= oldY + 0.5 && $0.y >= pos.y && !c.isOccluded($0, x: pos.x) })
            .max(by: { $0.y < $1.y }) {
            pos.y = s.y
            vel = .zero
            grounded = true
        }
        if pos.y < -2000 { warp(c) }
    }

    private func jump(_ vy: CGFloat, dx: CGFloat) {
        grounded = false
        vel = CGVector(dx: dx, dy: vy)
        lastHop = t
    }

    /// Pops Bit next to Clawd if they get hopelessly separated.
    private func warp(_ c: Clawd) {
        pos = CGPoint(x: c.pos.x - c.facing * 55, y: c.pos.y + 90)
        vel = .zero
        grounded = false
        separatedSince = nil
        puff("✦", .systemYellow, 4)
        react("warp", chance: 0.6, delay: 0.3)
    }

    private func behave(_ dt: Double, _ c: Clawd) {
        if let s = c.support(x: pos.x, y: pos.y) { pos.y = s.y } else { grounded = false; return }
        let b = c.screenBounds
        let dy = c.pos.y - pos.y          // > 0: Clawd is above Bit
        let sameLevel = abs(dy) < 20 && c.grounded

        // Mirror Clawd's mood
        if c.act == .sleep && mode != .sleep { react("sleep", chance: 0.4) }
        if c.act == .sleep { mode = .sleep; if Double.random(in: 0...1) < dt * 0.8 { puff("z", .white, 1) }; return }
        if mode == .sleep { mode = .follow; puff("!", .systemYellow, 1); react("wake", chance: 0.5) }
        if [.celebrate, .giggle, .dance].contains(c.act) || c.act == .dragged || t < happyUntil {
            if t - lastHop > 0.7 && Double.random(in: 0...1) < dt * 4 { jump(300, dx: 0) }
        }

        // Zoomies: run laps around Clawd now and then
        if t > nextZoomies && sameLevel && c.act != .work && c.act != .dragged {
            nextZoomies = t + Double.random(in: 70...150)
            zoomiesUntil = t + 4
            say(Self.reactions["zoomies"]!.randomElement()!, 2)
            if c.bubble == nil && Bool.random() { c.say(["Bit has the zoomies! 🐾", "Go Bit go! 🏃", "Someone's excited 😆"].randomElement()!, 2.5) }
        }
        if t < zoomiesUntil && sameLevel {
            mode = .zoomies
            if abs(pos.x - c.pos.x) > 110 { facing = pos.x < c.pos.x ? 1 : -1 }
            step(by: facing * 240 * dt, b)
            if Double.random(in: 0...1) < dt * 1.5 { jump(260, dx: facing * 150) }
            return
        }

        // Follow: trot behind Clawd
        let targetX = c.pos.x - c.facing * 62
        let dx = targetX - pos.x
        if dy > 20 && c.grounded {
            // Clawd is above: hop up if close and reachable, else walk under him
            if abs(c.pos.x - pos.x) < 80 && dy < 300 && t - lastHop > 0.6 {
                jump(min(1100, sqrt(2 * 1900 * (dy + 40))), dx: (c.pos.x - pos.x) * 1.5)
                return
            }
            facing = c.pos.x > pos.x ? 1 : -1
            step(by: facing * 170 * dt, b)
        } else if abs(dx) > 14 {
            facing = dx > 0 ? 1 : -1
            step(by: facing * min(200, abs(dx) * 3) * dt, b)
        } else {
            facing = c.pos.x > pos.x ? 1 : -1
            mode = (c.act == .sit || c.act == .work || c.act == .eat) ? .sit : .follow
        }

        // Too far apart for too long: magic pop
        if abs(dy) > 300 || abs(c.pos.x - pos.x) > 900 {
            if separatedSince == nil { separatedSince = t }
            if t - (separatedSince ?? t) > 5 { warp(c) }
        } else {
            separatedSince = nil
        }
    }

    private func step(by dx: CGFloat, _ b: (minX: CGFloat, maxX: CGFloat)) {
        if mode == .sit || mode == .sleep { mode = .follow }
        pos.x = min(max(pos.x + dx, b.minX), b.maxX)
        moving = true
    }

    func puff(_ s: String, _ color: NSColor, _ n: Int) {
        for _ in 0..<n {
            particles.append((s, CGPoint(x: Self.W / 2 + CGFloat.random(in: -14...14), y: Self.H - 36),
                              CGVector(dx: CGFloat.random(in: -15...15), dy: -CGFloat.random(in: 25...45)), 0, color))
        }
    }

    // MARK: interaction

    func mouseDown(_ e: NSEvent) {
        mouseDownAt = NSEvent.mouseLocation
        didDrag = false
    }

    func mouseDragged(_ e: NSEvent) {
        let m = NSEvent.mouseLocation
        if !didDrag, let d = mouseDownAt, hypot(m.x - d.x, m.y - d.y) > 4 {
            didDrag = true
            grabOffset = CGPoint(x: d.x - pos.x, y: d.y - pos.y)
            mode = .dragged
            grounded = false
            dragHistory = []
            say(Self.reactions["dragged"]!.randomElement()!, 2)
            if Bool.random() { clawd?.say(["Hey! Put Bit down! 😤", "Careful with Bit!", "Bit can fly?!"].randomElement()!, 2) }
        }
        if didDrag {
            pos = CGPoint(x: m.x - grabOffset.x, y: m.y - grabOffset.y)
            dragHistory.append((t, m))
            dragHistory.removeAll { t - $0.0 > 0.1 }
        }
    }

    func mouseUp(_ e: NSEvent) {
        defer { mouseDownAt = nil }
        if didDrag {
            if let f = dragHistory.first, let l = dragHistory.last, l.0 > f.0 {
                let dt = l.0 - f.0
                vel = CGVector(dx: max(-1200, min(1200, (l.1.x - f.1.x) / dt)), dy: max(-1200, min(1200, (l.1.y - f.1.y) / dt)))
            } else { vel = .zero }
            mode = .follow
            grounded = false
        } else {
            // pet Bit
            happyUntil = t + 1.5
            puff("♥", .systemPink, 3)
            if clawd?.muted == false { NSSound(named: "Tink")?.play() }
            say(Self.reactions["petted"]!.randomElement()!, 2)
            if Double.random(in: 0...1) < 0.35 {
                clawd?.say(["Bit likes you! ♥", "That's Bit, my pet 🥹", "Who's a good tiny Clawd? Bit is!"].randomElement()!, 2.5)
            }
        }
    }
}

final class PetView: NSView {
    weak var pet: Pet?
    private let pixelBubble = PixelBubble()
    let P: CGFloat = 3
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let r = NSRect(x: (bounds.width - 16 * P) / 2 - 3, y: bounds.height - 10 * P - 4, width: 16 * P + 6, height: 10 * P + 4)
        return r.contains(local) ? self : nil
    }

    override func mouseDown(with e: NSEvent) { pet?.mouseDown(e) }
    override func mouseDragged(with e: NSEvent) { pet?.mouseDragged(e) }
    override func mouseUp(with e: NSEvent) { pet?.mouseUp(e) }

    override func draw(_ dirtyRect: NSRect) {
        guard let p = pet else { return }
        NSGraphicsContext.current?.shouldAntialias = false
        let ox = (bounds.width - 16 * P) / 2
        let oy = bounds.height - 10 * P
        let body = NSColor(srgbRed: 236 / 255, green: 150 / 255, blue: 118 / 255, alpha: 1)
        let shade = body.blended(withFraction: 0.25, of: .black) ?? body
        let eye = NSColor(white: 0.08, alpha: 1)
        func px(_ c: CGFloat, _ r: CGFloat, _ w: CGFloat, _ h: CGFloat, _ col: NSColor) {
            col.setFill()
            NSRect(x: ox + c * P, y: oy + r * P, width: w * P, height: h * P).fill(using: .sourceOver)
        }
        let sitting = p.mode == .sit || p.mode == .sleep
        let d: CGFloat = sitting ? 1 : 0

        // legs
        let legs: [CGFloat] = [3, 5, 10, 12]
        if !p.grounded && p.mode != .dragged {
            for l in legs { px(l, 8, 1, 1.4, shade) }
        } else if p.mode == .dragged {
            for (i, l) in legs.enumerated() { px(l + ((Int(p.t * 6) + i) % 2 == 0 ? 0.3 : -0.3), 8, 1, 2.6, shade) }
        } else if p.moving {
            let f = Int(p.t * 14) % 2
            for (i, l) in legs.enumerated() { px(l, 8, 1, i % 2 == f ? 2 : 1.2, shade) }
        } else if sitting {
            for l in legs { px(l, 9, 1, 1, shade) }
        } else {
            for l in legs { px(l, 8, 1, 2, shade) }
        }
        // body + arms
        px(2, d, 12, 8 - d + (sitting ? 1 : 0), body)
        let cheer = p.mode == .dragged || p.t < p.happyUntil || (!p.grounded && p.mode != .dragged)
        px(0, (cheer ? 1.5 : 4) + d, 2, 2, body)
        px(14, (cheer ? 1.5 : 4) + d, 2, 2, body)
        // eyes: big and round for extra cuteness, looking where Bit is heading
        let look: CGFloat = p.facing * 0.5
        for ex in [CGFloat(4), 10.5] {
            if p.mode == .sleep {
                px(ex - 0.25, 3.5 + d, 2, 0.6, eye)
            } else if p.t < p.happyUntil {
                px(ex - 0.25, 2.5 + d, 2, 0.7, eye); px(ex - 0.25, 3.2 + d, 0.7, 0.7, eye); px(ex + 1.05, 3.2 + d, 0.7, 0.7, eye)
            } else {
                px(ex + look, 2 + d, 1.5, 2.3, eye)
                px(ex + look, 2 + d, 0.7, 0.7, .white)
            }
        }
        // blush
        px(2.6, 4.6 + d, 1, 0.6, NSColor.systemPink.withAlphaComponent(0.5))
        px(12.4, 4.6 + d, 1, 0.6, NSColor.systemPink.withAlphaComponent(0.5))

        if let b = p.bubble {
            pixelBubble.draw(b.text, in: bounds, above: oy - 4,
                             border: NSColor(srgbRed: 0.6, green: 0.27, blue: 0.18, alpha: 1))
        }

        for q in p.particles {
            let a = CGFloat(max(0, 1 - q.life / 1.4))
            if q.text == "♥" { PixelSprite.drawHeart(at: q.p, scale: 2, alpha: a); continue }
            (q.text as NSString).draw(at: q.p, withAttributes: [
                .font: NSFont.boldSystemFont(ofSize: 10), .foregroundColor: q.color.withAlphaComponent(a),
            ])
        }
    }
}
