# DesignaryMicButton

`import DesignaryMicButton` (also re-exports `DesignaryCore`). A glass microphone button. At rest: an 84 pt glass orb over a soft liquid of the palette's colours, with a microphone glyph. Listening: a 116 x 56 pt pill with five voice bars; the liquid hands its colour to the glow. Needs iOS 26 (Liquid Glass).

## MicButton

```swift
struct MicButton<Glyph: View>: View

// Custom glyph, built-in timing (1.3 s open, 1.3 / 1.1 s close, linear) and a light haptic:
init(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84,
     ink: Color? = nil, action: @escaping () -> Void, @ViewBuilder glyph: @escaping (MicGlyphContext) -> Glyph)

// Custom glyph, raw progress (you animate; no timing, no haptic):
init(palette: GlowPalette, level: Double, progress: Double, simulate: Bool = false, size: CGFloat = 84,
     ink: Color? = nil, action: @escaping () -> Void, @ViewBuilder glyph: @escaping (MicGlyphContext) -> Glyph)

// Default glyph (Glyph == KubaiMicGlyph): the same two initialisers without the `glyph` argument.
init(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84,
     ink: Color? = nil, action: @escaping () -> Void)
init(palette: GlowPalette, level: Double, progress: Double, simulate: Bool = false, size: CGFloat = 84,
     ink: Color? = nil, action: @escaping () -> Void)
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `palette` | required | Base and accents colour the liquid; `palette.ink` colours the bars |
| `level` | required | Microphone level 0...1. Smoothed for you (fast rise, slow fall) |
| `isListening` / `progress` | required | Use one form or the other. 0 is the resting orb, 1 the open pill |
| `simulate` | `false` | Drive the bars with a made-up voice instead of `level` |
| `size` | `84` | Diameter of the resting orb in points; everything scales with it |
| `ink` | `palette.ink` | Bar colour |
| `action` | required | Called when the button is tapped; toggle your listening state here |
| `glyph` | KubaiMicGlyph | The resting icon, drawn over the glass and faded out as the bars grow in |

The view's frame is 116 x 84 points at `size: 84` (scaled with `size`). In a bottom-aligned `ZStack`, `.padding(.bottom, 20)` sits it above the safe area, matching the glow's default anchor: `GlowAnchor.default` expects the button's centre 96 pt above the bottom edge.

The accessibility label is "Stop listening" while `isListening` is true, otherwise "Start listening" (the `progress` forms always say "Start listening").

## MicGlyphContext

Passed to a custom `glyph` closure.

```swift
struct MicGlyphContext: Sendable {
    var isActive: Bool       // true once the button starts to open
    var palette: GlowPalette
    var ink: Color           // colour that reads over the palette
}
```

## KubaiMicGlyph

The default glyph: an animated microphone (Kubai Icons, MIT). `KubaiMicGlyph(_ context: MicGlyphContext, size: CGFloat = 44)`. Presets use their own coloured frames; custom palettes use light or dark ink frames chosen by `palette.isLight`. The motion is skipped with Reduce Motion and the glyph is hidden from VoiceOver.

## Rules

- If you also use the Voice Visualiser, give both the same `isListening` (or `progress`). The button works without it.
- Do not wrap the button in another glass effect or a background; the liquid and glass are drawn by the button.

## Example 1: button alone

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

## Example 2: with the Voice Visualiser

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

With a real microphone, reuse `VoiceInput` from [core.md](core.md#full-microphone-example) and pass `level: input.level` and the shared `input.trace`:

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

## Example 3: manual progress and a custom glyph

```swift
import SwiftUI
import DesignaryGlow
import DesignaryMicButton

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
