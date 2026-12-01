# Designary

Design and animation effects for SwiftUI, drawn with Metal. The first library is **Colorful**: a voice visualiser made of a soft glow that answers your voice, and a glass microphone button that turns into a live voice meter.

- iOS 26 and later, Swift 6, SwiftUI.
- Three Swift package products: `DesignaryCore` (colours, voice input, timing), `DesignaryGlow` (the glow) and `DesignaryMicButton` (the button). Use either effect alone or both together.
- MIT licensed.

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
        .product(name: "DesignaryMicButton", package: "Designary"),
    ]),
]
```

Importing `DesignaryGlow` or `DesignaryMicButton` also gives you everything in `DesignaryCore` (`GlowPalette`, `VoiceTrace`, `PitchDetector`, …).

## The glow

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

## The mic button

```swift
import SwiftUI
import DesignaryGlow
import DesignaryMicButton

struct VoiceScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false
    private let palette = GlowPalette.green

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            // The default anchor puts the glow's core 96 pt above the bottom edge, behind a button with 20 pt of padding on a phone.
            GlowBackdrop(palette: palette, trace: trace, isListening: isListening, height: 280, simulate: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: palette, level: 0, isListening: isListening, simulate: true) {
                isListening.toggle()
            }
            .padding(.bottom, 20)
        }
    }
}
```

At rest the button is an 84 pt glass orb over a soft liquid of the palette's colours, with a microphone glyph. While listening it becomes a 116 × 56 pt pill showing five voice bars. The button works without the glow too.

Give the glow and the button the same `isListening` (or the same `progress`) so they move together.

## Palettes

A palette is a **base** colour plus **exactly four accents**. The initialiser takes a four-element tuple, so a wrong number of accents does not compile.

Six presets: `.blue`, `.green`, `.yellow`, `.orange`, `.red`, `.berry` (also `GlowPalette.presets`, in that order).

A custom palette, from hex values:

```swift
let violet = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))
```

or from SwiftUI colours: `GlowPalette(base: Color, accents: (Color, Color, Color, Color))`.

Whether a palette is light (`isLight`) comes from the base colour's luminance. Light bases (only Yellow among the presets) get near-black bars and glyph; the others get white (`palette.ink`).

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

A buffer needs at least `detector.window` samples (48 ms) for a pitch to be found. A full microphone example, with a custom palette, is below.

```swift
import AVFoundation
import SwiftUI
import DesignaryGlow
import DesignaryMicButton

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
        let detector = PitchDetector(sampleRate: format.sampleRate)
        let trace = trace
        // A buffer must hold at least `detector.window` samples (48 ms) for a pitch to be found; 4096 is comfortably more.
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            let rms = (samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count))).squareRoot()
            let level = min(1, Double(rms) * 8)
            trace.push(level: level, hz: detector.hz(samples), at: CACurrentMediaTime())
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

struct MicrophoneScreen: View {
    @State private var input = VoiceInput()
    @State private var isListening = false
    private let palette = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: palette, trace: input.trace, isListening: isListening, height: 280)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: palette, level: input.level, isListening: isListening) {
                isListening.toggle()
                if isListening { try? input.start() } else { input.stop() }
            }
            .padding(.bottom, 20)
        }
    }
}
```

Your app needs `NSMicrophoneUsageDescription` in its Info.plist. The `level` you pass to `MicButton` is smoothed for you.

## Listening state and progress

Both views come in two forms:

- `isListening: Bool`: built-in timing. The effect takes 1.3 s to open and 1.3 / 1.1 s to close, linearly. The button also plays a light haptic.
- `progress: Double`: raw 0 to 1 (0 = resting, 1 = fully open). You animate it; no timing or haptic is added.

## Layout

| Parameter | Where | Default | Meaning |
| --- | --- | --- | --- |
| `height` | `GlowBackdrop` | required | Height of the glow's frame. For a side panel, the full panel height. |
| `anchor` | `GlowBackdrop` | `GlowAnchor.default` | `GlowAnchor(centerFromBottom: 96, horizontal: 0.5)`: where the button sits, so the glow's core rises from behind it. `centerFromBottom` is the distance from the bottom edge to the button's centre. |
| `vertical` | `GlowBackdrop` | `false` | Side-panel layout; see below. |
| `waveLeading` | `GlowBackdrop` | `true` | In a side panel, whether the wave is on the leading edge (panel on the trailing side of the screen). |
| `size` | `MicButton` | `84` | Diameter of the resting orb; everything scales with it. |
| `ink` | `MicButton` | `palette.ink` | Bar colour. |

**Layouts.** The bottom strip is the phone layout. The side panel (`vertical: true`) is meant for wide layouts, such as an iPad in landscape, and not for phones. A reasonable test is width ≥ 700 pt and wider than tall. A complete side-panel screen:

```swift
/// For a wide layout such as an iPad held sideways. Not for phones.
struct SidePanelScreen: View {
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
                    MicButton(palette: palette, level: 0, isListening: isListening, simulate: true) {
                        isListening.toggle()
                    }
                    .padding(.bottom, pad)
                    .padding(.trailing, 52)
                }
            }
        }
    }
}
```

**Custom progress and glyph.** The glyph slot takes any view; `context.ink` is the right colour for the palette:

```swift
struct ManualProgressScreen: View {
    @State private var trace = VoiceTrace()
    @State private var progress = 0.0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: .orange, trace: trace, progress: progress, height: 280, simulate: progress > 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: .orange, level: 0, progress: progress, simulate: true, action: {
                withAnimation(.linear(duration: 1.3)) { progress = progress < 0.5 ? 1 : 0 }
            }, glyph: { context in
                Image(systemName: "mic.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(context.ink)
            })
            .padding(.bottom, 20)
        }
    }
}
```

## Light and dark

Both effects follow the environment's colour scheme. In dark mode the glow's layers add up like light; in light mode they are tints laid over the page. Nothing else to configure.

## Accessibility

- The button is labelled "Start listening" / "Stop listening".
- The microphone glyph is hidden from VoiceOver, and its motion is skipped when Reduce Motion is on.
- The glow does not take touches, so it never blocks your controls.

## Performance

- The glow and the liquid are each painted by one Metal shader pass; the glow's canvas draws off the main thread.
- Frames run at 60 fps only while the colour is moving in or out, then settle to 30 fps.
- `VoiceTrace` and `LevelFollower` are plain reference types that drawing reads every frame, so feeding them does not invalidate your views. `VoiceTrace` is safe to push from an audio thread.

## Snapshots

`.effectClock(_:)` freezes all Designary animation at a given time in seconds, so two runs draw the same picture (tests, screenshots, recordings).

## Demo app and tests

The demo app lives in `Demo/` and is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
cd Demo && xcodegen generate && open DesignaryDemo.xcodeproj
```

It lets you pick a palette (or build a custom one), switch light and dark, and tap the button. The side-panel switch only appears on wide layouts.

Run the tests (Metal resources need Xcode's build system, so use `xcodebuild`; use any iOS 26 simulator):

```bash
xcodebuild test -scheme Designary-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

The code examples in this README and in `skills/designary/` are compiled and rendered by `Tests/DesignaryMicButtonTests/DocExamples.swift`.

## Agent skill and prompt

`skills/designary/` is a plain-Markdown skill for coding tools, with one reference file per product. `skills/designary/COPY_PROMPT.md` is a self-contained prompt you can paste into any tool without installing anything.

## Credits and licence

The default microphone glyph is derived from [Kubai Icons](https://icons.kubai.design) (MIT); see [NOTICE](NOTICE).

Designary is released under the [MIT licence](LICENSE).
