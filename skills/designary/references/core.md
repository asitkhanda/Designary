# DesignaryCore

Shared types. `import DesignaryGlow` or `import DesignaryMicButton` re-exports all of it. Import `DesignaryCore` on its own only if you use nothing else.

## GlowPalette

`struct GlowPalette: Equatable, Hashable, Sendable`

| Member | Type | Notes |
| --- | --- | --- |
| `base` | `RGB` | Holds still along the edge |
| `accent1` … `accent4` | `RGB` | Exactly four |
| `accents` | `[RGB]` | The four accents, in order |
| `isLight` | `Bool` | `base.luma > GlowPalette.lightLumaThreshold` |
| `ink` | `Color` | Near-black (white 0.08) on a light base, white otherwise |
| `GlowPalette.lightLumaThreshold` | `Double` | `0.42` |

Initialisers (all take exactly four accents as a tuple):

```swift
GlowPalette(base: RGB, accents: (RGB, RGB, RGB, RGB))
GlowPalette(base: UInt32, accents: (UInt32, UInt32, UInt32, UInt32))   // 0xRRGGBB
GlowPalette(base: Color, accents: (Color, Color, Color, Color))        // colours read in sRGB, light-mode appearance
```

Presets: `.blue`, `.green`, `.yellow`, `.orange`, `.red`, `.berry`; `GlowPalette.presets` lists them in that order. Only `.yellow` is light.

Example:

```swift
let violet = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))
```

## RGB

`struct RGB: Equatable, Hashable, Sendable` with `r`, `g`, `b` in 0...255.

`init(_ hex: UInt32)`, `init(r:g:b:)`, `init(_ color: Color)`, `color(_ a: Double = 1) -> Color`, `mix(_:_:)`, `lighter(_:)`, `darker(_:)`, `luma`.

## VoiceTrace

`final class VoiceTrace: @unchecked Sendable`. Keeps the last 3 seconds (`VoiceTrace.span`) of loudness and pitch. Safe to push from an audio thread; drawing reads it without invalidating views. Create one and keep it (`@State private var trace = VoiceTrace()`).

| Member | Notes |
| --- | --- |
| `init()` | |
| `push(level: Double, hz: Double?, at t: Double)` | `level` 0...1. `hz` is `nil` when there is no clear pitch. `t` is seconds on a clock you keep using; use `CACurrentMediaTime()` |
| `reset()` | Clears history; call when listening stops |
| `reading(age: Double, now: Double) -> (pitch: Double, energy: Double)` | The reading `age` seconds ago |
| `simulate(at t: Double)` | Pushes a made-up voice at most every 40 ms |
| `static simulatedLevel(at t: Double) -> Double` | Loudness 0...1 of the made-up voice |

Pitch is stored relative to the speaker's own usual pitch (learned slowly), so no calibration is needed. A reading with `level` <= 0.08 is treated as unvoiced.

## PitchDetector

`struct PitchDetector: Sendable`. Normalised-square-difference (McLeod) pitch detector; works at any sample rate.

```swift
init(sampleRate: Double = 16000, minHz: Double = 80, maxHz: Double = 350, window: Int? = nil,
     silenceFloor: Float = 1e-6, clarity: Float = 0.6)
func hz(_ x: [Float]) -> Double?
```

- Always pass the real sample rate: `PitchDetector(sampleRate: format.sampleRate)`.
- `window` defaults to 48 ms of samples, raised if needed so one period at `minHz` fits. Read it back as `detector.window`. `hz` returns `nil` for buffers shorter than that, and the tap's `bufferSize` is only a hint, so keep a rolling window of the last `detector.window` samples (see `SampleWindow` below). Full guide: [docs/pitch-detection.md](../../../docs/pitch-detection.md).
- Preconditions (the initialiser traps otherwise): `sampleRate > 0`, `minHz > 0`, `maxHz > minHz`, `maxHz < sampleRate / 4`.
- Returns `nil` for silence, breath, hiss and consonants.

## LevelFollower

`final class LevelFollower`: smooths a level frame by frame, quick to rise and slower to fall. `step(target: Double, now: Double) -> Double`, `value`. `MicButton` already uses one; you do not need it.

## Motion

`enum Motion`: `span` (0.9), `timeline` (1.3 s forward), `reverseSpeed` (1.1, the reverse is `timeline / reverseSpeed`), and easing helpers `clamp01`, `inOut2`, `inOut3`, `out2`, `ss`, `at`, `lerp`. Only needed when driving `progress` yourself: animate it linearly over `Motion.timeline` seconds to match the built-in timing.

## effectClock

`View.effectClock(_ time: Double?)` sets `EnvironmentValues.effectClock`. With a value, every Designary effect below it is frozen at that time in seconds; `nil` (default) follows real time. Use it for snapshot tests and screenshots.

## Full microphone example

Create `VoiceInput` once and share its `trace` with the glow. Needs `NSMicrophoneUsageDescription`. More on pitch: [docs/pitch-detection.md](../../../docs/pitch-detection.md).

```swift
import AVFoundation
import SwiftUI
import DesignaryGlow

/// Keeps the most recent samples, so a pitch can be found even when the system delivers small buffers.
final class SampleWindow: @unchecked Sendable {
    private var samples: [Float] = []
    private let capacity: Int
    private let lock = NSLock()

    init(capacity: Int) { self.capacity = capacity }

    func append(_ new: UnsafeBufferPointer<Float>) -> [Float] {
        lock.lock(); defer { lock.unlock() }
        samples.append(contentsOf: new)
        if samples.count > capacity { samples.removeFirst(samples.count - capacity) }
        return samples
    }
}

@MainActor @Observable
final class VoiceInput {
    let trace = VoiceTrace()
    private(set) var level = 0.0
    private let engine = AVAudioEngine()

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // Always the real sample rate: the detector works at any rate, but not at the wrong one.
        let detector = PitchDetector(sampleRate: format.sampleRate)
        let recent = SampleWindow(capacity: detector.window)
        let trace = trace
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let fresh = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
            let rms = (fresh.reduce(0) { $0 + $1 * $1 } / Float(max(1, fresh.count))).squareRoot()
            let level = min(1, Double(rms) * 8)
            // `hz` returns nil until `recent` holds a full window (48 ms), then whenever the sound is not clearly voiced.
            trace.push(level: level, hz: detector.hz(recent.append(fresh)), at: CACurrentMediaTime())
            Task { @MainActor in self?.level = level }
        }
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        trace.reset()
        level = 0
    }
}

struct VisualiserMicrophoneScreen: View {
    @State private var input = VoiceInput()
    @State private var isListening = false
    private let palette = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: palette, trace: input.trace, isListening: isListening, height: 280)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            Button(isListening ? "Stop" : "Listen") {
                isListening.toggle()
                if isListening { try? input.start() } else { input.stop() }
            }
            .buttonStyle(.borderedProminent)
            .padding(.bottom, 40)
        }
    }
}
```
