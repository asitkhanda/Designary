# Designary Mic Button: prompt to paste into any coding tool

Copy everything below the line into your coding tool. It needs nothing installed.

---

Add a glass microphone button to my SwiftUI iOS app using the Designary Swift package. At rest it is a glass orb over soft coloured liquid; when listening it turns into a pill with live voice bars.

**Requirements:** iOS 26+, Xcode 26, Swift 6. The Metal shaders only compile through Xcode's build system: verify with `xcodebuild`, not `swift build` or `swift test`.

**Install:** add the Swift package `https://github.com/asitkhanda/Designary` (from `0.1.0`) and link the `DesignaryMicButton` product to the app target. It re-exports `DesignaryCore` (`GlowPalette`, `VoiceTrace`, `PitchDetector`). The button works on its own; it does not need `DesignaryGlow`.

**Rules. Do not break these**
1. A palette is a base plus exactly four accents: `GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))`. Presets: `.blue .green .yellow .orange .red .berry`.
2. Do not invent parameters. Use only the ones listed here.
3. Do not wrap the button in another glass effect or background; it draws its own.
4. If the app also uses `GlowBackdrop` (Designary's Voice Visualiser), give both the same `isListening` (or `progress`).
5. For a real microphone the app needs `NSMicrophoneUsageDescription`.

**API**

```swift
MicButton(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84,
          ink: Color? = nil, action: @escaping () -> Void)
MicButton(palette:level:progress: Double, simulate:size:ink:action:)    // raw 0...1, you animate it, no haptic
// Either form also takes a trailing  glyph: (MicGlyphContext) -> some View   to replace the icon.
// MicGlyphContext: isActive: Bool (true once opening), palette: GlowPalette, ink: Color
```

`level` is the microphone level 0...1 (smoothed for you). `simulate: true` drives the bars with a made-up voice. Defaults: 1.3 s to open, 1.3 / 1.1 s to close, linear, with a light haptic. The button is 84 pt at rest and 116 x 56 pt as a pill. With a `GlowBackdrop` in a bottom-aligned `ZStack`, use `.padding(.bottom, 20)` so the glow's default anchor lines up.

**Minimal screen (copy this)**

```swift
import SwiftUI
import DesignaryMicButton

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

**Real microphone:** compute an RMS level `min(1, rms * 8)` in an `AVAudioEngine` input tap, publish it to the main actor, and pass it as `level:`; remove `simulate: true`.

When done, build with `xcodebuild` and fix any errors without adding parameters that are not listed above.
