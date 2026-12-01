# Designary Voice Visualiser: prompt to paste into any coding tool

Copy everything below the line into your coding tool. It needs nothing installed.

---

Add a voice visualiser to my SwiftUI iOS app using the Designary Swift package: a soft glow along the bottom of the screen that answers the user's voice.

**Requirements:** iOS 26+, Xcode 26, Swift 6. The Metal shaders only compile through Xcode's build system: verify with `xcodebuild`, not `swift build` or `swift test`.

**Install:** add the Swift package `https://github.com/asitkhanda/Designary` (from `0.1.0`) and link the `DesignaryGlow` product to the app target. It re-exports `DesignaryCore` (`GlowPalette`, `VoiceTrace`, `PitchDetector`, `effectClock`).

**Rules. Do not break these**
1. A palette is a base plus exactly four accents: `GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))` (hex `UInt32`, or `Color`, or `RGB`). Presets: `.blue .green .yellow .orange .red .berry`.
2. Phones use the bottom strip only. `vertical: true` is only for wide layouts such as iPad landscape (width >= 700 pt and wider than tall). Never use it on a phone.
3. Do not invent parameters. Use only the ones listed here.
4. The glow goes behind the controls, bottom-aligned, ignoring the bottom safe area. It does not take touches.
5. For a real microphone the app needs `NSMicrophoneUsageDescription`.

**API**

```swift
GlowBackdrop(palette: GlowPalette, trace: VoiceTrace, isListening: Bool, height: CGFloat,
             anchor: GlowAnchor = .default, vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false)
GlowBackdrop(palette:trace:progress: Double, height:anchor:vertical:waveLeading:simulate:)   // raw 0...1, you animate it

GlowAnchor(centerFromBottom: CGFloat = 96, horizontal: Double = 0.5)   // centre of your main control above the bottom edge

VoiceTrace()                                                  // keep one in @State; share it with the glow
trace.push(level: Double /*0...1*/, hz: Double? /*nil = no pitch*/, at: CACurrentMediaTime())
trace.reset()                                                 // when listening stops
PitchDetector(sampleRate: Double = 16000, minHz: Double = 80, maxHz: Double = 350, window: Int? = nil,
              silenceFloor: Float = 1e-6, clarity: Float = 0.6)
detector.hz([Float]) -> Double?                               // nil unless it gets >= detector.window samples and the sound is voiced
View.effectClock(Double?)                                     // freeze animation for snapshots
```

Defaults: `isListening` timing is 1.3 s to arrive and 1.3 / 1.1 s to leave, linear. `simulate: true` plays a made-up voice so it works without a microphone. The default anchor (96) suits an 84 pt control with 20 pt of bottom padding.

**Minimal screen (copy this)**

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

**Real microphone:** create one `VoiceTrace`. In an `AVAudioEngine` input tap (the input node's format, buffer size 1024) compute an RMS level `min(1, rms * 8)`, append the new samples to a rolling buffer holding the last `detector.window` samples (the tap's buffer size is only a hint, and `hz` returns `nil` for fewer samples), get a pitch with `PitchDetector(sampleRate: format.sampleRate).hz(rollingSamples)`, call `trace.push(level:hz:at: CACurrentMediaTime())`, and remove `simulate: true`. Call `trace.reset()` when listening stops.

**Side panel (iPad landscape only):** inside a `GeometryReader`, when `geo.size.width >= 700 && geo.size.width > geo.size.height`, use a `ZStack(alignment: .bottomTrailing)` with `GlowBackdrop(..., height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom, anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true)` framed `.frame(width: 220).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea()`, where `pad = geo.safeAreaInsets.bottom + 28`. Otherwise use the bottom strip.

When done, build with `xcodebuild` and fix any errors without adding parameters that are not listed above.
