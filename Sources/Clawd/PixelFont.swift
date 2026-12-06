import AppKit

/// A tiny hand-drawn 5×7 bitmap font (with 1-row descenders). Emoji and other symbols are
/// rendered with the system font at ~9px and upscaled, so they get pixelated to match.
enum PixelFont {
    static let lineHeight = 10   // 7 rows + descender + spacing
    static let emojiSize = 10

    static let glyphs: [Character: [String]] = [
        "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
        "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
        "D": ["###..", "#..#.", "#...#", "#...#", "#...#", "#..#.", "###.."],
        "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
        "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
        "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
        "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
        "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
        "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
        "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
        "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
        "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
        "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
        "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
        "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
        "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
        "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
        "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
        "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
        "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
        "a": [".....", ".....", ".###.", "....#", ".####", "#...#", ".####"],
        "b": ["#....", "#....", "#.##.", "##..#", "#...#", "#...#", "####."],
        "c": [".....", ".....", ".###.", "#....", "#....", "#...#", ".###."],
        "d": ["....#", "....#", ".##.#", "#..##", "#...#", "#...#", ".####"],
        "e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###."],
        "f": ["..##.", ".#..#", ".#...", "###..", ".#...", ".#...", ".#..."],
        "g": [".....", ".....", ".####", "#...#", "#...#", ".####", "....#", ".###."],
        "h": ["#....", "#....", "#.##.", "##..#", "#...#", "#...#", "#...#"],
        "i": ["..#..", ".....", ".##..", "..#..", "..#..", "..#..", ".###."],
        "j": ["...#.", ".....", "..##.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
        "k": ["#....", "#....", "#..#.", "#.#..", "##...", "#.#..", "#..#."],
        "l": [".##..", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "m": [".....", ".....", "##.#.", "#.#.#", "#.#.#", "#.#.#", "#.#.#"],
        "n": [".....", ".....", "#.##.", "##..#", "#...#", "#...#", "#...#"],
        "o": [".....", ".....", ".###.", "#...#", "#...#", "#...#", ".###."],
        "p": [".....", ".....", "####.", "#...#", "#...#", "####.", "#....", "#...."],
        "q": [".....", ".....", ".####", "#...#", "#...#", ".####", "....#", "....#"],
        "r": [".....", ".....", "#.##.", "##..#", "#....", "#....", "#...."],
        "s": [".....", ".....", ".####", "#....", ".###.", "....#", "####."],
        "t": [".#...", ".#...", "###..", ".#...", ".#...", ".#..#", "..##."],
        "u": [".....", ".....", "#...#", "#...#", "#...#", "#..##", ".##.#"],
        "v": [".....", ".....", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "w": [".....", ".....", "#...#", "#...#", "#.#.#", "#.#.#", ".#.#."],
        "x": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
        "y": [".....", ".....", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
        "z": [".....", ".....", "#####", "...#.", "..#..", ".#...", "#####"],
        "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
        " ": ["...", "...", "...", "...", "...", "...", "..."],
        "!": ["#", "#", "#", "#", "#", ".", "#"],
        "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
        ".": [".", ".", ".", ".", ".", ".", "#"],
        ",": ["..", "..", "..", "..", "..", ".#", ".#", "#."],
        "'": ["#", "#", ".", ".", ".", ".", "."],
        "\"": ["#.#", "#.#", "...", "...", "...", "...", "..."],
        ":": [".", ".", "#", ".", ".", "#", "."],
        ";": ["..", "..", ".#", "..", "..", ".#", ".#", "#."],
        "-": ["....", "....", "....", "####", "....", "....", "...."],
        "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
        "(": ["..#", ".#.", "#..", "#..", "#..", ".#.", "..#"],
        ")": ["#..", ".#.", "..#", "..#", "..#", ".#.", "#.."],
        "[": ["##", "#.", "#.", "#.", "#.", "#.", "##"],
        "]": ["##", ".#", ".#", ".#", ".#", ".#", "##"],
        "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
        "%": ["##...", "##..#", "...#.", "..#..", ".#...", "#..##", "...##"],
        "#": [".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#."],
        "*": [".....", "..#..", "#.#.#", ".###.", "#.#.#", "..#..", "....."],
        "=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
        "<": ["...#", "..#.", ".#..", "#...", ".#..", "..#.", "...#"],
        ">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."],
        "~": [".....", ".....", ".#...", "#.#.#", "...#.", ".....", "....."],
        "_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
        "^": ["..#..", ".#.#.", "#...#", ".....", ".....", ".....", "....."],
        "&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
        "@": [".###.", "#...#", "....#", ".##.#", "#.#.#", "#.#.#", ".###."],
        "$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."],
        "°": [".##.", "#..#", "#..#", ".##.", "....", "....", "...."],
        "·": [".", ".", ".", "#", ".", ".", "."],
    ]

    static let substitutions: [Character: String] = [
        "…": "...", "×": "x", "–": "-", "—": "-", "’": "'", "‘": "'", "“": "\"", "”": "\"",
    ]

    private static var emojiCache: [Character: NSBitmapImageRep] = [:]

    private enum Token { case glyph(Character, Int), emoji(Character) }

    private static func width(_ tok: Token) -> Int {
        switch tok {
        case .glyph(_, let w): return w + 1
        case .emoji: return emojiSize + 1
        }
    }

    private static func tokens(_ s: String) -> [Token] {
        var out: [Token] = []
        for ch in s {
            if let sub = substitutions[ch] { out += tokens(sub); continue }
            if let g = glyphs[ch] { out.append(.glyph(ch, g[0].count)) }
            else if ch.isLetter, let up = glyphs[Character(ch.uppercased())] { out.append(.glyph(Character(ch.uppercased()), up[0].count)) }
            else if ch.unicodeScalars.allSatisfy({ $0.properties.isVariationSelector || $0.value == 0x200D }) { continue }
            else { out.append(.emoji(ch)) }
        }
        return out
    }

    /// Greedy word-wrap into lines of tokens no wider than maxWidth pixels.
    private static func layout(_ text: String, maxWidth: Int) -> [[Token]] {
        var lines: [[Token]] = []
        for para in text.components(separatedBy: "\n") {
            var line: [Token] = []
            var lineW = 0
            for word in para.split(separator: " ", omittingEmptySubsequences: false) {
                var toks = tokens(String(word))
                let wordW = toks.reduce(0) { $0 + width($1) }
                let spaceW = line.isEmpty ? 0 : 4
                if lineW + spaceW + wordW > maxWidth && !line.isEmpty {
                    lines.append(line); line = []; lineW = 0
                }
                if !line.isEmpty { line.append(.glyph(" ", 3)); lineW += 4 }
                // hard-break very long words
                while lineW + toks.reduce(0, { $0 + width($1) }) > maxWidth && !toks.isEmpty {
                    var w = lineW
                    var cut = 0
                    while cut < toks.count && w + width(toks[cut]) <= maxWidth { w += width(toks[cut]); cut += 1 }
                    if cut == 0 { cut = 1 }
                    line += toks.prefix(cut); lines.append(line); line = []; lineW = 0
                    toks.removeFirst(cut)
                }
                line += toks
                lineW += toks.reduce(0) { $0 + width($1) }
            }
            lines.append(line)
        }
        return lines
    }

    private static func emojiRep(_ ch: Character) -> NSBitmapImageRep? {
        if let r = emojiCache[ch] { return r }
        let n = emojiSize
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        rep.size = NSSize(width: n, height: n)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.cgContext.setShouldAntialias(false)
        ctx.cgContext.interpolationQuality = .none
        let s = NSAttributedString(string: String(ch), attributes: [
            .font: NSFont.systemFont(ofSize: 8.5), .foregroundColor: NSColor(white: 0.08, alpha: 1),
        ])
        let sz = s.size()
        s.draw(at: NSPoint(x: (CGFloat(n) - sz.width) / 2, y: (CGFloat(n) - sz.height) / 2 + 0.5))
        NSGraphicsContext.restoreGraphicsState()
        emojiCache[ch] = rep
        return rep
    }

    /// Renders text into a 1×-pixel bitmap (each pixel is later scaled up with no smoothing).
    static func render(_ text: String, maxWidth: Int, color: NSColor) -> NSBitmapImageRep? {
        let lines = layout(text, maxWidth: maxWidth)
        let widths = lines.map { $0.reduce(0) { $0 + width($1) } - 1 }
        let w = max(1, widths.max() ?? 1)
        let h = lines.count * lineHeight - 1
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        rep.size = NSSize(width: w, height: h)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.cgContext.setShouldAntialias(false)
        ctx.imageInterpolation = .none
        color.setFill()
        for (li, line) in lines.enumerated() {
            var x = (w - widths[li]) / 2
            let top = li * lineHeight
            for tok in line {
                switch tok {
                case .glyph(let ch, let gw):
                    if let rows = glyphs[ch] {
                        for (ry, row) in rows.enumerated() {
                            for (rx, c) in row.enumerated() where c == "#" {
                                NSRect(x: x + rx, y: h - 1 - (top + ry), width: 1, height: 1).fill()
                            }
                        }
                    }
                    x += gw + 1
                case .emoji(let ch):
                    if let e = emojiRep(ch) {
                        e.draw(in: NSRect(x: x, y: h - (top + emojiSize), width: emojiSize, height: emojiSize),
                               from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false,
                               hints: [.interpolation: NSImageInterpolation.none.rawValue])
                    }
                    x += emojiSize + 1
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
}

/// Small pixel-art sprites used for particles.
enum PixelSprite {
    static let heart = [
        ".RR.RR.",
        "RWRRRRR",
        "RRRRRRD",
        ".RRRRD.",
        "..RRD..",
        "...D...",
    ]

    /// Draws an 8-bit heart with its top-left at `p` (flipped view coords), `s` points per pixel.
    static func drawHeart(at p: CGPoint, scale s: CGFloat, alpha: CGFloat) {
        let colors: [Character: NSColor] = [
            "R": NSColor(srgbRed: 1, green: 0.31, blue: 0.48, alpha: alpha),
            "D": NSColor(srgbRed: 0.75, green: 0.13, blue: 0.3, alpha: alpha),
            "W": NSColor(white: 1, alpha: alpha),
        ]
        let x0 = (p.x / s).rounded() * s, y0 = (p.y / s).rounded() * s   // snap to the pixel grid
        for (r, row) in heart.enumerated() {
            for (c, ch) in row.enumerated() {
                guard let col = colors[ch] else { continue }
                col.setFill()
                NSRect(x: x0 + CGFloat(c) * s, y: y0 + CGFloat(r) * s, width: s, height: s).fill(using: .sourceOver)
            }
        }
    }
}

/// Chunky pixel-art speech bubble (notched corners, drop shadow, stair-step tail) with pixel-font text.
final class PixelBubble {
    private var bubbleCache: (text: String, rep: NSBitmapImageRep)?
    private let textScale: CGFloat = 2     // each text pixel becomes a 2×2 block
    private let B: CGFloat = 3             // bubble border block size

    /// Renders text with the 5×7 pixel font into a 1x bitmap, so scaling it up gives crisp chunky pixels.
    private func pixelText(_ text: String, maxWidth: CGFloat) -> NSBitmapImageRep? {
        if let c = bubbleCache, c.text == text { return c.rep }
        guard let rep = PixelFont.render(text, maxWidth: Int(maxWidth), color: NSColor(white: 0.08, alpha: 1)) else { return nil }
        bubbleCache = (text, rep)
        return rep
    }

    func draw(_ text: String, in bounds: NSRect, above bottomY: CGFloat, border: NSColor = NSColor(white: 0.08, alpha: 1)) {
        guard let rep = pixelText(text, maxWidth: floor((bounds.width - 30) / textScale)) else { return }
        func al(_ v: CGFloat) -> CGFloat { (v / B).rounded() * B }
        let tw = rep.size.width * textScale, th = rep.size.height * textScale
        let w = al(tw + 6 * B), h = al(th + 5 * B)
        let x = al((bounds.width - w) / 2)
        let y = al(max(B, bottomY - h - 3 * B))
        let ink = border
        let paper = NSColor(srgbRed: 1, green: 0.98, blue: 0.93, alpha: 1)

        func block(_ bx: CGFloat, _ by: CGFloat, _ bw: CGFloat, _ bh: CGFloat, _ c: NSColor) {
            c.setFill(); NSRect(x: bx, y: by, width: bw, height: bh).fill(using: .sourceOver)
        }
        func shape(_ ox: CGFloat, _ oy: CGFloat, fill: NSColor, border: NSColor) {
            // notched-corner pixel rectangle
            block(ox + B, oy + B, w - 2 * B, h - 2 * B, fill)
            block(ox + 2 * B, oy, w - 4 * B, B, border)
            block(ox + 2 * B, oy + h - B, w - 4 * B, B, border)
            block(ox, oy + 2 * B, B, h - 4 * B, border)
            block(ox + w - B, oy + 2 * B, B, h - 4 * B, border)
            for (cx, cy) in [(ox + B, oy + B), (ox + w - 2 * B, oy + B), (ox + B, oy + h - 2 * B), (ox + w - 2 * B, oy + h - 2 * B)] {
                block(cx, cy, B, B, border)
            }
        }
        // drop shadow, then bubble
        let shadow = NSColor(white: 0, alpha: 0.35)
        shape(x + B, y + B, fill: shadow, border: shadow)
        shape(x, y, fill: paper, border: ink)
        // stair-step tail
        let cx = al(bounds.midX), by = y + h
        block(cx - B, by - B, 2 * B, B, paper)
        block(cx - 2 * B, by - B, B, B, ink); block(cx + B, by - B, B, B, ink)
        block(cx - B, by, B, B, ink); block(cx, by, B, B, paper); block(cx + B, by, B, B, ink)
        block(cx, by + B, B, B, ink); block(cx + B, by + B, B, B, shadow); block(cx + 2 * B, by, B, B, shadow)
        // chunky text
        NSGraphicsContext.current?.imageInterpolation = .none
        rep.draw(in: NSRect(x: x + 3 * B, y: y + al(2.5 * B), width: tw, height: th),
                 from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none.rawValue])
    }
}
