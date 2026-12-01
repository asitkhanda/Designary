import Foundation

/// Easing and staging helpers. `p` runs 0 (ready) to 1 (listening) across `timeline` seconds, and each part of the
/// animation takes its own slice of it.
public enum Motion {
    /// The length the stages are laid out against, in design seconds.
    public static let span = 0.9
    /// How long the whole forward transition takes, in seconds.
    public static let timeline = 1.3
    /// The reverse transition runs this much faster than the forward one.
    public static let reverseSpeed = 1.1

    public static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
    public static func inOut2(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
    public static func inOut3(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
    public static func out2(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
    public static func ss(_ p: Double, _ a: Double, _ b: Double) -> Double {
        let x = clamp01((p - a) / (b - a))
        return x * x * (3 - 2 * x)
    }
    /// Progress 0 to 1 of a step that starts `start` seconds into the timeline and lasts `dur` seconds.
    public static func at(_ p: Double, _ start: Double, _ dur: Double) -> Double { clamp01((p * span - start) / dur) }
    public static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
}

/// Smooths the microphone level a frame at a time: quick to rise with the voice, slower to fall.
/// It is a reference type so drawing code can advance it without triggering view updates.
public final class LevelFollower: @unchecked Sendable {
    public private(set) var value = 0.0
    private var last = 0.0

    public init() {}

    public func step(target: Double, now: Double) -> Double {
        if now == last { return value }
        let dt = min(0.05, max(0.001, now - last))
        last = now
        let k = 1 - exp(-dt * (target > value ? 16 : 4.5))
        value += (target - value) * k
        return value
    }
}
