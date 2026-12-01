# Changelog

## Unreleased
- Docs restructure: the Voice Visualiser (DesignaryGlow) leads the README; the Mic Button is documented separately (docs/mic-button.md) as an optional, independent product. The skill has separate sections and references per effect, and one copy prompt per effect (COPY_PROMPT_VOICE_VISUALISER.md, COPY_PROMPT_MIC_BUTTON.md). New guide: docs/pitch-detection.md. Website notes list the two effects as separate pages.
- DesignaryCore: GlowPalette (base + 4 accents, six presets), VoiceTrace, PitchDetector (any sample rate), Motion, LevelFollower.
- DesignaryGlow: GlowBackdrop (Metal glow, isListening or raw progress, anchor, side-panel mode).
- DesignaryMicButton: MicButton (glass orb to pill, liquid orb, pluggable glyph).
- Core: effectClock environment value to freeze animation for snapshots.
- README, agent skill (skills/designary/), copy-paste prompt and website notes (site/README.md); doc examples are compiled by DocExamples.swift.
- Demo: the side-panel switch appears only on wide layouts.
- Demo: iOS demo app (Demo/, generated with xcodegen from Demo/project.yml).
