import AppKit

enum Act: String {
    case idle, walk, sit, sleep, fall, dragged, jump, celebrate, work, alert, chase, dance, eat, dizzy, wave, yawn, giggle, fish
}

struct Particle {
    enum Kind { case rain, snow, confetti, text }
    var p: CGPoint
    var v: CGVector
    var life: Double
    var maxLife: Double
    var kind: Kind
    var color: NSColor
    var text: String = ""
    var size: CGFloat = 3
}

class PanelWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class Clawd: NSObject {
    // Window
    static let W: CGFloat = 300, H: CGFloat = 300
    let window: PanelWindow
    let view: ClawdView
    let fishWindow = FishWindow()
    lazy var bit = Pet(clawd: self)
    let fishing = Fishing()
    let sounds = Sounds()

    // Body state
    var pos = CGPoint(x: 400, y: 800)   // feet, global cocoa coords
    var vel = CGVector.zero
    var grounded = false
    var onWindow = false
    var facing: CGFloat = 1
    var act: Act = .fall
    var actUntil: TimeInterval = 0
    var t: TimeInterval = 0
    var fallStartY: CGFloat = 0
    var lastEdgeDecision: TimeInterval = 0

    // Drag
    var grabOffset = CGPoint.zero
    var dragHistory: [(TimeInterval, CGPoint)] = []
    var mouseDownAt: CGPoint?
    var didDrag = false

    // Feelings & world
    var happiness = 0.7
    var bubble: (text: String, until: TimeInterval)?
    var particles: [Particle] = []
    var surfaces: [Surface] = []
    var windowRects: [CGRect] = []
    var weather = Weather()
    var claude = ClaudeStatus()
    var mac = MacStatus()
    var alertMessage: String?
    var lightningUntil: TimeInterval = 0
    var nextBlink: TimeInterval = 2
    var blinkUntil: TimeInterval = 0
    var lastChat: TimeInterval = 0
    var nextChatGap: TimeInterval = 50
    var lastHookStop: TimeInterval = -100
    var workingSince: TimeInterval?
    var wasIdle = false
    var lastEnergyBucket = -1
    var lastBatteryLow = false
    var lastWeatherKind: WeatherKind = .unknown
    var chaseUntil: TimeInterval = 0
    var chaseScore = 0
    var lastCatch: TimeInterval = 0
    var fish: CGPoint? { fishWindow.isVisible ? fishWindow.pos : nil }

    // Interactivity
    var weatherShowUntil: TimeInterval = 0
    var nextWeatherMoment: TimeInterval = 240
    var lastMouse = NSEvent.mouseLocation
    var lastMouseMove: TimeInterval = -10
    var lastNearCursor: TimeInterval = -100
    var rub: Double = 0
    var lastRubReward: TimeInterval = -10
    var clickTimes: [TimeInterval] = []
    var shakeFlips = 0
    var lastDragDX: CGFloat = 0
    var factIndex = Int.random(in: 0..<100)
    var pokes: [TimeInterval] = []
    var giggles: [TimeInterval] = []
    var injuredUntil: TimeInterval = 0
    var dragPath: CGFloat = 0
    var dizzyOnLanding = false
    var thrownByUser = false   // only user drops/throws can hurt him
    var injured: Bool { t < injuredUntil }
    var shakenWhileDragged: Bool { act == .dragged && (shakeFlips >= 3 || dragPath > 1800) }

    // Settings / demo overrides
    let defaults = UserDefaults.standard
    var forcedWeather: WeatherKind?
    var forcedTemp: Int?
    var forcedEnergy: Double?
    var muted: Bool { get { defaults.bool(forKey: "muted") } set { defaults.set(newValue, forKey: "muted") } }
    var chatty: Bool { get { !defaults.bool(forKey: "quiet") } set { defaults.set(!newValue, forKey: "quiet") } }
    var budget: Double {
        get { let b = defaults.double(forKey: "budget"); return b > 0 ? b : Plan.max5.budget }
        set { defaults.set(newValue, forKey: "budget") }
    }

    let monitor = ClaudeMonitor()
    let monitorQueue = DispatchQueue(label: "clawd.monitor", qos: .utility)
    let server = EventServer()
    var lastTick = CACurrentMediaTime()

    // MARK: derived

    var energy: Double { forcedEnergy ?? max(0, 1 - claude.tokens5h / budget) }
    var weatherKind: WeatherKind { forcedWeather ?? weather.kind }
    /// Weather is only *worn* during short "weather moments", not all the time.
    var showWeather: Bool { t < weatherShowUntil }
    var visibleWeather: WeatherKind { showWeather ? weatherKind : .unknown }
    var tempC: Int? { forcedTemp ?? weather.tempC }
    var hour: Int { Calendar.current.component(.hour, from: Date()) }
    var isNight: Bool { hour >= 23 || hour < 6 }
    var claudeWorking: Bool {
        if let w = claude.lastWrite { return Date().timeIntervalSince(w) < 8 }
        return false
    }
    var hungry: Bool { if let b = mac.battery { return b < 20 && !mac.charging }; return false }
    var hot: Bool { mac.load > 0.85 || (tempC ?? 0) >= 30 }
    var chasing: Bool { t < chaseUntil }

    var mood: String {
        if act == .sleep { return "asleep 💤" }
        if injured { return "hurt 🤕" }
        if alertMessage != nil { return "trying to get your attention ❗" }
        if energy < 0.12 { return "exhausted 🥱" }
        if energy < 0.35 { return "tired 😪" }
        if hungry { return "hungry 🔋" }
        if hot { return "overheated 🥵" }
        if claudeWorking { return "busy working ✻" }
        if happiness > 0.85 { return "delighted 🥰" }
        if weatherKind == .rain || weatherKind == .storm { return "cozy but damp ☔" }
        return energy > 0.7 ? "energized ⚡️" : "content 🙂"
    }

