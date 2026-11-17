import AVFoundation

/// A short synthesized wooden knock played on every tap. It goes to the
/// default output device, so call apps that share system audio pick it up.
final class KnockSound {
    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [AVAudioPCMBuffer] = []
    private var nextPlayer = 0

    init() {
        buffers = [0.94, 1.0, 1.06].compactMap { makeKnock(pitch: $0) }
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
    }

    func play(volume: Float) {
        guard let buffer = buffers.randomElement() else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil)
        player.play()
    }

    private func makeKnock(pitch: Double) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let frames = AVAudioFrameCount(sampleRate * 0.12)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames

        var peak: Float = 0
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let body = sin(2 * .pi * 170 * pitch * t) * exp(-t * 38)
                + 0.6 * sin(2 * .pi * 410 * pitch * t) * exp(-t * 60)
                + 0.25 * sin(2 * .pi * 1150 * pitch * t) * exp(-t * 120)
            let click = Double.random(in: -1...1) * exp(-t * 700) * 0.5
            let attack = min(1, t / 0.001)
            let sample = Float((body + click) * attack)
            out[i] = sample
            peak = max(peak, abs(sample))
        }
        if peak > 0 {
            for i in 0..<Int(frames) { out[i] *= 0.9 / peak }
        }
        return buffer
    }
}
