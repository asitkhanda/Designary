import Accelerate
import Foundation

/// Finds the pitch of a short stretch of speech, using the normalised square difference (McLeod's method):
/// a voiced sound repeats itself, so the signal matches a copy of itself shifted by one period.
///
/// Works at any sample rate. The defaults suit speech: 80 to 350 Hz, and a window of about 48 ms.
public struct PitchDetector: Sendable {
    public let sampleRate: Double
    public let minHz: Double
    public let maxHz: Double
    /// Samples analysed per call (the most recent ones of the buffer given to `hz`).
    public let window: Int
    /// Mean square below which a window is treated as silence.
    public let silenceFloor: Float
    /// How strongly periodic the sound must be to count as voiced, 0 to 1.
    public let clarity: Float

    private let minLag: Int
    private let maxLag: Int

    /// - Parameters:
    ///   - sampleRate: Sample rate of the buffers passed to `hz`, in Hz.
    ///   - minHz: Lowest pitch to look for.
    ///   - maxHz: Highest pitch to look for.
    ///   - window: Samples analysed per call. Defaults to 48 ms of audio, raised if needed so a period at `minHz` fits.
    public init(sampleRate: Double = 16000, minHz: Double = 80, maxHz: Double = 350, window: Int? = nil,
                silenceFloor: Float = 1e-6, clarity: Float = 0.6) {
        precondition(sampleRate > 0 && minHz > 0 && maxHz > minHz && maxHz < sampleRate / 4, "invalid pitch range")
        self.sampleRate = sampleRate
        self.minHz = minHz
        self.maxHz = maxHz
        self.silenceFloor = silenceFloor
        self.clarity = clarity
        minLag = max(2, Int((sampleRate / maxHz).rounded()))
        maxLag = Int((sampleRate / minHz).rounded())
        // Every lag tried, up to maxLag + 1, must stay inside the window with at least one period left to compare.
        self.window = max(window ?? Int((sampleRate * 0.048).rounded()), 2 * maxLag + 2)
    }

    /// The pitch in Hz, or nil when the sound is not clearly voiced (silence, breath, hiss, consonants).
    public func hz(_ x: [Float]) -> Double? {
        guard x.count >= window else { return nil }
        let s = Array(x.suffix(window))
        let n = window - (maxLag + 1)
        var energy: Float = 0
        vDSP_svesq(s, 1, &energy, vDSP_Length(window))
        guard energy / Float(window) > silenceFloor else { return nil }

        // Running sums of squares, so the energy at each lag is two lookups.
        var cum = [Float](repeating: 0, count: window + 1)
        for i in 0..<window { cum[i + 1] = cum[i] + s[i] * s[i] }

        var nsdf = [Float](repeating: 0, count: maxLag + 2)
        s.withUnsafeBufferPointer { p in
            for lag in minLag - 1...maxLag + 1 {
                var m: Float = 0
                vDSP_dotpr(p.baseAddress!, 1, p.baseAddress! + lag, 1, &m, vDSP_Length(n))
                let e = cum[n] + (cum[n + lag] - cum[lag])
                nsdf[lag] = e > 0 ? 2 * m / e : 0
            }
        }

        // The first clear peak, not the tallest, so a pitch is not mistaken for its octave below.
        var best: Float = 0
        for lag in minLag...maxLag where nsdf[lag] > nsdf[lag - 1] && nsdf[lag] >= nsdf[lag + 1] { best = max(best, nsdf[lag]) }
        guard best > clarity else { return nil }
        for lag in minLag...maxLag where nsdf[lag] > nsdf[lag - 1] && nsdf[lag] >= nsdf[lag + 1] && nsdf[lag] >= 0.88 * best {
            // Parabola through the peak and its neighbours, for a fraction of a sample.
            let a = nsdf[lag - 1], b = nsdf[lag], c = nsdf[lag + 1]
            let d = a - 2 * b + c
            let shift = d == 0 ? 0 : Double(0.5 * (a - c) / d)
            return sampleRate / (Double(lag) + max(-1, min(1, shift)))
        }
        return nil
    }
}
