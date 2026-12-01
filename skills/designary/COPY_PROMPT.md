# Designary: prompt to paste into any coding tool

Copy everything below the line into your coding tool. It needs nothing installed.

---

Add a voice visualiser to my SwiftUI iOS app using the Designary Swift package.

**Requirements:** iOS 26+, Xcode 26, Swift 6. The Metal shaders only compile through Xcode's build system: verify with `xcodebuild`, not `swift build` or `swift test`.

**Install:** add the Swift package `https://github.com/asitkhanda/Designary` (from `0.1.0`) and link `DesignaryGlow` and/or `DesignaryMicButton` to the app target. Each re-exports `DesignaryCore`.

**Products**
- `DesignaryGlow`: `GlowBackdrop`, a soft glow behind the controls.
- `DesignaryMicButton`: `MicButton`, a glass mic button that turns into a voice meter.
- `DesignaryCore`: `GlowPalette`, `VoiceTrace`, `PitchDetector`, `effectClock`.

**Rules. Do not break these**
1. A palette is a base plus exactly four accents: `GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))` (hex `UInt32`, or `Color`, or `RGB`). Presets: `.blue .green .yellow .orange .red .berry`.
2. Give the glow and the button the same `isListening` (or the same `progress`).
3. Phones use the bottom strip only. `vertical: true` is only for wide layouts such as iPad landscape (width >= 700 pt and wider than tall). Never use it on a phone.
4. Do not invent parameters. Use only the ones listed here.
5. The glow goes behind the controls, bottom-aligned, ignoring the bottom safe area.
6. For a real microphone the app needs `NSMicrophoneUsageDescription`.

**API**

```swift
GlowBackdrop(palette: GlowPalette, trace: VoiceTrace, isListening: Bool, height: CGFloat,
             anchor: GlowAnchor = .default, vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false)
GlowBackdrop(palette:trace:progress: Double, height:anchor:vertical:waveLeading:simulate:)   // raw 0...1, you animate it

GlowAnchor(centerFromBottom: CGFloat = 96, horizontal: Double = 0.5)   // centre of the button above the bottom edge

MicButton(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84,
          ink: Color? = nil, action: @escaping () -> Void)
MicButton(palette:level:progress: Double, simulate:size:ink:action:)                      // raw 0...1
// either form also accepts a trailing/labelled  glyph: (MicGlyphContext) -> some View  (isActive, palette, ink)

VoiceTrace()                                                  // keep one in @State; share it with the glow
trace.push(level: Double /*0...1*/, hz: Double? /*nil = no pitch*/, at: CACurrentMediaTime())
trace.reset()
PitchDetector(sampleRate: Double = 16000, minHz: Double = 80, maxHz: Double = 350, window: Int? = nil,
              silenceFloor: Float = 1e-6, clarity: Float = 0.6)
detector.hz([Float]) -> Double?                               // buffer needs >= detector.window samples
View.effectClock(Double?)                                     // freeze animation for snapshots
```

Defaults: `isListening` timing is 1.3 s to open and 1.3 / 1.1 s to close, linear. `simulate: true` plays a made-up voice so it works without a microphone. The button is 84 pt wide at rest and 116 x 56 pt as a pill; with 20 pt of bottom padding the default anchor (96) lines up.

**Minimal screen (copy this)**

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

**Real microphone:** create one `VoiceTrace`; in an `AVAudioEngine` input tap (buffer size 4096, the input node's format) compute an RMS level `min(1, rms * 8)`, a pitch with `PitchDetector(sampleRate: format.sampleRate).hz(samples)`, call `trace.push(level:hz:at: CACurrentMediaTime())`, and publish the level to the main actor for `MicButton(level:)`. Remove `simulate: true`. Call `trace.reset()` when listening stops.

**Side panel (iPad landscape only):** inside a `GeometryReader`, when `geo.size.width >= 700 && geo.size.width > geo.size.height`, use a `ZStack(alignment: .bottomTrailing)` with `GlowBackdrop(..., height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom, anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true)` framed `.frame(width: 220).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea()`, where `pad = geo.safeAreaInsets.bottom + 28`, and the `MicButton` with `.padding(.bottom, pad).padding(.trailing, 52)`. Otherwise use the bottom strip.

When done, build with `xcodebuild` and fix any errors without adding parameters that are not listed above.
