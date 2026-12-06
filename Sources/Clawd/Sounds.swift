import AVFoundation

/// Custom sound effects (keyboard typing loop while working, a falling "whoosh" when dropped).
/// Looks in the .app's Resources/sounds first, then the repo's Resources/sounds (for `swift run`).
final class Sounds {
    private var typing: AVAudioPlayer?
    private var falling: AVAudioPlayer?
    private var hurt: AVAudioPlayer?

    init() {
        typing = load("typing")
        typing?.numberOfLoops = -1
        typing?.volume = 0.35
        falling = load("falling")
        falling?.volume = 0.8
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
