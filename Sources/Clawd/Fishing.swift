import AppKit

/// 🎣 Clawd's fishing mini-game. He sets up a tiny pond, casts, waits for a bite;
/// click him while the bobber dips to reel in a better catch.
final class Fishing {
    enum Phase { case cast, wait, bite, reel, show }
    enum Catch: String, CaseIterable { case fish, golden, bug, boot }

    var phase: Phase = .cast
    var phaseStart: Double = 0
    var phaseUntil: Double = 0
    var caught: Catch = .fish
    var helped = false
    var lastTrip: Double = -1000

    let defaults = UserDefaults.standard
    func count(_ c: Catch) -> Int { defaults.integer(forKey: "caught.\(c.rawValue)") }
    func record(_ c: Catch) { defaults.set(count(c) + 1, forKey: "caught.\(c.rawValue)") }
    var log: String { "🐟 \(count(.fish))  ✨ \(count(.golden))  🐛 \(count(.bug))  👢 \(count(.boot))" }

    static let art: [Catch: [String]] = [
        .boot: ["...###..", "...###..", "...###..", "...#####", ".#######", "########"],
        .bug: [".#...#.", "..###..", ".#####.", "#######", ".#####.", "#.#.#.#"],
    ]
}

extension Clawd {
    func startFishing() {
        guard grounded, act != .dragged else { return }
        facing = 1
        fishing.lastTrip = t
        setAct(.fish, 60)
        fishing.helped = false
        setFishPhase(.cast, 0.8)
        say(["Gone fishin' 🎣", "Let's catch dinner 🎣", "Shh… the fish are listening 🤫"].randomElement()!, 2.5)
    }

    func setFishPhase(_ p: Fishing.Phase, _ dur: Double) {
        if ProcessInfo.processInfo.environment["CLAWD_DEBUG"] != nil { NSLog("Clawd: fishing phase %@", String(describing: p)) }
        fishing.phase = p
        fishing.phaseStart = t
        fishing.phaseUntil = t + dur
    }

    /// Called every frame while act == .fish.
    func fishTick() {
        actUntil = t + 5   // fishing ends on its own schedule
        guard t >= fishing.phaseUntil else {
            if fishing.phase == .bite, Int((t - fishing.phaseStart) * 8) % 4 == 0, Double.random(in: 0...1) < 0.05 { play("Tink") }
            return
        }
        switch fishing.phase {
        case .cast:
            let rainy = [.rain, .storm, .cloudy].contains(weatherKind)
            setFishPhase(.wait, Double.random(in: rainy ? 3...6 : 5...11))
        case .wait:
            setFishPhase(.bite, 1.6)
            play("Tink")
        case .bite:
            // nobody clicked: Clawd tries on his own, sometimes it gets away
            if Double.random(in: 0...1) < 0.35 {
                say(["It got away! 😤", "Nooo, so close!", "Next time, fishy… 👀"].randomElement()!, 2.5)
                setFishPhase(.wait, Double.random(in: 4...8))
            } else {
                reel()
            }
        case .reel:
            setFishPhase(.show, 2.4)
            landCatch()
        case .show:
            finishCatch()
        }
    }

    /// Click during a bite = perfect reel.
    func clickWhileFishing() -> Bool {
        guard act == .fish else { return false }
        if fishing.phase == .bite {
            fishing.helped = true
            reel()
            say("Teamwork! Reeling in… 🎣", 1.5)
        } else if fishing.phase == .wait || fishing.phase == .cast {
            say(["Shh! You'll scare the fish 🤫", "Wait for the bite… 👀", "Patience, friend 🎣"].randomElement()!, 1.8)
        }
        return true
    }

    private func reel() {
        let r = Double.random(in: 0...1)
        let golden = fishing.helped ? 0.15 : 0.05
        fishing.caught = r < golden ? .golden : r < golden + 0.15 ? .bug : r < golden + 0.25 ? .boot : .fish
        setFishPhase(.reel, 0.8)
        if !muted { sounds.playFalling() }
    }

    private func landCatch() {
        fishing.record(fishing.caught)
        NSLog("Clawd: caught a %@ (helped: %d) · log %@", fishing.caught.rawValue, fishing.helped ? 1 : 0, fishing.log)
        switch fishing.caught {
        case .fish:
            say(["Got one! 🐟", "Fish on! 🐟", "Dinner is served 🐟"].randomElement()!, 2.4)
            play("Pop")
        case .golden:
            say("✨ LEGENDARY GOLDEN FISH! ✨", 3.5)
            bit.react("golden", chance: 1, delay: 1)
            play("Glass"); confetti(40)
            happiness = 1
        case .bug:
            say(["Caught a bug! Better tell Claude 🐛", "A bug?! Filing an issue 🐛", "Found the bug! It was in the pond 🐛"].randomElement()!, 3)
            play("Funk")
        case .boot:
            say(["An old boot… again 👢", "Who keeps losing boots in here?! 👢"].randomElement()!, 2.6)
            play("Basso")
        }
    }

    private func finishCatch() {
        switch fishing.caught {
        case .fish where bit.enabled && Bool.random():
            say("Here Bit, this one's yours 🐟", 2.5)
            bit.happyUntil = bit.t + 2
            bit.puff("♥", .systemPink, 4)
            bit.react("fishGift", chance: 1, delay: 1)
            setAct(.wave, 1.5)
        case .fish:
            setAct(.eat, 1.6)
            hearts(3)
        case .golden:
            setAct(.celebrate, 2.5)
        default:
            setAct(.idle, 1.5)
        }
    }
}

// MARK: - Drawing (called from ClawdView in cell coordinates)

