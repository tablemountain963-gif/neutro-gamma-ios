import Foundation
import AVFoundation
import CoreHaptics
import UIKit

/// Audio follows the mute toggle. Haptics stay on unless Settings turns them off.
@MainActor
final class FeedbackEngine {
    static let shared = FeedbackEngine()

    var isMuted = false
    var hapticsEnabled = true
    private var engine: CHHapticEngine?
    private var lastProximity: [String: Date] = [:]
    private var lastScrub = Date.distantPast
    private let player = AVAudioPlayerNode()
    private let audio = AVAudioEngine()
    private var audioReady = false

    private init() {}

    func selection() {
        guard hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func scrub() {
        guard hapticsEnabled else { return }
        let now = Date()
        guard now.timeIntervalSince(lastScrub) > 0.045 else { return }
        lastScrub = now
        let gen = UIImpactFeedbackGenerator(style: .rigid)
        gen.impactOccurred(intensity: 0.45)
    }

    func tap() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func flowEvent() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func flipCross(intoPositive: Bool) {
        if hapticsEnabled {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }
        }
        chime(ascending: intoPositive)
    }

    func proximity(key: String) {
        let now = Date()
        if let last = lastProximity[key], now.timeIntervalSince(last) < 180 { return }
        lastProximity[key] = now
        triplePulse()
        tickTone()
    }

    func staleWarning() {
        guard hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    private func triplePulse() {
        guard hapticsEnabled else { return }
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            return
        }
        do {
            if engine == nil {
                engine = try CHHapticEngine()
                try engine?.start()
            }
            var events: [CHHapticEvent] = []
            for i in 0..<3 {
                let t = CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.7),
                ], relativeTime: Double(i) * 0.08)
                events.append(t)
            }
            let pattern = try CHHapticPattern(events: events, parameters: [])
            try engine?.makePlayer(with: pattern).start(atTime: 0)
        } catch {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
    }

    private func prepareAudio() {
        guard !audioReady else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)
            audio.attach(player)
            audio.connect(player, to: audio.mainMixerNode, format: nil)
            try audio.start()
            audioReady = true
        } catch {
            audioReady = false
        }
    }

    private func chime(ascending: Bool) {
        guard !isMuted else { return }
        let freqs: [Double] = ascending ? [660, 990] : [440, 294]
        playTones(freqs, duration: 0.09, gap: 0.04)
    }

    private func tickTone() {
        guard !isMuted else { return }
        playTones([880], duration: 0.04, gap: 0)
    }

    private func playTones(_ freqs: [Double], duration: Double, gap: Double) {
        prepareAudio()
        guard audioReady else { return }
        let sampleRate = 44_100.0
        let total = freqs.reduce(0) { $0 + duration + gap }
        let frames = Int(sampleRate * total)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audio.mainMixerNode.outputFormat(forBus: 0), frameCapacity: AVAudioFrameCount(frames)) else { return }
        buffer.frameLength = AVAudioFrameCount(frames)
        let channels = Int(buffer.format.channelCount)
        var cursor = 0
        for freq in freqs {
            let n = Int(sampleRate * duration)
            for i in 0..<n where cursor + i < frames {
                let env = sin(Double.pi * Double(i) / Double(max(n, 1)))
                let sample = Float(sin(2 * Double.pi * freq * Double(i) / sampleRate) * 0.25 * env)
                for c in 0..<channels { buffer.floatChannelData?[c][cursor + i] = sample }
            }
            cursor += n + Int(sampleRate * gap)
        }
        player.scheduleBuffer(buffer, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }
}
