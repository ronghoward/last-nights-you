# Business Logic Model - unit: waterpark (CR12)

## Generation pipeline (data)
```
Run(seed, night)
  -> HouseLayout.generate(seed, night)
       kind = map_kind(night)            # odd -> ballpit, even -> waterpark
       open_rooms / doors / links / vents / gaps   # unchanged rules, both kinds
       themes[room]                     # same nine keys; builder maps per kind
       furniture[room]                 # ball-pit: soft-play pieces (unchanged)
                                       # waterpark: tube / scaffold / rusty_stairs / debris
  -> NightPlan.create(layout, seed, night)   # keys, hideouts - unchanged logic
  -> NavGraph.build(layout, size)            # unchanged (map-agnostic)
```

## Construction pipeline (world)
```
Night._ready()
  builder.build(layout, size)          # kind-aware looks, slides, void look
  shaft.build(layout, size)           # industrial shaft; dark bottom on waterpark
  if kind == ballpit:
      pit.build(...) / spray.build(...)   # as today
  else:
      (no ball objects; dark-water surfaces only)
  player / door / keys / hideouts / tall one   # unchanged
```

## Per-frame loop
```
Night._physics_process
  ballpit nights: pit.set_holes / pit.follow / spray.wade   # unchanged
  waterpark nights: none of the above (guarded by kind)
  fall/kill: unchanged for both kinds
```

## Text and flavour selection
All user-facing strings keyed by `layout.kind`: wall signs (SIGNS / WATERPARK_SIGNS), opening lines (OPENINGS variants), key hints, death strings (generic).

## Determinism contract
Same (seed, night) -> same kind, layout, plan, nav, look. Host and guest each regenerate independently; no protocol carries map kind, so parity relies solely on this contract.