    // MARK: setup

    override init() {
        window = PanelWindow(contentRect: NSRect(x: 0, y: 0, width: Self.W, height: Self.H),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        view = ClawdView(frame: NSRect(x: 0, y: 0, width: Self.W, height: Self.H))
        super.init()
        view.clawd = self
        window.contentView = view
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        window.isMovable = false
    }

    func start() {
        if let s = NSScreen.main {
            pos = CGPoint(x: s.visibleFrame.midX, y: s.visibleFrame.maxY - 40)
            fallStartY = pos.y
        }
        refreshSurfaces()
        place()
        window.orderFrontRegardless()
        if bit.enabled { bit.show() }

        let tick = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(tick, forMode: .common)
        let surf = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in self?.refreshSurfaces() }
        RunLoop.main.add(surf, forMode: .common)
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.pollFast() }
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.pollUsage() }
        Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in self?.pollWeather() }
        pollFast(); pollUsage(); pollWeather()

        server.onEvent = { [weak self] name, body in self?.hookEvent(name, body) }
        server.start()

        say(["Hi! I'm Clawd ✻", "Clawd reporting for duty ✻", "*boop* hello!"].randomElement()!, 4)
    }

    // MARK: polling

    func refreshSurfaces() {
        (surfaces, windowRects) = SurfaceScanner.scan()
    }

    func pollFast() {
        let old = mac
        mac = MacSensors.read()
        // user idle / returned
        if mac.idle > 120 && !wasIdle { wasIdle = true }
        if wasIdle && mac.idle < 2 {
            wasIdle = false
            if act == .sleep { setAct(.wave, 2.5) }
            say(["Welcome back! I napped 😴", "Oh hi! Missed you.", "You're back! I kept the screen warm."].randomElement()!)
            play("Pop")
        }
        if hungry && !lastBatteryLow {
            say("Battery's at \(mac.battery ?? 0)%… I'm getting hungry 🔌")
            play("Basso")
        }
        lastBatteryLow = hungry
        if old.frontApp != mac.frontApp, let app = mac.frontApp, Double.random(in: 0...1) < 0.35, chatty {
            if let line = appComment(app) { say(line) }
        }

        monitorQueue.async { [weak self] in
            guard let self else { return }
            let a = self.monitor.activity()
            DispatchQueue.main.async {
                let wasWorking = self.claudeWorking
                self.claude.lastWrite = a.last
                self.claude.project = a.project
                self.claude.lastTool = a.tool
                let nowWorking = self.claudeWorking
                if nowWorking && !wasWorking {
                    self.workingSince = self.t
                    if self.t - self.lastHookStop > 10 {
                        self.say("Claude's cooking\(a.project.map { " in \($0)" } ?? "")! ✻")
                    }
                } else if !nowWorking && wasWorking {
                    let worked = self.t - (self.workingSince ?? self.t)
                    if worked > 6 && self.t - self.lastHookStop > 10 { self.celebrate("Claude finished! ✨") }
                    self.workingSince = nil
                }
            }
        }
    }

    func pollUsage() {
        monitorQueue.async { [weak self] in
            guard let self else { return }
            let u = self.monitor.usage()
            DispatchQueue.main.async {
                self.claude.tokens5h = u.tokens
                self.claude.oldestInWindow = u.oldest
                self.claude.tokensToday = u.today
                self.energyChanged()
            }
        }
    }

    func pollWeather() {
        WeatherService.fetch { [weak self] w in
            guard let self, let w else { return }
            self.weather = w
            self.weatherChanged()
        }
    }

    func energyChanged() {
        let bucket = energy > 0.5 ? 3 : energy > 0.25 ? 2 : energy > 0.1 ? 1 : 0
        defer { lastEnergyBucket = bucket }
        guard lastEnergyBucket >= 0, bucket < lastEnergyBucket else { return }
        switch bucket {
        case 2: say("Half our tokens are gone… pacing myself 🐢")
        case 1: say("Running low on tokens. So… sleepy… 😪"); setAct(.yawn, 2.5)
        case 0: say("Almost out of tokens. Wake me when it resets 💤"); setAct(.sleep, 20)
        default: break
        }
    }

    func weatherChanged() {
        let k = weatherKind
        guard k != lastWeatherKind else { return }
        lastWeatherKind = k
        showWeatherMoment()
    }

    func showWeatherMoment(_ seconds: TimeInterval = 25) {
        guard weatherKind != .unknown else { return }
        weatherShowUntil = t + seconds
        if let line = weatherLine() { say(line, 5) }
    }

    // MARK: Claude Code hooks

    func hookEvent(_ name: String, _ body: [String: Any]) {
        let project = (body["cwd"] as? String).map { ($0 as NSString).lastPathComponent }
        switch name {
        case "start":
            setAct(.wave, 2.5); say("New Claude session\(project.map { " in \($0)" } ?? "")! 👋")
        case "prompt":
            alertMessage = nil
            workingSince = t
            bit.react("working", chance: 0.3, delay: 2)
            setAct(.work, 6); say(["On it! ✻", "Ooh, a new task!", "Thinking cap: on 🧢"].randomElement()!, 2.5)
        case "tool":
            alertMessage = nil
            if let tool = body["tool_name"] as? String {
                claude.lastTool = tool
                if act != .work { setAct(.work, 5) }
                say(toolLine(tool), 2.2)
            }
        case "stop":
            lastHookStop = t
            alertMessage = nil
            celebrate(["Claude's done! ✨", "Task complete! 🎉", "Ta-da! Go take a look 👀"].randomElement()!)
        case "feed":
            feedFish()
        case "fishing":
            startFishing()
        case "notify":
            let msg = body["message"] as? String ?? "Claude needs you!"
            needsAttention(msg)
        default:
            break
        }
    }

    func toolLine(_ tool: String) -> String {
        switch tool {
        case "Bash": return "🖥 running a command…"
        case "Edit", "Write", "MultiEdit": return "✏️ editing code…"
        case "Read": return "📖 reading files…"
        case "Grep", "Glob": return "🔎 searching…"
        case "WebFetch", "WebSearch": return "🌐 browsing the web…"
        case "Agent", "Task": return "🧑‍🤝‍🧑 calling in a helper…"
        default: return "🔧 \(tool)…"
        }
    }

    func needsAttention(_ msg: String) {
        alertMessage = msg
        setAct(.alert, 8)
        bit.react("alert", chance: 0.6, delay: 1.2)
        say("❗ \(msg)", 8)
        play("Submarine")
    }

    func celebrate(_ text: String) {
        setAct(.celebrate, 2.6)
        if grounded { vel.dy = 520; grounded = false }
        say(text, 3.5)
        play("Glass")
        bit.react("celebrate")
        happiness = min(1, happiness + 0.1)
        confetti(40)
    }

    // MARK: talking

    func say(_ text: String, _ seconds: TimeInterval = 4.5) {
        bubble = (text, t + seconds)
        lastChat = t
    }

    func hurtSound() { if !muted { sounds.playHurt() } }

    func play(_ name: String) {
        guard !muted else { return }
        NSSound(named: NSSound.Name(name))?.play()
    }

    func weatherLine() -> String? {
        let place = weather.place.isEmpty ? "outside" : "in \(weather.place)"
        let temp = tempC.map { "\($0)°C" } ?? ""
        switch weatherKind {
        case .clear: return isNight ? "Clear skies \(place) tonight ✨ \(temp)" : "Sunny \(place)! Shades on 😎 \(temp)"
        case .rain: return "It's raining \(place). Good thing I have an umbrella ☔ \(temp)"
        case .storm: return "Thunderstorm \(place)! ⛈ I'm staying in."
        case .snow: return "Snow \(place)! Beanie time ❄️ \(temp)"
        case .fog: return "Foggy \(place)… can barely see my own claws 🌫"
        case .cloudy: return "Cloudy \(place). \(temp) Perfect coding weather ☁️"
        case .unknown: return nil
        }
    }

    func appComment(_ app: String) -> String? {
        let a = app.lowercased()
        if a.contains("xcode") { return "Ooh, Xcode. Building something native? 🛠" }
        if a.contains("terminal") || a.contains("iterm") || a.contains("ghostty") || a.contains("warp") { return "Terminal time! Say hi to Claude Code for me ✻" }
        if a.contains("spotify") || a == "music" { return "Music! 🎶 *dances*" }
        if a.contains("zoom") || a.contains("facetime") || a.contains("meet") || a.contains("teams") { return "Meeting? I'll be quiet 🤫" }
        if a.contains("claude") { return "Hey, that's my family! ✻" }
        if a.contains("slack") || a.contains("messages") || a.contains("mail") { return "Inbox zero? I believe in you 📨" }
        if a.contains("safari") || a.contains("chrome") || a.contains("arc") || a.contains("firefox") { return nil }
        return nil
    }

    func randomChat() -> String {
        var lines: [String] = []
        let pct = Int(energy * 100)
        lines.append("Token energy: \(pct)% left in this 5h window ⚡️")
        if claude.tokensToday > 0 { lines.append("We've used ~\(fmt(claude.tokensToday)) tokens today. Busy bee! 🐝") }
        if let w = weatherLine() { lines.append(w) }
        if let b = mac.battery { lines.append(mac.charging ? "Battery \(b)% and charging. Yum 🔌" : "Battery at \(b)%.") }
        if hot { lines.append("Is it hot in here or is it just your CPU? 🥵") }
        if isNight { lines.append("It's late… maybe commit and sleep? 🌙") }
        if hour >= 12 && hour < 14 { lines.append("Lunch time? I'd love a fish 🐟") }
        if bit.enabled { lines += ["Have you met Bit? My pet! 🥹", "Bit follows me everywhere 🐾", "Bit is small but mighty ✻"] }
        if fishing.count(.fish) + fishing.count(.golden) > 0 { lines.append("Fishing log: \(fishing.log) 🎣") }
        lines += ["*clicks claws* ✻", "Pet me? 🥺", "Did you drink water today? 💧", "I could walk on these windows all day."]
        return lines.randomElement()!
    }

    func fmt(_ n: Double) -> String {
        n >= 1e6 ? String(format: "%.1fM", n / 1e6) : n >= 1e3 ? String(format: "%.0fk", n / 1e3) : String(Int(n))
    }

    // MARK: state

    func setAct(_ a: Act, _ dur: TimeInterval) {
        act = a
        actUntil = t + dur
    }

    // MARK: tick

    func tick() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, now - lastTick)
        lastTick = now
        t += dt

        trackMouse(dt)
        if t > nextWeatherMoment {
            nextWeatherMoment = t + Double.random(in: 240...420)
            if act != .sleep && bubble == nil { showWeatherMoment(20) }
        }
        physics(dt)
        if grounded && act != .dragged { behave(dt) }
        updateParticles(dt)
        fishWindow.step(dt: dt, surfaces: surfaces)
        bit.step(dt)
        sounds.setTyping(act == .work && !muted && window.isVisible)

        if injuredUntil > 0 && !injured {
            injuredUntil = 0
            say(["All better! 💪", "Healed up! No more poking, deal? 🤝"].randomElement()!, 3); play("Glass")
        }
        if let b = bubble, t > b.until { bubble = nil }
        if t > nextBlink { blinkUntil = t + 0.13; nextBlink = t + Double.random(in: 2...5) }
        happiness = max(0.2, happiness - dt * 0.002)
        if chatty && bubble == nil && t - lastChat > nextChatGap && act != .sleep {
            if bit.enabled && bit.bubble == nil && Double.random(in: 0...1) < 0.25, let (line, reply) = Self.dialogues.randomElement() {
                say(line, 3); bit.sayLater(reply, after: 2.2)
            } else {
                say(Double.random(in: 0...1) < 0.5 ? nextFact() : randomChat(), 5.5)
            }
            nextChatGap = Double.random(in: 35...80)
        }
        place()
        view.needsDisplay = true
    }

    func place() {
        window.setFrameOrigin(NSPoint(x: round(pos.x - Self.W / 2), y: round(pos.y)))
    }

    var screenBounds: (minX: CGFloat, maxX: CGFloat) {
        let fs = NSScreen.screens.map(\.frame)
        return ((fs.map(\.minX).min() ?? 0) + 50, (fs.map(\.maxX).max() ?? 1000) - 50)
    }

    func isOccluded(_ s: Surface, x: CGFloat) -> Bool {
        guard s.isWindow else { return false }
        let probe = CGPoint(x: x, y: s.cgRect.minY + 4)
        for (i, r) in windowRects.enumerated() where i < s.index && r.contains(probe) { return true }
        return false
    }

    func support(x: CGFloat, y: CGFloat, tolerance: CGFloat = 14) -> Surface? {
        surfaces.filter { x >= $0.minX && x <= $0.maxX && abs($0.y - y) <= tolerance && !isOccluded($0, x: x) }
            .min { abs($0.y - y) < abs($1.y - y) }
    }

    func physics(_ dt: Double) {
        guard act != .dragged else { return }
        let b = screenBounds
        if !grounded {
            vel.dy -= 1900 * dt
            let oldY = pos.y
            pos.x += vel.dx * dt
            pos.y += vel.dy * dt
            fallStartY = max(fallStartY, pos.y)   // track the peak of the arc
            if pos.x < b.minX || pos.x > b.maxX {
                if thrownByUser && abs(vel.dx) > 900 { say(["Bonk! 💥", "Ow, the wall!", "Who put that there?"].randomElement()!, 1.5); hurtSound() }
                vel.dx = (pos.x < b.minX ? 1 : -1) * abs(vel.dx) * 0.6
                pos.x = min(max(pos.x, b.minX), b.maxX)
            }
            vel.dx *= pow(0.6, dt)
            if vel.dy <= 0 {
                let landing = surfaces
                    .filter { pos.x >= $0.minX && pos.x <= $0.maxX && $0.y <= oldY + 0.5 && $0.y >= pos.y && !isOccluded($0, x: pos.x) }
                    .max { $0.y < $1.y }
                if let s = landing { land(on: s) }
            }
            if pos.y < -2000, let s = NSScreen.main { // safety net
                pos = CGPoint(x: s.visibleFrame.midX, y: s.visibleFrame.maxY - 40); vel = .zero
            }
        } else {
            if let s = support(x: pos.x, y: pos.y) {
                pos.y = s.y
                onWindow = s.isWindow
            } else {
                grounded = false
                fallStartY = pos.y
                if act != .jump && act != .celebrate && act != .alert { act = .fall }
            }
        }
    }

    func land(on s: Surface) {
        let drop = fallStartY - s.y
        pos.y = s.y
        grounded = true
        onWindow = s.isWindow
        vel = .zero
        let wasThrown = thrownByUser
        thrownByUser = false
        if (wasThrown && drop > 450) || dizzyOnLanding {
            setAct(.dizzy, dizzyOnLanding ? 3.5 : 2.2)
            dizzyOnLanding = false
            say(["Whoa… 😵‍💫", "Ow ow ow", "I meant to do that."].randomElement()!, 2.5)
            bit.react("clawdDizzy", delay: 1.2)
            hurtSound()
        } else {
            if drop > 6 && !muted { sounds.playLanding(strength: Double(drop) / 500) }
            if act == .fall || act == .jump { setAct(.idle, 0.4) }
        }
    }

    func jump(_ power: CGFloat = 560, dx: CGFloat = 0) {
        guard grounded else { return }
        grounded = false
        fallStartY = pos.y
        vel = CGVector(dx: dx, dy: power)
        if act != .celebrate && act != .alert && act != .chase { act = .jump }
    }

    // MARK: AI

    func behave(_ dt: Double) {
        let b = screenBounds
        let speed = CGFloat(30 + 70 * energy) * (isNight ? 0.75 : 1) * (injured ? 0.35 : 1)

        // Mini-game: chase the cursor
        if chasing {
            act = .chase
            let m = NSEvent.mouseLocation
            let dx = m.x - pos.x
            facing = dx >= 0 ? 1 : -1
            if abs(dx) > 6 { pos.x += facing * min(abs(dx), CGFloat(140 + 140 * energy) * dt) }
            if m.y - pos.y > 70 && m.y - pos.y < 400 && abs(dx) < 140 && Double.random(in: 0...1) < dt * 3 {
                jump(min(900, 300 + (m.y - pos.y) * 2.2), dx: dx * 1.5)
            }
            pos.x = min(max(pos.x, b.minX), b.maxX)
            return
        }
        if act == .chase { // just ended
            setAct(.celebrate, 2)
            say(chaseScore > 0 ? "I caught you \(chaseScore)×! 🏆" : "You're too fast! Rematch? 😤", 4)
        }

        // Fish! Walk over (falling off windows if needed), jump up if it's above.
        if let c = fish, fishWindow.landed {
            let dx = c.x - pos.x, dy = c.y - pos.y
            if abs(dx) < 14 && abs(dy) < 20 {
                if act != .eat {
                    setAct(.eat, 1.6); play("Pop")
                } else if t >= actUntil {
                    fishWindow.orderOut(nil)
                    NSLog("Clawd: ate the fish")
                    happiness = min(1, happiness + 0.25)
                    hearts(6)
                    say(["Nom nom fishy 🐟", "Best. Fish. Ever.", "Fresh from the pixel sea! 🌊", "*happy crunching* ✻"].randomElement()!)
                    setAct(.celebrate, 1.5)
                }
                return
            }
            act = .walk
            actUntil = t + 1
            facing = dx >= 0 ? 1 : -1
            if dy > 40 && abs(dx) < 60 { jump(min(1100, 380 + dy * 2.4), dx: dx * 2); return }
            pos.x = min(max(pos.x + facing * max(speed, 90) * CGFloat(dt), b.minX), b.maxX)
            return
        }

        switch act {
        case .fish:
            fishTick()
        case .giggle:
            if Double.random(in: 0...1) < dt * 4 { jump(200) }
        case .walk:
            let next = pos.x + facing * speed * dt
            if next < b.minX || next > b.maxX {
                facing *= -1
            } else if onWindow && support(x: next, y: pos.y) == nil && t - lastEdgeDecision > 1 {
                lastEdgeDecision = t
                if Double.random(in: 0...1) < 0.6 { facing *= -1 } else { pos.x = next + facing * 4 }
            } else {
                pos.x = next
            }
        case .dance:
            if Int(t * 4) % 4 == 0 && Double.random(in: 0...1) < dt * 6 { jump(220) }
        case .alert:
            if Double.random(in: 0...1) < dt * 2.5 { jump(380) }
            if t > actUntil && alertMessage != nil { actUntil = t + 4; say("❗ \(alertMessage!)", 4) }
        case .sleep:
            if Double.random(in: 0...1) < dt * 1.2 { zzz() }
            if !claudeWorking && t > actUntil && (mac.idle > 120 || energy < 0.1) { actUntil = t + 5 }
        case .work:
            if Double.random(in: 0...1) < dt * 0.8 { sparkle() }
            if claudeWorking && t > actUntil { actUntil = t + 3 }
        default: break
        }

        if t >= actUntil { decide() }
    }

    func decide() {
        if alertMessage != nil { setAct(.alert, 4); return }
        if mac.idle > 120 || energy < 0.08 { setAct(.sleep, 6); return }
        if claudeWorking { setAct(.work, 4); return }
        if let app = mac.frontApp?.lowercased(), app.contains("spotify") || app == "music" {
            setAct(.dance, 4); return
        }
        let e = energy
        let night = isNight ? 1.0 : 0.0
        let options: [(Act, Double, ClosedRange<Double>)] = [
            (.walk, 0.15 + 0.45 * e, 3...9),
            (.idle, 0.2, 2...5),
            (.sit, 0.1 + 0.3 * (1 - e), 4...9),
            (.jump, 0.08 * e, 0.5...0.5),
            (.yawn, 0.04 + 0.15 * (1 - e) + 0.1 * night, 2...2.5),
            (.sleep, 0.02 + 0.2 * (1 - e) + 0.25 * night, 6...14),
            (.wave, 0.04, 1.5...2),
            (.fish, 0.06 + ([.rain, .storm, .cloudy].contains(weatherKind) ? 0.06 : 0), 1...1),
        ]
        var r = Double.random(in: 0..<options.reduce(0) { $0 + $1.1 })
        for (a, w, d) in options {
            r -= w
            if r < 0 {
                if a == .fish { if t - fishing.lastTrip > 120 { startFishing() } else { setAct(.idle, 2) }; return }
                if a == .jump && injured { setAct(.sit, 4); return }
                if a == .jump { jump(Double.random(in: 0...1) < 0.5 ? 420 : 620, dx: facing * 120); return }
                if a == .walk && Double.random(in: 0...1) < 0.4 { facing *= -1 }
                if a == .yawn { play("Purr") }
                setAct(a, Double.random(in: d))
                return
            }
        }
        setAct(.idle, 2)
    }

    // MARK: interaction

    func trackMouse(_ dt: Double) {
        let m = NSEvent.mouseLocation
        let moved = hypot(m.x - lastMouse.x, m.y - lastMouse.y)
        defer { lastMouse = m }
        if moved > 1.5 { lastMouseMove = t }
        guard act != .dragged else { return }
        let onBody = abs(m.x - pos.x) < 50 && m.y > pos.y - 4 && m.y < pos.y + 66
        let near = hypot(m.x - pos.x, m.y - (pos.y + 30)) < 170
        // Say hi when the cursor comes to visit after a while away
        if near {
            if t - lastNearCursor > 45 && grounded && bubble == nil && [.idle, .walk, .sit].contains(act) {
                setAct(.wave, 1.8); say(["Hi there! 👋", "Oh hello, cursor friend!", "Come to visit me? 🥹"].randomElement()!, 2)
            }
            lastNearCursor = t
        }
        // Rubbing the cursor over Clawd = petting
        if onBody && moved > 2 { rub += Double(moved) } else { rub = max(0, rub - dt * 120) }
        if rub > 500 && t - lastRubReward > 2.5 {
            rub = 0; lastRubReward = t
            happiness = min(1, happiness + 0.08)
            hearts(3); play("Purr")
            if injured {
                injuredUntil -= 6
                say(["That helps… ♥", "Ooh, feeling better 🩹", "Gentle is good ♥"].randomElement()!, 1.8)
            } else if act == .sleep { setAct(.yawn, 2); say("Mmm… that tickles 😴", 2) }
            else { say(["Purrrr ♥", "Ooh, right there ♥", "Head scratches! 🥰", "*happy clicking* ✻"].randomElement()!, 1.8) }
        }
    }

    func nextFact() -> String {
        factIndex += 1
        return Self.facts[factIndex % Self.facts.count]
    }

    static let dialogues: [(String, String)] = [
        ("Bit, want to go fishing?", "yes yes yes! 🎣"),
        ("Bit, who's the best pet?", "me!! ✻"),
        ("Bit, did you eat my fish?", "…no 👀"),
        ("Bit, how many tokens do we have left?", "a lot? i can't count 🥹"),
        ("Bit, stop chewing the Dock.", "it's crunchy 😋"),
        ("Bit, say hi to our human!", "hi hi hi! 👋"),
        ("Bit, are we ready to ship?", "ship it!! 🚀"),
        ("Bit, what's the weather like?", "i'm too small to see 🥺"),
    ]

    static let facts = [
        "Fact: I was a rush project built to win a cap. lol 🧢",
        "Fact: fish bite more when it's rainy or overcast in SF. Science! 🎣",
        "Fact: there are legendary golden fish in my pond. Help me reel and your odds triple ✨",
        "Fact: I have a pet! Bit is a tiny Clawd who follows me everywhere 🐾",
        "Fact: Bit gets the zoomies about once every two minutes. Nobody knows why.",
        "Fact: I'm drawn entirely in code. Not a single image file! ✻",
        "Fact: my signature orange is #D77757. Very fashionable.",
        "Fact: I started life as a few half-block characters on Claude Code's welcome screen.",
        "Fact: I have four little legs, two arms and no mouth. I talk in speech bubbles 💬",
        "Fact: I'm not a crab. Probably. 🦀?",
        "Fact: I redraw myself 60 times a second, just for you.",
        "Fact: I can stand on any window's title bar. Drag one with me on it and I'll ride it!",
        "Fact: when your tokens run low, I get sleepy. We share an energy bar, you and me ⚡️",
        "Fact: I check the weather every 15 minutes, but I only bring the umbrella when it rains ☔",
        "Fact: I know when Claude Code is working because I listen to its hooks 👂",
        "Fact: my name rhymes with Claude. Coincidence? I think not.",
        "Fact: my favorite snack is 8-bit fish. Crunchy pixels! 🐟",
        "Fact: throw me hard enough and I get dizzy. Please don't. (Okay, maybe once.)",
        "Fact: I blink every 2 to 5 seconds. Try counting!",
        "Fact: I'm built out of 6×6 pixel squares. Retro is forever.",
        "Fact: my favorite tool is Edit. So satisfying ✏️",
        "Fact: if you leave for 2 minutes, I nap. I call it energy efficiency 💤",
        "Fact: my eyes follow your cursor because it's the shiniest thing on the screen ✨",
        "Fact: poke me too much and I get hurt 🤕. Gentle rubs help me heal.",
        "Fact: shake me around and I get dizzy. My tiny brain sloshes 😵‍💫",
        "Fact: rub your cursor on me and I purr. Click me 4 times fast and I giggle.",
        "Fact: I live in your menu bar too. Look up! ✳︎",
    ]

    func mouseDown(_ e: NSEvent) {
        mouseDownAt = NSEvent.mouseLocation
        didDrag = false
        clickTimes.append(t)
        clickTimes.removeAll { t - $0 > 1.2 }
        pokes.append(t)
        pokes.removeAll { t - $0 > 6 }
        if injured {
            injuredUntil = max(injuredUntil, t + 8)
            clickTimes = []
            say(["Ow! Still hurts 🤕", "Please be gentle…", "Hey! I'm injured here 😣"].randomElement()!, 1.8)
            hurtSound()
            return
        }
        if pokes.count >= 8 || giggles.filter({ t - $0 < 20 }).count >= 3 {
            injure()
            return
        }
        if clickTimes.count >= 4 {
            giggles.append(t)
            clickTimes = []
            setAct(.giggle, 1.8)
            say(["Hehe stop it! 😆", "That tickles!! 🤭", "Ahaha no fair!"].randomElement()!, 2)
            play("Pop"); confetti(10); hearts(2)
            happiness = min(1, happiness + 0.1)
            return
        }
        if e.clickCount == 2 && !injured {
            jump(650); say("Wheee! 🦘", 1.5); play("Tink")
        }
    }

    func mouseDragged(_ e: NSEvent) {
        let m = NSEvent.mouseLocation
        if !didDrag, let d = mouseDownAt, hypot(m.x - d.x, m.y - d.y) > 4 {
            didDrag = true
            grabOffset = CGPoint(x: d.x - pos.x, y: d.y - pos.y)
            act = .dragged
            grounded = false
            dragHistory = []
            shakeFlips = 0
            dragPath = 0
            say(["Wheee!", "Put me down! 😆", "I can fly!"].randomElement()!, 2)
        }
        if didDrag {
            pos = CGPoint(x: m.x - grabOffset.x, y: m.y - grabOffset.y)
            if let prev = dragHistory.last {
                let dx = m.x - prev.1.x, dy = m.y - prev.1.y
                dragPath += hypot(dx, dy)
                if abs(dx) > 3 { if dx * lastDragDX < 0 { shakeFlips += 1 }; lastDragDX = dx }
                if shakenWhileDragged && bubble?.text.contains("dizzy") != true && Double.random(in: 0...1) < 0.02 {
                    say("Getting dizzy… 😵‍💫", 1.5)
                }
            }
            dragHistory.append((t, m))
            dragHistory.removeAll { t - $0.0 > 0.1 }
        }
    }

    func mouseUp(_ e: NSEvent) {
        defer { mouseDownAt = nil }
        if didDrag {
            if let first = dragHistory.first, let last = dragHistory.last, last.0 > first.0 {
                let dt = last.0 - first.0
                vel = CGVector(dx: (last.1.x - first.1.x) / dt, dy: (last.1.y - first.1.y) / dt)
                vel.dx = max(-1800, min(1800, vel.dx)); vel.dy = max(-1800, min(1800, vel.dy))
            } else { vel = .zero }
            fallStartY = pos.y
            act = .fall
            grounded = false
            thrownByUser = true
            if !muted { sounds.playFalling() }
            if shakeFlips >= 3 || dragPath > 1800 {
                dizzyOnLanding = true
                say(["Stop shaking meee 😵‍💫", "The room is spinning…", "Whoa whoa whoa 🌀"].randomElement()!, 2)
            }
        } else if e.clickCount == 1 && act != .giggle && !injured {
            pet()
        }
    }

    func injure() {
        pokes = []; giggles = []; clickTimes = []
        injuredUntil = t + 30
        setAct(.sit, 4)
        bit.react("clawdHurt", chance: 1, delay: 1.2)
        hurtSound()
        say(["OW! Too much poking 🤕", "Ouch!! That's enough 😣", "Okay, now I'm hurt 🩹"].randomElement()!, 3)
    }

    func pet() {
        if clickWhileFishing() { return }
        if alertMessage != nil {
            alertMessage = nil
            say("OK! Go check on Claude 🏃", 2.5)
            setAct(.idle, 1)
            return
        }
        if act == .sleep { setAct(.yawn, 2); say("Mmh… five more minutes 😴", 2.5); return }
        happiness = min(1, happiness + 0.12)
        hearts(4)
        play("Purr")
        setAct(.wave, 1.6)
        say(Double.random(in: 0...1) < 0.5 ? statusLine() : nextFact(), 5)
    }

    func statusLine() -> String {
        var s = "I'm \(mood)\n⚡️ \(Int(energy * 100))% token energy"
        if let r = resetTime { s += " · resets ~\(r)" }
        if let tc = tempC { s += "\n🌡 \(tc)°C \(weather.desc)" }
        if let b = mac.battery { s += " · 🔋\(b)%" }
        return s
    }

    var resetTime: String? {
        guard forcedEnergy == nil, let o = claude.oldestInWindow else { return nil }
        let f = DateFormatter(); f.dateFormat = "h:mma"
        return f.string(from: o.addingTimeInterval(5 * 3600)).lowercased()
    }

    func feedFish() {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: pos.x, y: pos.y + 1)) }) ?? NSScreen.main else { return }
        // Drop it near Clawd, onto the same surface he's standing on, so it's always reachable.
        let floor = (grounded ? support(x: pos.x, y: pos.y) : nil)
        let lo = max(floor?.minX ?? screen.frame.minX, screen.frame.minX) + 30
        let hi = min(floor?.maxX ?? screen.frame.maxX, screen.frame.maxX) - 30
        let offset = CGFloat.random(in: 120...300) * (Bool.random() ? 1 : -1)
        var x = pos.x + offset
        if x < lo || x > hi { x = pos.x - offset }
        x = min(max(x, lo), hi)
        let top = min(pos.y + 320, screen.visibleFrame.maxY - 30)
        fishWindow.drop(at: CGPoint(x: x, y: top), floorY: grounded ? pos.y : screen.visibleFrame.minY)
        NSLog("Clawd: fish dropped at x=%.0f y=%.0f (clawd at %.0f,%.0f)", x, top, pos.x, pos.y)
        say(["A fish?! 🐟", "Fishy fishy! 🐟", "Is that... dinner?! 🐟"].randomElement()!, 2)
        bit.react("fishDrop", chance: 0.8, delay: 0.5)
    }

    func startChase() {
        chaseUntil = t + 20
        chaseScore = 0
        say("Chase! I'll catch your cursor in 20s 🏃", 2.5)
        play("Hero")
    }

    // MARK: particles

    func updateParticles(_ dt: Double) {
        // catch check for chase game
        if chasing {
            let m = NSEvent.mouseLocation
            if hypot(m.x - pos.x, m.y - (pos.y + 30)) < 45 && t - lastCatch > 1 {
                lastCatch = t; chaseScore += 1
                say("Gotcha! (\(chaseScore)) 😆", 1.2); play("Tink"); confetti(12)
            }
        }
        // ambient weather particles from the personal cloud
        let k = visibleWeather
        if k == .rain || k == .storm, Double.random(in: 0...1) < dt * (k == .storm ? 40 : 22) {
            particles.append(Particle(p: CGPoint(x: Self.W / 2 + CGFloat.random(in: -40...40), y: view.cloudBottom),
                                      v: CGVector(dx: k == .storm ? -40 : 0, dy: 260), life: 0, maxLife: 0.3,
                                      kind: .rain, color: NSColor(calibratedRed: 0.45, green: 0.65, blue: 1, alpha: 0.9)))
        }
        if k == .snow, Double.random(in: 0...1) < dt * 8 {
            particles.append(Particle(p: CGPoint(x: Self.W / 2 + CGFloat.random(in: -45...45), y: view.cloudBottom),
                                      v: CGVector(dx: CGFloat.random(in: -10...10), dy: 40), life: 0, maxLife: 1.4,
                                      kind: .snow, color: .white))
        }
        if k == .storm, Double.random(in: 0...1) < dt * 0.25 { lightningUntil = t + 0.12 }

        for i in particles.indices {
            particles[i].life += dt
            particles[i].p.x += particles[i].v.dx * dt
            particles[i].p.y += particles[i].v.dy * dt
            if particles[i].kind == .confetti { particles[i].v.dy += 500 * dt }
            if particles[i].kind == .snow { particles[i].p.x += sin(t * 3 + Double(i)) * 0.3 }
        }
        particles.removeAll { $0.life > $0.maxLife }
    }

    func emitText(_ s: String, color: NSColor, count: Int, spread: CGFloat = 30, size: CGFloat = 14) {
        for _ in 0..<count {
            particles.append(Particle(p: CGPoint(x: Self.W / 2 + CGFloat.random(in: -spread...spread), y: view.headTop),
                                      v: CGVector(dx: CGFloat.random(in: -20...20), dy: -CGFloat.random(in: 30...60)),
                                      life: 0, maxLife: Double.random(in: 1...1.8), kind: .text, color: color, text: s, size: size))
        }
    }

    func hearts(_ n: Int) { emitText("♥", color: NSColor.systemPink, count: n) }
    func zzz() { emitText("z", color: NSColor.white, count: 1, spread: 5, size: CGFloat.random(in: 11...17)) }
    func sparkle() { emitText("✻", color: Palette.body, count: 1, spread: 40, size: 13) }

    func confetti(_ n: Int) {
        let colors: [NSColor] = [.systemPink, .systemYellow, .systemTeal, .systemPurple, Palette.body, .systemGreen]
        for _ in 0..<n {
            particles.append(Particle(p: CGPoint(x: Self.W / 2, y: view.headTop),
                                      v: CGVector(dx: CGFloat.random(in: -160...160), dy: -CGFloat.random(in: 150...380)),
                                      life: 0, maxLife: 1.3, kind: .confetti, color: colors.randomElement()!,
                                      size: CGFloat.random(in: 3...5)))
        }
    }
}

