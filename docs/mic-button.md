# Mic Button

`DesignaryMicButton` is an optional product. The [Voice Visualiser](../README.md) does not need it, and the button works without the glow.

At rest it is an 84 pt glass orb over a soft liquid of the palette's colours, with a microphone glyph. While listening it becomes a 116 x 56 pt pill with five voice bars; the liquid hands its colour over to the glow. It needs iOS 26 (Liquid Glass).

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

## Parameters

```swift
// Built-in timing (1.3 s open, 1.3 / 1.1 s close, linear) and a light haptic:
MicButton(palette:level:isListening:simulate:size:ink:action:)
// Raw progress, 0 (resting orb) to 1 (open pill); you animate it, no haptic:
MicButton(palette:level:progress:simulate:size:ink:action:)
// Either form also takes a trailing `glyph:` closure to replace the microphone icon.
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `palette` | required | Base and accents colour the liquid; `palette.ink` colours the bars |
| `level` | required | Microphone level 0...1; smoothed for you |
| `isListening` / `progress` | required | Use one form or the other |
| `simulate` | `false` | Drive the bars with a made-up voice instead of `level` |
| `size` | `84` | Diameter of the resting orb in points; everything scales with it |
| `ink` | `palette.ink` | Bar colour |
| `action` | required | Called on tap; toggle your listening state here |

The accessibility label is "Stop listening" while `isListening` is true, otherwise "Start listening" (the `progress` forms always say "Start listening"). The default glyph is hidden from VoiceOver and skips its motion with Reduce Motion.

## With the Voice Visualiser

Give the glow and the button the same `isListening` (or the same `progress`) so they move together. In a bottom-aligned `ZStack`, `.padding(.bottom, 20)` on the button matches the glow's default anchor (centre 96 pt above the bottom edge).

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

With a real microphone, pass the same `trace` to the glow and `level` to the button. `VoiceInput` is in [pitch-detection.md](pitch-detection.md#full-example); the button replaces the plain `Button` in `VisualiserMicrophoneScreen`:

```swift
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

## Custom glyph and manual progress

The glyph slot takes any view. `MicGlyphContext` has `isActive` (true once the button starts to open), `palette` and `ink`.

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

## Side panel

On a wide layout (iPad in landscape) the button can sit inside the glow's side panel. Never on a phone.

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

## Default glyph

`KubaiMicGlyph(_ context: MicGlyphContext, size: CGFloat = 44)`: an animated microphone from Kubai Icons (MIT), see [NOTICE](../NOTICE). The built-in presets use their own coloured frames; any other palette uses light or dark ink frames chosen by `palette.isLight`.
