import AppKit

enum Plan: CaseIterable {
    case pro, max5, max20
    var title: String { switch self { case .pro: "Pro"; case .max5: "Max 5×"; case .max20: "Max 20×" } }
    // Rough per-5h-window token budgets (input + cache writes + output). Tweak to taste.
    var budget: Double { switch self { case .pro: 4_000_000; case .max5: 20_000_000; case .max20: 80_000_000 } }
}

final class ClosureItem: NSMenuItem {
    private var handler: () -> Void = {}
    convenience init(_ title: String, on: Bool = false, _ h: @escaping () -> Void) {
        self.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        handler = h
        state = on ? .on : .off
    }
    @objc private func fire() { handler() }
}

func info(_ title: String) -> NSMenuItem {
    let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    i.isEnabled = false
    return i
}

let hooksJSON = """
{
  "hooks": {
    "SessionStart":     [{ "hooks": [{ "type": "command", "command": "curl -s -m 1 -X POST --data-binary @- http://127.0.0.1:47823/event/start  >/dev/null 2>&1 || true" }] }],
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "curl -s -m 1 -X POST --data-binary @- http://127.0.0.1:47823/event/prompt >/dev/null 2>&1 || true" }] }],
    "PreToolUse":       [{ "matcher": "*", "hooks": [{ "type": "command", "command": "curl -s -m 1 -X POST --data-binary @- http://127.0.0.1:47823/event/tool >/dev/null 2>&1 || true" }] }],
    "Stop":             [{ "hooks": [{ "type": "command", "command": "curl -s -m 1 -X POST --data-binary @- http://127.0.0.1:47823/event/stop   >/dev/null 2>&1 || true" }] }],
    "Notification":     [{ "hooks": [{ "type": "command", "command": "curl -s -m 1 -X POST --data-binary @- http://127.0.0.1:47823/event/notify >/dev/null 2>&1 || true" }] }]
  }
}
"""

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var clawd: Clawd!
    var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ n: Notification) {
        clawd = Clawd()
        clawd.start()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateStatusTitle()
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.updateStatusTitle() }
    }

    func updateStatusTitle() {
        let e = Int(clawd.energy * 100)
        let icon = clawd.injured ? "🤕" : clawd.act == .sleep ? "💤" : clawd.alertMessage != nil ? "❗" : clawd.claudeWorking ? "✻" : "✳︎"
        statusItem.button?.title = "\(icon) \(e)%"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for item in buildMenu().items { item.menu?.removeItem(item); menu.addItem(item) }
    }

    func buildMenu() -> NSMenu {
        let c = clawd!
        let m = NSMenu()
        m.autoenablesItems = false
        m.addItem(info("Clawd is \(c.mood)"))
        var energy = "⚡️ Token energy: \(Int(c.energy * 100))%  (~\(c.fmt(c.claude.tokens5h)) used / 5h)"
        if let r = c.resetTime { energy += " · resets ~\(r)" }
        m.addItem(info(energy))
        m.addItem(info("📅 Today: ~\(c.fmt(c.claude.tokensToday)) tokens"))
        let cc = c.claudeWorking
            ? "✻ Claude Code: working\(c.claude.project.map { " in \($0)" } ?? "")\(c.claude.lastTool.map { " (\($0))" } ?? "")"
            : "✻ Claude Code: idle"
        m.addItem(info(cc))
        let w = c.weather
        m.addItem(info("🌡 \(c.tempC.map { "\($0)°C" } ?? "–") \(c.forcedWeather?.rawValue ?? w.desc)\(w.place.isEmpty ? "" : ", \(w.place)")"))
        var mac = "💻 Load \(String(format: "%.0f", c.mac.load * 100))%"
        if let b = c.mac.battery { mac += " · Battery \(b)%\(c.mac.charging ? " ⚡︎" : "")" }
        m.addItem(info(mac))
        m.addItem(info("🎣 Fishing log: \(c.fishing.log)"))
        m.addItem(.separator())

        m.addItem(ClosureItem("Pet Clawd 🫳") { c.pet() })
        m.addItem(ClosureItem("Feed a fish 🐟") { c.feedFish() })
        m.addItem(ClosureItem("Go fishing 🎣") { c.startFishing() })
        m.addItem(ClosureItem("Play chase (20s) 🏃") { c.startChase() })
        m.addItem(ClosureItem("Bit (Clawd's pet) 🐾", on: c.bit.enabled) { c.bit.enabled.toggle() })
        m.addItem(ClosureItem("Tell me a fact about you 🤓") { c.say(c.nextFact(), 6) })
        m.addItem(ClosureItem("What's the weather? 🌦") { c.showWeatherMoment(30) })
        m.addItem(ClosureItem("Say something 💬") { c.say(c.randomChat()) })
        m.addItem(.separator())

        let plan = NSMenuItem(title: "Claude plan (energy budget)", action: nil, keyEquivalent: "")
        let pm = NSMenu()
        for p in Plan.allCases {
            pm.addItem(ClosureItem("\(p.title) (~\(c.fmt(p.budget)) / 5h)", on: c.budget == p.budget) { c.budget = p.budget })
        }
        plan.submenu = pm
        m.addItem(plan)

        let demo = NSMenuItem(title: "Demo mode", action: nil, keyEquivalent: "")
        let dm = NSMenu()
        dm.addItem(info("Weather"))
        dm.addItem(ClosureItem("  Real weather", on: c.forcedWeather == nil && c.forcedTemp == nil) { c.forcedWeather = nil; c.forcedTemp = nil; c.showWeatherMoment() })
        for k in WeatherKind.allCases where k != .unknown {
            dm.addItem(ClosureItem("  \(k.rawValue.capitalized)", on: c.forcedWeather == k) {
                c.forcedWeather = k; c.forcedTemp = k == .snow ? -2 : nil; c.showWeatherMoment(30)
            })
        }
        dm.addItem(ClosureItem("  Freezing (beanie)", on: c.forcedTemp == -5 && c.forcedWeather == nil) { c.forcedWeather = .cloudy; c.forcedTemp = -5; c.showWeatherMoment(30) })
        dm.addItem(.separator())
        dm.addItem(info("Token energy"))
        dm.addItem(ClosureItem("  Real usage", on: c.forcedEnergy == nil) { c.forcedEnergy = nil })
        for (label, v) in [("  100% — fresh", 1.0), ("  45% — pacing", 0.45), ("  25% — tired", 0.25), ("  5% — exhausted", 0.05)] {
            dm.addItem(ClosureItem(label, on: c.forcedEnergy == v) { c.forcedEnergy = v; c.lastEnergyBucket = 3; c.energyChanged() })
        }
        dm.addItem(.separator())
        dm.addItem(info("Claude Code events"))
        dm.addItem(ClosureItem("  Prompt submitted") { c.hookEvent("prompt", [:]) })
        dm.addItem(ClosureItem("  Running Bash") { c.hookEvent("tool", ["tool_name": "Bash"]) })
        dm.addItem(ClosureItem("  Claude finished") { c.hookEvent("stop", [:]) })
        dm.addItem(ClosureItem("  Claude needs permission") { c.hookEvent("notify", ["message": "Claude needs your permission to use Bash"]) })
        demo.submenu = dm
        m.addItem(demo)

        m.addItem(ClosureItem("Sounds", on: !c.muted) { c.muted.toggle() })
        m.addItem(ClosureItem("Chatty", on: c.chatty) { c.chatty.toggle() })
        m.addItem(ClosureItem("Copy Claude Code hooks config") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(hooksJSON, forType: .string)
            c.say("Copied! Paste into ~/.claude/settings.json 📋")
        })
        m.addItem(.separator())
        m.addItem(ClosureItem("Quit Clawd") { NSApp.terminate(nil) })
        return m
    }
}

let app = NSApplication.shared
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    Snapshot.run(CommandLine.arguments[i + 1])
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of: "--snapshot-dir"), i + 1 < CommandLine.arguments.count {
    Snapshot.runDir(CommandLine.arguments[i + 1])
    exit(0)
}
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
