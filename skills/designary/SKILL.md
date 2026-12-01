---
name: designary
description: Use when adding a voice visualiser (a glow that answers the user's voice), a glass microphone button, or a "listening" state to a SwiftUI iOS app. Two independent effects, the Voice Visualiser and the Mic Button, drawn with Metal. Covers installing the Swift package, building colour palettes, feeding microphone level and pitch, and layouts for phone and iPad.
---

# Designary

Swift package of SwiftUI + Metal effects for iOS 26+. The Colorful library has two **independent** effects. Use one, or both. Read only the section and reference for the effect you are using.

| Effect | Product | Reference |
| --- | --- | --- |
| Voice Visualiser: a glow along the screen edge that answers the voice | `DesignaryGlow` | [references/glow.md](references/glow.md) |
| Mic Button: a glass microphone button that turns into a voice meter | `DesignaryMicButton` | [references/mic-button.md](references/mic-button.md) |
| Shared: `GlowPalette`, `VoiceTrace`, `PitchDetector`, `Motion`, `effectClock` (re-exported by both products) | `DesignaryCore` | [references/core.md](references/core.md) |

**Read the reference file for each effect you use before writing code. Never guess a parameter, a default or a type name.** Everything in the references comes from the library's public API.

## Install

Swift Package Manager, repository `https://github.com/asitkhanda/Designary`, from `0.1.0`. Add the product you need to the app target: `DesignaryGlow`, `DesignaryMicButton`, or both. Either one re-exports `DesignaryCore`.

Requirements: iOS 26 or later, Xcode 26. The Metal shaders only compile through Xcode's build system, so verify with `xcodebuild`, not `swift build` or `swift test`. iOS only; no fallbacks for older systems.

## Voice Visualiser (`DesignaryGlow`)

**When to use:** the user wants ambient, voice-reactive light while the app listens: a glow that grows from the screen edge and moves with loudness and pitch.

- Put `GlowBackdrop` behind the controls in a bottom-aligned `ZStack`, ignoring the bottom safe area.
- One `VoiceTrace` in `@State`, shared with the glow. Real microphone: push readings from the audio callback. No microphone yet: `simulate: true`.
- Use any control you like to start and stop it; set `anchor` to where that control sits.
- **Layout:** phones use the bottom strip (the default). `vertical: true` (the side panel) is only for wide layouts such as an iPad in landscape: use it only when width >= 700 pt and width > height. Never on a phone.
- Read [references/glow.md](references/glow.md), and [references/core.md](references/core.md) for palettes and voice input.

## Mic Button (`DesignaryMicButton`)

**When to use:** the user wants a glass mic button that turns into a live voice meter. It is separate from the visualiser and works alone.

- Pass `level` (0...1) from the microphone, or `simulate: true`.
- If the app also uses the Voice Visualiser, give both the same `isListening` (or `progress`) and put 20 pt of bottom padding on the button so it lines up with the glow's default anchor.
- Read [references/mic-button.md](references/mic-button.md).

## Palette rule (both effects)

A palette is a **base** plus **exactly four accents**: `GlowPalette(base:accents:)` with a four-element tuple, so a wrong count does not compile. Presets: `.blue`, `.green`, `.yellow`, `.orange`, `.red`, `.berry`. Never pass an array, and never invent a fifth accent. If the app has its own colours, build a palette; otherwise use a preset.

## Microphone access

A real microphone needs `NSMicrophoneUsageDescription` in the app's Info.plist.

## Checklist before you finish

1. The reference file for each effect used was read.
2. Palette has one base and four accents.
3. If both effects are used, they share the same `isListening` / `progress`.
4. `vertical` is only used for wide layouts.
5. The project builds with `xcodebuild`.
