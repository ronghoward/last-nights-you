# Shell - Logic Model

```text
title --> night --> morning --> night ... --> victory --> title, or morning (Insomnia)
            |
            +--> caught --> night again, or run over --> title
```

- **Map knowledge**: rooms visited tonight plus every room on a past route.
- **Saving**: after each escape, purchase and capture. The save is deleted when the run ends.
- **Sound**: all streams are synthesised at start-up on a worker thread.

## Testable Properties
| Property | Category |
|---|---|
| Settings with missing or invalid values fall back to defaults | Invariant |
| A run written to disk reads back the same | Round-trip (codec tested in the night unit, file access by example) |
| Screens, HUD and audio | No PBT properties identified: presentation only |
