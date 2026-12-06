import AppKit
import Foundation
import IOKit.ps

// MARK: - Weather (wttr.in, no API key). Location defaults to San Francisco;
// override with `defaults write dev.screenmate.clawd location "Oakland"` (or the Clawd binary's domain).

enum WeatherKind: String, CaseIterable {
    case clear, cloudy, fog, rain, storm, snow, unknown
}

struct Weather {
    var kind: WeatherKind = .unknown
    var tempC: Int? = nil
    var desc: String = ""
    var place: String = ""
}

enum WeatherService {
    static func fetch(_ done: @escaping (Weather?) -> Void) {
        let place = UserDefaults.standard.string(forKey: "location") ?? "San Francisco"
        let q = place.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "San%20Francisco"
        guard let url = URL(string: "https://wttr.in/\(q)?format=j1") else { return done(nil) }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.setValue("curl/8.0", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            var result: Weather?
            if let data,
               let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let cur = (j["current_condition"] as? [[String: Any]])?.first {
                var w = Weather()
                w.tempC = Int(cur["temp_C"] as? String ?? "")
                w.desc = ((cur["weatherDesc"] as? [[String: Any]])?.first?["value"] as? String ?? "")
                    .trimmingCharacters(in: .whitespaces)
                w.kind = kind(for: Int(cur["weatherCode"] as? String ?? "") ?? 0)
                w.place = place
                result = w
            }
            DispatchQueue.main.async { done(result) }
        }.resume()
    }

    static func kind(for code: Int) -> WeatherKind {
        switch code {
        case 113: return .clear
        case 116, 119, 122: return .cloudy
        case 143, 248, 260: return .fog
        case 200, 386, 389, 392, 395: return .storm
        case 179, 182, 185, 227, 230, 317...338, 350, 362...377: return .snow
        case 176, 263, 266, 281, 284, 293...314, 353...359: return .rain
        default: return .cloudy
        }
    }
}

// MARK: - Claude Code monitor (reads ~/.claude/projects/**/*.jsonl locally)

struct ClaudeStatus {
    var tokens5h: Double = 0       // est. tokens used in rolling 5h window
    var oldestInWindow: Date? = nil
    var tokensToday: Double = 0
    var lastWrite: Date? = nil     // last time any transcript changed
    var project: String? = nil
    var lastTool: String? = nil
}

final class ClaudeMonitor {
    struct Entry { let time: Date; let tokens: Double; let id: String }

    private var cache: [URL: (Date, [Entry])] = [:]
    private let root = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/projects", isDirectory: true)
    private let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private let isoPlain = ISO8601DateFormatter()

    private func files(since: Date) -> [(URL, Date)] {
        guard let en = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]) else { return [] }
        var out: [(URL, Date)] = []
        for case let url as URL in en where url.pathExtension == "jsonl" {
            if let m = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
               m >= since {
                out.append((url, m))
            }
        }
        return out
    }

    private func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        return isoFrac.date(from: s) ?? isoPlain.date(from: s)
    }

    /// Sum of input + cache-creation + output tokens per unique API message.
    func usage(window: TimeInterval = 5 * 3600) -> (tokens: Double, oldest: Date?, today: Double) {
        let now = Date()
        let dayStart = Calendar.current.startOfDay(for: now)
        let since = min(now.addingTimeInterval(-window), dayStart)
        var seen = Set<String>()
        var total = 0.0, today = 0.0
        var oldest: Date?
        for (url, m) in files(since: since) {
            let entries: [Entry]
            if let c = cache[url], c.0 == m { entries = c.1 } else {
                entries = parse(url)
                cache[url] = (m, entries)
            }
            for e in entries where e.time >= since {
                guard seen.insert(e.id).inserted else { continue }
                if e.time >= dayStart { today += e.tokens }
                if e.time >= now.addingTimeInterval(-window) {
                    total += e.tokens
                    if oldest == nil || e.time < oldest! { oldest = e.time }
                }
            }
        }
        return (total, oldest, today)
    }

    private func parse(_ url: URL) -> [Entry] {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return [] }
        let marker = Data("\"usage\"".utf8)
        var out: [Entry] = []
        for line in data.split(separator: UInt8(ascii: "\n")) where line.range(of: marker) != nil {
            guard let j = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                  let msg = j["message"] as? [String: Any],
                  let u = msg["usage"] as? [String: Any],
                  let t = date(j["timestamp"] as? String) else { continue }
            func n(_ k: String) -> Double { (u[k] as? NSNumber)?.doubleValue ?? 0 }
            let tokens = n("input_tokens") + n("cache_creation_input_tokens") + n("output_tokens")
            let id = (msg["id"] as? String ?? UUID().uuidString) + (j["requestId"] as? String ?? "")
            out.append(Entry(time: t, tokens: tokens, id: id))
        }
        return out
    }

    /// Cheap check: which transcript changed most recently, and what is it doing.
    func activity() -> (last: Date?, project: String?, tool: String?) {
        let recent = files(since: Date().addingTimeInterval(-600))
        guard let (url, m) = recent.max(by: { $0.1 < $1.1 }) else { return (nil, nil, nil) }
        var project: String?
        var tool: String?
        if let h = try? FileHandle(forReadingFrom: url) {
            defer { try? h.close() }
            let size = (try? h.seekToEnd()) ?? 0
            try? h.seek(toOffset: size > 32_768 ? size - 32_768 : 0)
            let data = (try? h.readToEnd()) ?? Data()
            var sawAssistant = false
            for line in data.split(separator: UInt8(ascii: "\n")).reversed() {
                guard let j = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else { continue }
                if project == nil, let cwd = j["cwd"] as? String {
                    project = (cwd as NSString).lastPathComponent
                }
                if !sawAssistant, j["type"] as? String == "assistant" {
                    sawAssistant = true
                    if let content = (j["message"] as? [String: Any])?["content"] as? [[String: Any]] {
                        tool = content.last(where: { $0["type"] as? String == "tool_use" })?["name"] as? String
                    }
                }
                if project != nil && sawAssistant { break }
            }
        }
        return (m, project, tool)
    }
}

