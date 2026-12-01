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
| `anchor` | `.default` | Where the button sits (below) |
| `vertical` | `false` | Side-panel layout. **Wide layouts only (iPad landscape), never phones** |
| `waveLeading` | `true` | Side panel: wave on the leading edge, i.e. the panel is on the trailing side |
| `simulate` | `false` | Pushes a made-up voice into `trace` every frame. For demos and previews |

## GlowAnchor

```swift
struct GlowAnchor: Equatable, Sendable {
    var centerFromBottom: CGFloat   // distance from the bottom edge to the middle of the button
    var horizontal: Double          // 0 leading ... 1 trailing; bottom strip only
    init(centerFromBottom: CGFloat = 96, horizontal: Double = 0.5)
    static let `default`: GlowAnchor
}
```

The default (96) suits a phone with a home indicator: 34 pt inset + 20 pt padding + 42 pt (half of the 84 pt button). With different padding, use `GlowAnchor(centerFromBottom: bottomPadding + 42)` where `bottomPadding` includes the safe-area inset the button sits above. In a side panel `centerFromBottom` also sets where along the panel the core sits; `horizontal` is ignored.

## Placement

Bottom strip:

```swift
GlowBackdrop(palette: palette, trace: trace, isListening: isListening, height: 280)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    .ignoresSafeArea(edges: .bottom)
```

Side panel: a fixed width (220 in the demo), full height, ignoring all safe areas, with `vertical: true`, `anchor` matching the button, and the button inside the panel. See example 3.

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

## Example 2: manual progress

`progress` with the mic button and a custom glyph is in [mic-button.md](mic-button.md) (example 3). To drive only the glow: `GlowBackdrop(palette: .orange, trace: trace, progress: progress, height: 280, simulate: progress > 0)` and animate `progress` from 0 to 1 over `Motion.timeline` seconds with `.linear`.

## Example 3: side panel (wide layouts only)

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

(This example also imports `DesignaryMicButton` for the button.)
