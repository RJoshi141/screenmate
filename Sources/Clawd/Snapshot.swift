import AppKit

/// `Clawd --snapshot out.png` renders a contact sheet of poses (handy for checking the pixel art).
enum Snapshot {
    static func run(_ path: String) {
        let c = Clawd()
        c.grounded = true
        let poses: [(String, (Clawd) -> Void)] = [
            ("idle · sunny", { $0.act = .idle; $0.forcedWeather = .clear; $0.forcedEnergy = 0.9 }),
            ("hurt (too many pokes)", { $0.act = .idle; $0.injuredUntil = 1e9; $0.say("OW! Too much poking 🤕"); $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.9 }),
            ("rain + umbrella", { $0.act = .idle; $0.forcedWeather = .rain; $0.forcedEnergy = 0.8 }),
            ("snow + beanie", { $0.act = .sit; $0.forcedWeather = .snow; $0.forcedTemp = -3; $0.forcedEnergy = 0.7 }),
            ("tired tokens", { $0.act = .idle; $0.forcedWeather = .fog; $0.forcedEnergy = 0.15 }),
            ("sleeping", { $0.act = .sleep; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.05 }),
            ("working", { $0.act = .work; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8 }),
            ("celebrate", { $0.act = .celebrate; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8; $0.confetti(30); $0.say("Claude's done! ✨") }),
            ("needs you!", { $0.act = .alert; $0.alertMessage = "x"; $0.forcedWeather = .storm; $0.lightningUntil = 99; $0.forcedEnergy = 0.8 }),
            ("giggle", { $0.act = .giggle; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.9; $0.hearts(3); $0.say("Hehe stop it! 😆") }),
            ("fishing · bite!", { $0.act = .fish; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8; $0.fishing.phase = .bite; $0.fishing.phaseStart = 0.9 }),
            ("golden catch!", { $0.act = .fish; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8; $0.fishing.phase = .show; $0.fishing.caught = .golden; $0.say("✨ LEGENDARY GOLDEN FISH! ✨") }),
            ("caught a bug", { $0.act = .fish; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8; $0.fishing.phase = .show; $0.fishing.caught = .bug; $0.say("Caught a bug! Better tell Claude 🐛") }),
            ("dizzy", { $0.act = .dizzy; $0.forcedWeather = .cloudy; $0.forcedEnergy = 0.8 }),
        ]
        let W = Clawd.W, H = Clawd.H, cols = 5
        let sheet = NSImage(size: NSSize(width: W * CGFloat(cols), height: (H + 20) * CGFloat((poses.count + cols - 1) / cols)))
        sheet.lockFocus()
        NSColor(white: 0.22, alpha: 1).setFill()
        NSRect(origin: .zero, size: sheet.size).fill()
        for (i, (name, setup)) in poses.enumerated() {
            c.particles = []; c.bubble = nil; c.alertMessage = nil; c.forcedTemp = nil; c.lightningUntil = 0; c.t = 1.0; c.weatherShowUntil = 1e9; c.injuredUntil = 0
            setup(c)
            for _ in 0..<12 { c.t += 0.05; c.updateParticles(0.05) }
            c.t = 1.0
            let rep = c.view.bitmapImageRepForCachingDisplay(in: c.view.bounds)!
            c.view.cacheDisplay(in: c.view.bounds, to: rep)
            let img = NSImage(size: c.view.bounds.size); img.addRepresentation(rep)
            let x = CGFloat(i % cols) * W, y = sheet.size.height - CGFloat(i / cols + 1) * (H + 20)
            img.draw(in: NSRect(x: x, y: y + 20, width: W, height: H))
            (name as NSString).draw(at: NSPoint(x: x + 10, y: y + 3), withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12)])
        }
        let fv = c.fishWindow.fishView
        for (i, f) in [(0, 1.0), (1, -1.0)].enumerated() {
            fv.facing = CGFloat(f.1); fv.frame2 = i == 1
            let r = fv.bitmapImageRepForCachingDisplay(in: fv.bounds)!
            fv.cacheDisplay(in: fv.bounds, to: r)
            let img = NSImage(size: fv.bounds.size); img.addRepresentation(r)
            img.draw(in: NSRect(x: W * 3 + CGFloat(i) * 120, y: 60, width: 84, height: 56))
        }
        ("fish snack 🐟" as NSString).draw(at: NSPoint(x: W * 3, y: 30), withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12)])
        let pet = c.bit
        pet.grounded = true
        for (i, m) in [(Pet.Mode.follow, 0.0), (Pet.Mode.sleep, 0.0), (Pet.Mode.follow, 9.0)].enumerated() {
            pet.mode = m.0; pet.happyUntil = m.1; pet.t = 1
            let pr = pet.view.bitmapImageRepForCachingDisplay(in: pet.view.bounds)!
            pet.view.cacheDisplay(in: pet.view.bounds, to: pr)
            let img = NSImage(size: pet.view.bounds.size); img.addRepresentation(pr)
            img.draw(in: NSRect(x: W * 4 + CGFloat(i) * 80, y: 50, width: 70, height: 70))
        }
        ("Bit: normal · sleep · happy" as NSString).draw(at: NSPoint(x: W * 4, y: 30), withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12)])
        sheet.unlockFocus()
        let data = NSBitmapImageRep(data: sheet.tiffRepresentation!)!.representation(using: .png, properties: [:])!
        try? data.write(to: URL(fileURLWithPath: path))
    }
}