// MARK: - Fish snack (its own little window that falls, lands on surfaces and flops)

final class FishView: NSView {
    var facing: CGFloat = 1
    var frame2 = false
    override var isFlipped: Bool { true }
    static let art = [
        "......FFF.....",
        ".....BBBBBB...",
        "T..BBBBBBBBBB.",
        "TT.BBBBBBBWEB.",
        "TTBBBBBBBBBBBB",
        "TT.LLLLLLLLLB.",
        "T...LLLLLLL...",
        ".....F..F.....",
    ]
    override func draw(_ dirtyRect: NSRect) {
        let P: CGFloat = 3
        let colors: [Character: NSColor] = [
            "B": NSColor(srgbRed: 0.23, green: 0.56, blue: 0.85, alpha: 1),
            "L": NSColor(srgbRed: 0.65, green: 0.86, blue: 1.0, alpha: 1),
            "T": NSColor(srgbRed: 0.16, green: 0.43, blue: 0.69, alpha: 1),
            "F": NSColor(srgbRed: 0.16, green: 0.43, blue: 0.69, alpha: 1),
            "E": NSColor(white: 0.05, alpha: 1),
            "W": NSColor.white,
        ]
        for (r, row) in Self.art.enumerated() {
            for (c, ch) in row.enumerated() {
                guard let col = colors[ch] else { continue }
                var x = CGFloat(c), y = CGFloat(r)
                if ch == "T" && frame2 { y += r < 4 ? 0.5 : -0.5 }   // tail wiggle
                if facing < 0 { x = CGFloat(row.count - 1) - x }
                col.setFill()
                NSRect(x: x * P, y: y * P + 1, width: P, height: P).fill()
            }
        }
    }
}

