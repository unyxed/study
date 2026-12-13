# Study — design notes

Plugin-local tokens and principles. The shell owns the real theme
(`Style.*`, Swan Lake light theme); this file records how Study uses it.

## Tokens (via shell `Style` / `Commons.Color`)

- Text: `popups.text` (#121212 ink), secondary at 62% alpha, muted captions
- Accent: shell accent (#1a1a1a) — sand, selections, active states
- Urgent red only for destructive / done-attention states
- Type: shell font family; clock in `displayLarge`, section titles `subtitle`,
  controls `bodySmall`/`caption`
- Radius: `Style.cornerRadius` everywhere; dots fully round
- Motion: `Style.duration()` only, ease-out, ≤300ms; flip 260ms,
  stream tick 850ms loop; honor `Style.reduceMotion`

## Principles

- Function first, no decoration: every element answers "what can I do here".
- One memorable object: the dot-matrix hourglass. Everything else is quiet.
- Glass, not diagram: rounded bulbs pinching fast at the neck; round grains;
  empty glass barely visible (10%).
- Density over air: cut padding/gaps before cutting control sizes.
- Plain-text everywhere user data renders; markup-neutral tooltips.
