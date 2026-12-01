# Pitch detection

`PitchDetector` (in `DesignaryCore`) finds the pitch of a short stretch of speech. The glow uses it to colour the voice wave: low voices lean toward the palette's first accent, high voices toward the last. You can also use it on its own.

It uses McLeod's normalised square difference method: a voiced sound repeats itself, so the signal matches a copy of itself shifted by one period. It works at any sample rate.

## Do you need it?

Only for the real-microphone glow. If you push `hz: nil` every time, the glow still shows loudness; the pitch just never moves its colours. With `simulate: true` you do not need it at all.

## The three things to get right

1. **Use the real sample rate.** `PitchDetector(sampleRate: format.sampleRate)`. The default is 16 000 Hz, which is wrong for most iOS input formats (44 100 or 48 000). A wrong rate reports the wrong pitch.
2. **Give it enough samples.** `hz(_:)` analyses the last `detector.window` samples and returns `nil` if you pass fewer. The window is 48 ms by default (2304 samples at 48 kHz). The `bufferSize` you pass to `installTap` is only a hint, so the system may deliver smaller buffers. Keep a rolling window of the most recent `detector.window` samples and pass that, as the example below does.
3. **Expect `nil`.** `hz` returns `nil` for silence, breath, hiss and consonants, and for any sound that is not clearly voiced. Pass that `nil` straight to `trace.push`; the trace settles back to the speaker's middle pitch on its own.

## Parameters

```swift
PitchDetector(sampleRate: Double = 16000, minHz: Double = 80, maxHz: Double = 350, window: Int? = nil,
              silenceFloor: Float = 1e-6, clarity: Float = 0.6)
func hz(_ x: [Float]) -> Double?
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `sampleRate` | 16000 | Sample rate of the samples you pass, in Hz |
| `minHz`, `maxHz` | 80, 350 | Range searched. Covers most speaking voices; widen it for singing |
| `window` | 48 ms of samples | Samples analysed per call. Raised automatically so one period at `minHz` fits |
| `silenceFloor` | 1e-6 | Mean square energy below which the window counts as silence |
| `clarity` | 0.6 | How strongly periodic the sound must be to count as voiced, 0 to 1. Raise it to reject more noise, lower it to accept more |

The initialiser stops the program (a precondition) unless `sampleRate > 0`, `minHz > 0`, `maxHz > minHz` and `maxHz < sampleRate / 4`.

`hz` takes `[Float]` samples in -1...1, mono. For a multichannel format, pass one channel.

## What you get back

A frequency in Hz, refined to a fraction of a sample, or `nil`. Sounds one octave off are avoided by taking the first clear peak, not the tallest.

## Feeding the trace

`VoiceTrace` stores the pitch relative to the speaker's own usual pitch, learned slowly as they speak, so you do not calibrate. A reading only counts as voiced when its `level` is above 0.08.

```swift
trace.push(level: level, hz: detector.hz(window), at: CACurrentMediaTime())
```

Use one clock for all `push` calls, and `CACurrentMediaTime()` is the one the glow reads. Call `trace.reset()` when listening stops.

## Full example

`SampleWindow` keeps the recent samples; `VoiceInput` taps the microphone; the screen shows the Voice Visualiser with a plain button. Your app needs `NSMicrophoneUsageDescription`. The same code is in the README and is compiled by the test suite.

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

## Using it without the glow

```swift
let detector = PitchDetector(sampleRate: 48000)
let pitch = detector.hz(last48ms)          // Double? in Hz
```

`last48ms` must hold at least `detector.window` samples (the most recent are used).

## Cost

One call does about one dot product per lag from `minHz` to `maxHz` using Accelerate, so it is light. It has not been timed on a device; if you see audio glitches, call it from a background queue instead of the audio thread.

## Tested

The unit tests detect sine waves of 100, 130, 220 and 300 Hz at 16, 44.1 and 48 kHz, report `nil` for silence, noise and short buffers, and check that the rolling-window recipe above finds 130 Hz from 512-sample buffers at all three rates.
