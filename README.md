# Designary

Design and animation effects for SwiftUI, drawn with Metal. The first library is **Colorful**, with two independent effects:

| Effect | Product | What it is |
| --- | --- | --- |
| **Voice Visualiser** | `DesignaryGlow` | A soft glow along the screen edge that answers the user's voice. This is the main effect. |
| **Mic Button** (optional) | `DesignaryMicButton` | A glass microphone button that turns into a live voice meter. [Documented separately](docs/mic-button.md). |

Both sit on a small shared core (`DesignaryCore`: palettes, voice input, timing). You can use the Voice Visualiser without the Mic Button and the other way round.

- iOS 26 and later, Swift 6, SwiftUI. MIT licensed.

## Requirements

- iOS 26+ and Xcode 26+ (Swift tools 6.2).
- The Metal shaders only compile through Xcode's build system. Build and test with `xcodebuild` (or Xcode), not `swift build` or `swift test`.

## Install

In Xcode: **File → Add Package Dependencies…** and enter the repository URL. Or in `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/asitkhanda/Designary", from: "0.1.0"),
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "DesignaryGlow", package: "Designary"),
    ]),
]
```

`DesignaryGlow` re-exports `DesignaryCore` (`GlowPalette`, `VoiceTrace`, `PitchDetector`, …), so one import is enough. To also use the Mic Button, add `.product(name: "DesignaryMicButton", package: "Designary")`.

# Voice Visualiser

Soft light along the bottom of the screen (or, on a tablet held sideways, in a panel at one side) that answers the voice. It is built from four translucent layers: a base colour strongest at the screen edge, a slow wash of the four accents, rays whose heights follow the last three seconds of speech with colour that follows pitch, and a bright core that swells with the voice. In dark mode the layers add up like light; in light mode they are tints over the page. It arrives from the sides and rises from the bottom edge, and eases back out.

## Usage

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

`simulate: true` plays a made-up voice into the trace, so you can see the effect without a microphone. Put the glow behind your controls; it does not take touches.

## Palettes

A palette is a **base** colour plus **exactly four accents**. The initialiser takes a four-element tuple, so a wrong number of accents does not compile.

Six presets: `.blue`, `.green`, `.yellow`, `.orange`, `.red`, `.berry` (also `GlowPalette.presets`, in that order).

A custom palette, from hex values:

```swift
let violet = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))
```

or from SwiftUI colours: `GlowPalette(base: Color, accents: (Color, Color, Color, Color))`.

`palette.isLight` comes from the base colour's luminance (only Yellow among the presets is light); `palette.ink` is the colour that reads over it, near-black on a light base and white otherwise.

## Feeding the voice

The glow draws a `VoiceTrace`: the last three seconds of loudness and pitch. Push a reading from your audio callback:

```swift
trace.push(level: level, hz: hz, at: CACurrentMediaTime())   // level 0...1, hz nil when there is no clear pitch
```

`PitchDetector` finds the pitch of a buffer at any sample rate:

```swift
let detector = PitchDetector(sampleRate: format.sampleRate)   // defaults: 80...350 Hz
let hz = detector.hz(samples)                                  // [Float]; nil when not clearly voiced
```

`hz` needs at least `detector.window` samples (48 ms) and returns `nil` for anything shorter, so keep a rolling window rather than relying on the size of the buffers the system delivers. The full guide is [docs/pitch-detection.md](docs/pitch-detection.md). A complete microphone example follows; your app needs `NSMicrophoneUsageDescription`.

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

## Listening state and progress

- `isListening: Bool`: built-in timing. The glow takes 1.3 s to arrive and 1.3 / 1.1 s to leave, linearly.
- `progress: Double`: raw 0 to 1 (0 = nothing drawn, 1 = fully in). You animate it; no timing is added. Animate it linearly over `Motion.timeline` (1.3 s) to match the built-in timing.

## Layout

| Parameter | Default | Meaning |
| --- | --- | --- |
| `height` | required | Height of the glow's frame. For a side panel, the full height of the panel. |
| `anchor` | `GlowAnchor.default` | `GlowAnchor(centerFromBottom: 96, horizontal: 0.5)`: where your main control sits, so the glow's core rises from behind it. `centerFromBottom` is the distance from the bottom edge to the control's centre; the default suits an 84 pt control with 20 pt of padding on a phone with a home indicator. |
| `vertical` | `false` | Side-panel layout; see below. |
| `waveLeading` | `true` | In a side panel, whether the wave is on the leading edge (panel on the trailing side of the screen). |

**The bottom strip is the phone layout.** The side panel (`vertical: true`) is meant for wide layouts, such as an iPad in landscape, and not for phones. A reasonable test is width ≥ 700 pt and wider than tall. In a side panel `anchor.centerFromBottom` sets where along the panel the core sits, and `anchor.horizontal` is ignored.

```swift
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

## Light and dark

The glow follows the environment's colour scheme. Nothing to configure.

## Accessibility

The glow does not take touches, so it never blocks your controls.

## Performance

- Each frame is one Metal shader pass; the canvas draws off the main thread.
- 60 fps only while the colour is moving in or out, then 30 fps once settled.
- `VoiceTrace` is a plain reference type that drawing reads every frame, so feeding it does not invalidate your views. It is safe to push from an audio thread.

## Snapshots

`.effectClock(_:)` freezes all Designary animation at a given time in seconds, so two runs draw the same picture (tests, screenshots, recordings).

# Mic Button (optional)

A glass microphone button that turns into a voice meter. It is a separate product, `DesignaryMicButton`: the Voice Visualiser does not need it, and it works without the glow.

```swift
struct MicButtonOnlyScreen: View {
    @State private var isListening = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            MicButton(palette: .red, level: 0, isListening: isListening, simulate: true) {
                isListening.toggle()
            }
        }
    }
}
```

See [docs/mic-button.md](docs/mic-button.md) for parameters, using it with the visualiser, custom glyphs and the side-panel layout.

# Demo app and tests

The demo app lives in `Demo/` and is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
cd Demo && xcodegen generate && open DesignaryDemo.xcodeproj
```

It lets you pick a palette (or build a custom one), switch light and dark, and tap the button. The side-panel switch only appears on wide layouts.

Run the tests (Metal resources need Xcode's build system, so use `xcodebuild`; use any iOS 26 simulator):

```bash
xcodebuild test -scheme Designary-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

The code examples in this README, in `docs/` and in `skills/designary/` are compiled and rendered by `Tests/DesignaryMicButtonTests/DocExamples.swift`.

# Agent skill and prompts

`skills/designary/` is a plain-Markdown skill for coding tools, with one reference file per product. `skills/designary/COPY_PROMPT_VOICE_VISUALISER.md` and `COPY_PROMPT_MIC_BUTTON.md` are self-contained prompts you can paste into any tool without installing anything.

# Credits and licence

The Mic Button's default microphone glyph is derived from [Kubai Icons](https://icons.kubai.design) (MIT); see [NOTICE](NOTICE).

Designary is released under the [MIT licence](LICENSE).
