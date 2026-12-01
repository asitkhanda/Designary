# DesignaryGlow

`import DesignaryGlow` (also re-exports `DesignaryCore`). A soft glow along the bottom of the screen, or in a side panel on wide layouts, that answers the voice. It is translucent light, not paint; put it behind the controls. It does not take touches.

## GlowBackdrop

```swift
struct GlowBackdrop: View

// Built-in timing: 1.3 s to arrive, 1.3 / 1.1 s to leave, linear.
init(palette: GlowPalette, trace: VoiceTrace, isListening: Bool, height: CGFloat,
     anchor: GlowAnchor = .default, vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false)

// Raw progress: 0 resting (nothing drawn) ... 1 fully in. No animation added; the value is animatable.
init(palette: GlowPalette, trace: VoiceTrace, progress: Double, height: CGFloat,
     anchor: GlowAnchor = .default, vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false)
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `palette` | required | Base plus exactly four accents |
| `trace` | required | The `VoiceTrace` it draws. Keep one in `@State` and push to it |
| `isListening` / `progress` | required | Use one form or the other |
| `height` | required | Height of the glow's frame. Bottom strip: about 280 (or 30% of screen height, at least 200). Side panel: the full panel height |
| `anchor` | `.default` | Where your main control sits (below) |
| `vertical` | `false` | Side-panel layout. **Wide layouts only (iPad landscape), never phones** |
| `waveLeading` | `true` | Side panel: wave on the leading edge, i.e. the panel is on the trailing side |
| `simulate` | `false` | Pushes a made-up voice into `trace` every frame. For demos and previews |

## GlowAnchor

```swift
struct GlowAnchor: Equatable, Sendable {
    var centerFromBottom: CGFloat   // distance from the bottom edge to the middle of your control
    var horizontal: Double          // 0 leading ... 1 trailing; bottom strip only
    init(centerFromBottom: CGFloat = 96, horizontal: Double = 0.5)
    static let `default`: GlowAnchor
}
```

The default (96) suits an 84 pt control on a phone with a home indicator: 34 pt inset + 20 pt padding + 42 pt (half the control). With a different control or padding, use `GlowAnchor(centerFromBottom: distanceFromBottomToControlCentre)`. In a side panel `centerFromBottom` also sets where along the panel the core sits; `horizontal` is ignored.

## Placement

Bottom strip:

```swift
GlowBackdrop(palette: palette, trace: trace, isListening: isListening, height: 280)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    .ignoresSafeArea(edges: .bottom)
```

Side panel: a fixed width (220 in the demo), full height, ignoring all safe areas, with `vertical: true`, `anchor` matching your control. See example 3.

## Behaviour to know

- Reverse (listening stops) is faster than forward by `Motion.reverseSpeed`.
- Light or dark is read from the environment; no parameter.
- Frame rate: 60 fps while moving, 30 fps once settled.
- Freeze for snapshots with `.effectClock(seconds)`.

## Example 1: glow alone

```swift
import SwiftUI
import DesignaryGlow

struct GlowOnlyScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: .blue, trace: trace, isListening: isListening, height: 280, simulate: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            Button(isListening ? "Stop" : "Listen") { isListening.toggle() }
                .buttonStyle(.borderedProminent)
                .padding(.bottom, 40)
        }
    }
}
```

## Example 2: real microphone, custom palette

Needs `NSMicrophoneUsageDescription`. `VoiceInput` and `SampleWindow` are explained in [core.md](core.md#full-microphone-example) and [docs/pitch-detection.md](../../../docs/pitch-detection.md).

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

## Example 3: side panel (wide layouts only)

```swift
import SwiftUI
import DesignaryGlow

/// For a wide layout such as an iPad held sideways. Not for phones.
struct VisualiserSidePanelScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false
    private let palette = GlowPalette.berry

    var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 700 && geo.size.width > geo.size.height
            let pad = geo.safeAreaInsets.bottom + 28
            ZStack(alignment: .bottomTrailing) {
                Color(.systemBackground).ignoresSafeArea()
                if isWide {
                    GlowBackdrop(palette: palette, trace: trace, isListening: isListening,
                                 height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom,
                                 anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true, simulate: true)
                        .frame(width: 220)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea()
                    Button(isListening ? "Stop" : "Listen") { isListening.toggle() }
                        .buttonStyle(.borderedProminent)
                        .padding(.bottom, pad)
                        .padding(.trailing, 72)
                }
            }
        }
    }
}
```

## Manual progress

To drive the glow yourself: `GlowBackdrop(palette: .orange, trace: trace, progress: progress, height: 280, simulate: progress > 0)` and animate `progress` from 0 to 1 linearly over `Motion.timeline` (1.3 s).
