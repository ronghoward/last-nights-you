# Frontend Components - Unit 1: world (CR6)

| Component | Change | State | Behaviour |
|---|---|---|---|
| Hud battery meter | New | charge 0..1, low, locked_out | A small battery icon bottom-left beside stamina. Shown while the flashlight is on or charging and for 3 s after a toggle. Turns amber below 20% and red and blinking when locked out (no blinking with Reduce flashing) |
| Hud fall fade | New | fade 0..1 | Fades to black from -12 m to -30 m; holds 1.5 s; fades back in after the respawn |
| Hud prompts | Changed | | "Climb" near a ladder or net, using the Controls label; the lantern prompt becomes "Flashlight" |
| Hud danger, eye, warning | Idle | | No monster in unit 1; hidden until unit 2 |
| DreamMap | Changed | current floor | Shows only the floor you are on, with "Fl.1/Fl.2/Fl.3" at the top; ladders, nets and ramps drawn as symbols, gaps as hatched squares, tonight's route; past-self routes removed |
| Controls | Changed | | "lantern" action renamed "flashlight" (same keys F and Y); Use also grabs ladders |
| Title backdrop | Changed | | The pale body in the title backdrop is removed with the echo code (plain backdrop until the lobby in unit 3) |