extension ClawdView {
    func drawFishing(_ c: Clawd, px: (CGFloat, CGFloat, CGFloat, CGFloat, NSColor) -> Void, d: CGFloat) {
        let t = c.t
        let f = c.fishing
        let water = NSColor(srgbRed: 0.25, green: 0.55, blue: 0.9, alpha: 1)
        let foam = NSColor(srgbRed: 0.65, green: 0.85, blue: 1, alpha: 1)
        let wood = NSColor(srgbRed: 0.55, green: 0.36, blue: 0.2, alpha: 1)

        // pond in front of Clawd
        px(18.5, 9.0, 8, 0.5, water)
        px(17.5, 9.5, 10, 0.5, water)
        let ripple = CGFloat((t * 1.5).truncatingRemainder(dividingBy: 6))
        px(18.5 + ripple, 9.5, 1, 0.25, foam)

        // rod from raised right arm
        for i in 0..<11 {
            let k = CGFloat(i)
            px(15.2 + k * 0.5, 3.4 + d - k * 0.55, 0.5, 0.5, wood)
        }
        let tip = (x: CGFloat(20.7), y: CGFloat(3.4) + d - 5.5)

        // bobber position
        var bob: CGFloat = 0
        switch f.phase {
        case .cast: bob = -2 + CGFloat(min(1, (t - f.phaseStart) / 0.8)) * 2
        case .wait: bob = CGFloat(sin(t * 3)) * 0.12
        case .bite: bob = 0.35 + (Int(t * 12) % 2 == 0 ? 0.15 : -0.1)
        case .reel, .show: bob = -99
        }
        let lineColor = NSColor(white: 0.9, alpha: 0.9)
        if bob > -50 {
            let bx: CGFloat = 22.3, by: CGFloat = 8.4 + bob
            // fishing line: pixel steps from tip to bobber
            let steps = 14
            for i in 0...steps {
                let u = CGFloat(i) / CGFloat(steps)
                px(tip.x + (bx + 0.3 - tip.x) * u, tip.y + (by - tip.y) * u, 0.18, 0.18, lineColor)
            }
            px(bx, by, 0.8, 0.45, .systemRed)
            px(bx, by + 0.45, 0.8, 0.35, .white)
            if f.phase == .bite {
                px(bx + 0.15, by - 3, 0.5, 1.4, .systemYellow)
                px(bx + 0.15, by - 1.3, 0.5, 0.45, .systemYellow)
                px(bx - 1, by + 0.6, 0.4, 0.3, foam); px(bx + 1.4, by + 0.5, 0.4, 0.3, foam)
            }
        }

        // the catch: flies up from the pond, then is held up over Clawd's head
        if f.phase == .reel || f.phase == .show {
            let u = f.phase == .reel ? CGFloat(min(1, (t - f.phaseStart) / 0.8)) : 1
            let cx = 22 + (6.5 - 22) * u
            let cy = 8.5 + (-4.5 - 8.5) * u - sin(u * .pi) * 4
            if f.phase == .reel { for i in 0...10 { let v = CGFloat(i) / 10; px(tip.x + (cx + 1 - tip.x) * v, tip.y + (cy - tip.y) * v, 0.18, 0.18, lineColor) } }
            drawCatch(f.caught, cellX: cx, cellY: cy, px: px)
            if f.phase == .show && f.caught == .golden && Int(t * 6) % 2 == 0 {
                px(cx - 0.8, cy - 0.6, 0.4, 0.4, .white); px(cx + 4.6, cy + 2.4, 0.4, 0.4, .white)
            }
        }
    }

    private func drawCatch(_ k: Fishing.Catch, cellX: CGFloat, cellY: CGFloat, px: (CGFloat, CGFloat, CGFloat, CGFloat, NSColor) -> Void) {
        let s: CGFloat = 1.0 / 3.0   // one catch pixel = 2px (a third of a Clawd cell)
        let art: [String]
        var colors: [Character: NSColor]
        switch k {
        case .fish, .golden:
            art = FishView.art
            colors = k == .golden
                ? ["B": NSColor(srgbRed: 1, green: 0.78, blue: 0.15, alpha: 1), "L": NSColor(srgbRed: 1, green: 0.93, blue: 0.55, alpha: 1),
                   "T": NSColor(srgbRed: 0.85, green: 0.55, blue: 0.05, alpha: 1), "F": NSColor(srgbRed: 0.85, green: 0.55, blue: 0.05, alpha: 1)]
                : ["B": NSColor(srgbRed: 0.23, green: 0.56, blue: 0.85, alpha: 1), "L": NSColor(srgbRed: 0.65, green: 0.86, blue: 1, alpha: 1),
                   "T": NSColor(srgbRed: 0.16, green: 0.43, blue: 0.69, alpha: 1), "F": NSColor(srgbRed: 0.16, green: 0.43, blue: 0.69, alpha: 1)]
            colors["E"] = NSColor(white: 0.05, alpha: 1)
            colors["W"] = .white
        case .boot:
            art = Fishing.art[.boot]!
            colors = ["#": NSColor(srgbRed: 0.45, green: 0.3, blue: 0.18, alpha: 1)]
        case .bug:
            art = Fishing.art[.bug]!
            colors = ["#": NSColor(srgbRed: 0.3, green: 0.75, blue: 0.3, alpha: 1)]
        }
        let scale: CGFloat = k == .fish || k == .golden ? s : s * 1.5
        for (r, row) in art.enumerated() {
            for (col, ch) in row.enumerated() {
                guard let color = colors[ch] else { continue }
                px(cellX + CGFloat(col) * scale, cellY + CGFloat(r) * scale, scale, scale, color)
            }
        }
    }
}
