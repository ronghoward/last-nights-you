# Frontend Components - Unit 2: monster (CR6)

| Component | Change | Behaviour |
|---|---|---|
| Hud subtitles | New | Bottom-centre, pale text on a soft dark band, styled as its voice (spaced letters, a slight tremble when Reduce flashing is off); timing per L6; always on |
| Hud danger heartbeat | Re-enabled | Driven by `TallOne.pressure_on(player)` (closeness and state), as nearest_pressure was |
| Hud eye | Re-enabled | Shows the monster's alert towards you (0..1), like suspicion before |
| Jumpscare overlay | New | Shake, flash and black fade per J1-J3; blocks input until finished |
| Glitch overlay | New | The 0.3 s tear for meta lines (MW3); none with Reduce flashing |
| Hideout prompt and fingers | Changed | "Hide (it checked here before)" and fingers marks on checked hideouts (HD4) |
| Map | Changed | No monster on the map (as before, unless a Habit says otherwise) |
