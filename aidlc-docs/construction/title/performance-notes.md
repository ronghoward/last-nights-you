# GPU performance notes (parked 2026-12-14, for a later review)

Why: the user saw the GPU at 100% while playing (Apple M5 Max, fullscreen on
the built-in 3456x2234 display, Detailed graphics on, 60 fps limit).

## What shipped (CR7 follow-ups, v2.3.0)
- **Title screen** backdrop in a light mode (no SDFGI, volumetric fog, SSR,
  SSIL), 3D at half scale, capped at 30 fps: title GPU 100% -> ~10%.
- **Background**: 10 fps when the window loses focus.
- **Frame rate limit** setting: 30 / 60 / 120 / Unlimited, default 60 (nights).
- **Auto resolution** (`src/shell/resolution_governor.gd`): Detailed keeps every
  effect; internal 3D height moves between 900 and 2160 lines (90-line steps,
  MetalFX Temporal / FSR 2 upscale) aiming at 75% GPU load. Godot 4.7 on Metal
  reports **no GPU time** (viewport measure and RenderingDevice timestamps are
  0), so the governor probes: every 6 s the cap is lifted for 0.5 s and the
  uncapped frame time is the real cost. A missed capped second steps down at once.
  Unlimited = full resolution, governor off.

## Measurements (fullscreen 3456x2168, Detailed, seed 35 night 1, autopilot)
Uncapped frame rate by internal render height:

| Height | fps |
|---|---|
| 2160 (old fixed) | ~25 |
| 1440 | ~41 |
| 1080 | ~55 |
| Detailed off (0.40 scale) | 120 (vsync) |

With auto resolution:
- **60 fps limit**: governor drops to the 900-line floor and still measures
  0.86-1.0 load -> GPU still near 100%. Not solvable by resolution alone.
- **30 fps limit**: holds 30 at 71-91% scale, measured load ~0.5-0.9.

Cost breakdown at full resolution (~35 ms/frame), switching parts off
(`autopilot ... off=part+part`):

| Off | Frame | Saving |
|---|---|---|
| nothing | ~35 ms | - |
| real balls (BallPit, ~13k instances, ~1.2M tris, 9 m reach) | 27 ms | **~9 ms** |
| SDFGI | 32.5 ms | ~3 ms |
| SSR + SSAO + SSIL | 33 ms | ~3 ms |
| volumetric fog | 34 ms | ~1.5 ms |
| depth of field | 34 ms | ~1 ms |
| shadows, ball sea stand-in | ~35 ms | ~0 |
| all effects | 23.4 ms | ~12 ms |
| all effects + balls + sea | 14 ms | ~21 ms |

Remaining ~14 ms is the base scene (house, lighting, surface shaders) at ~4K.

## Options not yet taken (user: "not now")
1. **Cheaper balls** (recommended first): BallPit reach 9 m -> ~6 m (count
   -55%) with the ball sea taking over sooner; fewer segments in the far ring
   (8x4 now). Expected ~4-5 ms. Check the near/far seam in screenshots.
2. Trim Detailed's effects: SDFGI cascades 4 -> 3 or larger cells, fog volume
   128x96 -> smaller, SSIL off; ~1-3 ms each. Compare screenshots.
3. A Quality preset (High / Balanced / Low) - offered, user preferred auto resolution.
4. Default Frame rate limit 30 for Detailed on high-DPI fullscreen.

## How to measure again
- `DREAMHOUSE_FPS=1 godot --path . res://tools/autopilot.tscn -- seed=35 nights=1 fullscreen=1 fps=0 [detailed=0] [off=balls+sdfgi+...]`
  prints fps, median/worst frame, window, 3D scale, governor load every 2 s.
  The window must have focus (unfocused = 10 fps cap).
- System GPU %: `ioreg -r -d 1 -c IOAccelerator | grep -o '"Device Utilization %"=[0-9]*'`
  (busy time at the current clock; Apple GPUs lower their clock under light load).