final class FishWindow: PanelWindow {
    var pos = CGPoint.zero
    var vy: CGFloat = 0
    var landed = false
    private var hop: CGFloat = 0
    private var hopV: CGFloat = 0
    private var clock: Double = 0
    let fishView = FishView(frame: NSRect(x: 0, y: 0, width: 42, height: 28))

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 42, height: 28),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        contentView = fishView
    }

    var floorY: CGFloat = 0
    var droppedAt: Double = 0

    func drop(at p: CGPoint, floorY: CGFloat) {
        pos = p; vy = 0; landed = false; hop = 0; hopV = 0
        self.floorY = floorY
        droppedAt = clock
        fishView.facing = Bool.random() ? 1 : -1
        setFrameOrigin(NSPoint(x: p.x - 21, y: p.y))
        orderFrontRegardless()
    }

    func step(dt: Double, surfaces: [Surface]) {
        guard isVisible else { return }
        clock += dt
        let wiggle = Int(clock * (landed ? 6 : 10)) % 2 == 0
        if wiggle != fishView.frame2 { fishView.frame2 = wiggle; fishView.needsDisplay = true }
        if !landed {
            let oldY = pos.y
            vy -= 1400 * dt
            pos.y += vy * dt
            // only land on surfaces at or below Clawd's level (never on a hidden title bar up high)
            if let s = surfaces.filter({ pos.x >= $0.minX && pos.x <= $0.maxX && $0.y <= oldY && $0.y >= pos.y && $0.y <= floorY + 2 }).max(by: { $0.y < $1.y }) {
                pos.y = s.y; landed = true
                NSLog("Clawd: fish landed at y=%.0f", s.y)
            } else if pos.y < floorY - 2000 {
                orderOut(nil)   // fell off the world
            }
        } else {
            // flop around on the ground
            hopV -= 900 * CGFloat(dt)
            hop = max(0, hop + hopV * CGFloat(dt))
            if hop == 0 && Double.random(in: 0...1) < dt * 1.5 {
                hopV = CGFloat.random(in: 120...220)
                fishView.facing *= -1
                fishView.needsDisplay = true
            }
        }
        if clock - droppedAt > 90 { orderOut(nil); return }   // swims away if ignored
        setFrameOrigin(NSPoint(x: pos.x - 21, y: pos.y - 2 + hop))
    }
}
