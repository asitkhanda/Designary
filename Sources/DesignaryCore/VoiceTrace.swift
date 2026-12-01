import Foundation

/// The recent history of the voice: how loud it was, and how high or low it was against the speaker's own usual pitch.
/// The glow's edge draws this as a wave that scrolls by. It is a reference type, safe to write from an audio callback and
/// read every frame by drawing code, so it does not trigger view updates.
public final class VoiceTrace: @unchecked Sendable {
    public struct Sample: Sendable { public var t: Double; public var pitch: Double; public var energy: Double }

    /// Seconds of history that fit across the edge.
    public static let span = 3.0

    private let lock = NSLock()
    private var samples: [Sample] = []
    private var center: Double?
    private var pitch = 0.0
    private var energy = 0.0
    private var lastSimulated = 0.0

    public init() {}

    /// Adds a reading. `level` is 0 to 1; `hz` is nil when there is no clear pitch.
    public func push(level: Double, hz: Double?, at t: Double) {
        lock.lock(); defer { lock.unlock() }
        // Loudness rises quickly and falls gently, so a word reads as one swell.
        energy += (level - energy) * (level > energy ? 0.7 : 0.18)
        if let hz, level > 0.08 {
            let st = 12 * log2(hz / 100)
            // The usual pitch is learned as the voice goes, slowly, so the wave shows movement around the speaker's own middle.
            center = center.map { $0 + (st - $0) * 0.015 } ?? st
            let rel = max(-1, min(1, (st - (center ?? st)) / 4))
            pitch += (rel - pitch) * 0.55
        } else {
            // No pitch to follow (a pause, a consonant): settle back to the middle.
            pitch *= 0.88
        }
        samples.append(Sample(t: t, pitch: pitch, energy: energy))
        let cutoff = t - Self.span - 0.5
        if let i = samples.firstIndex(where: { $0.t >= cutoff }), i > 0 { samples.removeFirst(i) }
    }

    public func reset() {
        lock.lock(); defer { lock.unlock() }
        samples.removeAll()
        center = nil
        pitch = 0
        energy = 0
    }

    /// The reading `age` seconds ago, as of time `now`.
    public func reading(age: Double, now: Double) -> (pitch: Double, energy: Double) {
        lock.lock(); defer { lock.unlock() }
        let t = now - age
        guard let first = samples.first, let last = samples.last else { return (0, 0) }
        if t <= first.t { return (first.pitch, first.energy) }
        if t >= last.t { return (last.pitch, last.energy) }
        var lo = 0, hi = samples.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if samples[mid].t <= t { lo = mid } else { hi = mid }
        }
        let a = samples[lo], b = samples[hi]
        let k = (t - a.t) / max(1e-6, b.t - a.t)
        return (a.pitch + (b.pitch - a.pitch) * k, a.energy + (b.energy - a.energy) * k)
    }

    /// A made-up voice that rises and falls like speech, to show the effect without a microphone (demos, previews,
    /// the website). Call it every frame with the current time; it pushes at most one reading per 40 ms.
    public func simulate(at t: Double) {
        lock.lock()
        let due = t - lastSimulated >= 0.04
        if due { lastSimulated = t }
        lock.unlock()
        guard due else { return }
        let level = Self.simulatedLevel(at: t)
        // A rising-falling contour inside each phrase, like a question or a stressed word.
        let st = 3.5 * sin(t * 2.3) + 2 * sin(t * 5.1 + 1)
        push(level: level, hz: level > 0.2 ? 130 * pow(2, st / 12) : nil, at: t)
    }

    /// The loudness (0 to 1) of the made-up voice at time `t`.
    public static func simulatedLevel(at t: Double) -> Double {
        let phrase = pow(max(0, sin(t * 0.9)) * max(0, sin(t * 0.37 + 1)), 0.5)
        let syl = 0.5 + 0.5 * sin(t * 7)
        return min(1, 0.1 + phrase * (0.3 + 0.7 * syl * syl))
    }
}