// MARK: - Mac status

struct MacStatus {
    var battery: Int? = nil
    var charging = false
    var load: Double = 0        // 1-min load / cores
    var idle: Double = 0        // seconds since last input
    var frontApp: String? = nil
}

enum MacSensors {
    static func read() -> MacStatus {
        var s = MacStatus()
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in list {
                guard let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                      let cur = d[kIOPSCurrentCapacityKey] as? Int,
                      let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
                s.battery = cur * 100 / max
                s.charging = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            }
        }
        var avg = [Double](repeating: 0, count: 3)
        if getloadavg(&avg, 3) > 0 {
            s.load = avg[0] / Double(max(1, ProcessInfo.processInfo.activeProcessorCount))
        }
        if let any = CGEventType(rawValue: ~0) {
            s.idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
        }
        s.frontApp = NSWorkspace.shared.frontmostApplication?.localizedName
        return s
    }
}

// MARK: - Window surfaces Clawd can stand on (title bars!)

struct Surface {
    var y: CGFloat          // cocoa (bottom-left origin) y of the walkable edge
    var minX: CGFloat
    var maxX: CGFloat
    var isWindow: Bool
    var cgRect: CGRect      // window rect in CG coords (for occlusion)
    var index: Int          // z-order (0 = frontmost)
}

enum SurfaceScanner {
    static func scan() -> (surfaces: [Surface], windowRects: [CGRect]) {
        var out: [Surface] = []
        for s in NSScreen.screens {
            let v = s.visibleFrame
            out.append(Surface(y: v.minY, minX: s.frame.minX, maxX: s.frame.maxX,
                               isWindow: false, cgRect: .zero, index: Int.max))
        }
        guard let primaryH = NSScreen.screens.first?.frame.height,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else {
            return (out, [])
        }
        let me = getpid()
        var rects: [CGRect] = []
        for w in info {
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  (w[kCGWindowOwnerPID as String] as? Int32) != me,
                  ((w[kCGWindowAlpha as String] as? Double) ?? 1) > 0.1,
                  let bd = w[kCGWindowBounds as String] as? [String: Any],
                  let r = CGRect(dictionaryRepresentation: bd as CFDictionary),
                  r.width > 160, r.height > 80 else { continue }
            let topY = primaryH - r.minY
            let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: r.midX, y: topY - 5)) }
            let idx = rects.count
            rects.append(r)
            if let screen, topY < screen.visibleFrame.maxY - 4 {
                out.append(Surface(y: topY, minX: r.minX + 10, maxX: r.maxX - 10,
                                   isWindow: true, cgRect: r, index: idx))
            }
        }
        return (out, rects)
    }
}
