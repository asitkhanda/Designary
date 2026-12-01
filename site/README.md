# Website notes

These are rules for the designary.dev website, which is not built yet. Do not build it from this file alone.

## Effect pages

The site lists two separate effects, each with its own page and its own playground:

- **Voice Visualiser** (`DesignaryGlow`): the main effect.
- **Mic Button** (`DesignaryMicButton`): optional and independent. Its page may show it together with the visualiser, but never presents the visualiser as needing it.

Each page offers its own "Copy prompt" button, serving `skills/designary/COPY_PROMPT_VOICE_VISUALISER.md` or `skills/designary/COPY_PROMPT_MIC_BUTTON.md`.

## Playground: where the side panel may appear

The Voice Visualiser playground shows the left/right side-panel glow (`vertical: true`) **only inside an iPad (landscape) frame**. The iPhone frame **only ever shows the bottom strip**.

Consequences for the playground:

- There is no `vertical` (or "side panel") control for the iPhone frame.
- The iPad-landscape frame implies `vertical: true`; it is chosen by picking the frame, not by a separate toggle.
- An iPad portrait frame, if offered, shows the bottom strip.
- The library and the demo app follow the same rule: the demo only offers "Side panel" when the layout is wide (width >= 700 pt and wider than tall), the `isWide` test used in the docs examples.
- Any generated code or "Copy prompt" text must carry the same rule: `vertical: true` only for wide layouts.
- The Mic Button playground has no side-panel control of its own. If it is shown beside the visualiser in an iPad landscape frame, it follows the visualiser's layout.

## Other constraints

- The web glow is a re-implementation; the iOS library stays the reference. Compare against demo-app screenshots.
- Keep the site's text, prompts and skill free of references to any tool vendor.
