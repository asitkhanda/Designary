---
name: designary
description: Use when adding a voice visualiser, a microphone button or a "listening" state to a SwiftUI iOS app. Designary draws a soft Metal glow that answers the user's voice and a glass mic button that turns into a live voice meter. Covers installing the Swift package, choosing products, building colour palettes, feeding microphone level and pitch, and layouts for phone and iPad.
---

# Designary

Swift package of SwiftUI + Metal effects for iOS 26+. The Colorful library is a voice visualiser: a glow along the screen edge and a glass microphone button.

## Read the reference first

**Read the reference file for each product you use before writing code. Never guess a parameter, a default or a type name.** Everything in the references comes from the library's public API.

| Product | Use it for | Reference |
| --- | --- | --- |
| `DesignaryGlow` | The glow behind the controls: bottom strip on phones, side panel on wide layouts | [references/glow.md](references/glow.md) |
| `DesignaryMicButton` | The glass mic button that opens into a voice meter | [references/mic-button.md](references/mic-button.md) |
| `DesignaryCore` | `GlowPalette`, `VoiceTrace`, `PitchDetector`, `Motion`, `effectClock`. Re-exported by the other two | [references/core.md](references/core.md) |

## Install

Swift Package Manager, repository `https://github.com/asitkhanda/Designary`, from `0.1.0`. Add `DesignaryGlow` and/or `DesignaryMicButton` to the app target. Either one already re-exports `DesignaryCore`.

Requirements: iOS 26 or later, Xcode 26. The Metal shaders only compile through Xcode's build system, so verify with `xcodebuild`, not `swift build` or `swift test`.

## Decision rules

- User wants an on-screen cue that the app is listening, with visible voice activity: use **both** products together.
- Only a glass mic button, no glow: `DesignaryMicButton` alone.
- Only the ambient glow, with the app's own controls: `DesignaryGlow` alone.
- Give the glow and the button the same `isListening` (or the same `progress`) so they move together. Use `progress` only when the app animates the state itself.
- Real microphone: create one `VoiceTrace`, push readings from the audio callback, pass the same trace to the glow, and pass the smoothed-by-the-library `level` to the button. No microphone yet (previews, demos): `simulate: true`.
- The glow sits behind the controls in a `ZStack`, aligned to the bottom, ignoring the bottom safe area.
- If the app has its own colours, build a `GlowPalette`; otherwise use a preset.

## Palette rule

A palette is a **base** plus **exactly four accents**: `GlowPalette(base:accents:)` with a four-element tuple, so a wrong count does not compile. Presets: `.blue`, `.green`, `.yellow`, `.orange`, `.red`, `.berry`. Never pass an array, and never invent a fifth accent.

## Layout rule

- Phones: bottom strip only (the default). Never use `vertical: true` on a phone.
- `vertical: true` (the side panel) is for wide layouts such as an iPad in landscape: use it only when width >= 700 pt and width > height.
- The side panel needs a matching `anchor`, a fixed panel width and `waveLeading`; copy the example in the glow reference.

## Floors and limits

- iOS 26 minimum. Do not add `#available` fallbacks for older systems; the package does not support them.
- The app needs `NSMicrophoneUsageDescription` when it records real audio.
- iOS only.

## Checklist before you finish

1. The product's reference file was read.
2. Palette has one base and four accents.
3. Glow and button share the same `isListening` / `progress`.
4. `vertical` is only used for wide layouts.
5. The project builds with `xcodebuild`.
