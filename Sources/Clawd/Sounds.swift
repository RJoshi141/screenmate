import AVFoundation

/// Custom sound effects (keyboard typing loop while working, a falling "whoosh" when dropped).
/// Looks in the .app's Resources/sounds first, then the repo's Resources/sounds (for `swift run`).
final class Sounds {
    private var typing: AVAudioPlayer?
    private var falling: AVAudioPlayer?
    private var hurt: AVAudioPlayer?
    private var landing: AVAudioPlayer?

    init() {
        typing = load("typing")
        typing?.numberOfLoops = -1
        typing?.volume = 0.35
        falling = load("falling")
        falling?.volume = 0.25
        landing = try? AVAudioPlayer(data: Self.landingWAV())
        landing?.enableRate = true
        landing?.prepareToPlay()
        if landing == nil { NSLog("Clawd: could not create landing sound") }
        hurt = load("hurt")
        hurt?.volume = 0.8
    }

    private func load(_ name: String) -> AVAudioPlayer? {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/sounds")
        let dirs = [Bundle.main.resourceURL?.appendingPathComponent("sounds"), repo].compactMap { $0 }
        for d in dirs {
            let url = d.appendingPathComponent("\(name).mp3")
            if FileManager.default.fileExists(atPath: url.path), let p = try? AVAudioPlayer(contentsOf: url) {
                p.prepareToPlay()
                return p
            }
        }
        NSLog("Clawd: sound \(name).mp3 not found")
        return nil
    }

    func setTyping(_ on: Bool) {
        guard let p = typing else { return }
        if on && !p.isPlaying {
            p.currentTime = Double.random(in: 0..<max(0.1, p.duration - 1))
            p.volume = 0.35
            p.play()
        } else if !on && p.isPlaying {
            p.pause()
        }
    }

    /// 8-bit thump; `strength` 0...1 scales volume and lowers the pitch for big drops.
    func playLanding(strength: Double) {
        guard let p = landing else { return }
        p.stop()
        p.currentTime = 0
        p.volume = Float(0.15 + 0.35 * min(1, max(0, strength)))
        p.rate = Float(1.15 - 0.3 * min(1, strength) + Double.random(in: -0.06...0.06))
        p.play()
    }

    /// Synthesizes a short chiptune landing "thump": a square wave sweeping down
    /// from ~260Hz to ~80Hz with a noise burst at the start, as a 16-bit mono WAV.
    static func landingWAV() -> Data {
        let rate = 22_050, dur = 0.11
        let n = Int(Double(rate) * dur)
        var samples = [Int16](repeating: 0, count: n)
        var phase = 0.0
        var seed: UInt32 = 12345
        for i in 0..<n {
            let u = Double(i) / Double(n)
            let freq = 260 * pow(80.0 / 260.0, u)
            phase += freq / Double(rate)
            let square = phase.truncatingRemainder(dividingBy: 1) < 0.5 ? 1.0 : -1.0
            seed = seed &* 1_103_515_245 &+ 12345
            let noise = (Double(seed >> 16 & 0x7fff) / 16_384 - 1) * max(0, 1 - u * 6)
            let env = pow(1 - u, 2.2)
            let v = (square * 0.55 + noise * 0.45) * env
            samples[i] = Int16(max(-1, min(1, v)) * 20_000)
        }
        var d = Data()
        func u32(_ x: UInt32) { var v = x.littleEndian; d.append(Data(bytes: &v, count: 4)) }
        func u16(_ x: UInt16) { var v = x.littleEndian; d.append(Data(bytes: &v, count: 2)) }
        d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + n * 2))
        d.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(n * 2))
        for smp in samples { u16(UInt16(bitPattern: smp)) }
        return d
    }

    func playHurt() {
        guard let p = hurt else { return }
        p.currentTime = 0
        p.play()
    }

    func playFalling() {
        guard let p = falling else { return }
        p.currentTime = 0
        p.play()
    }
}
