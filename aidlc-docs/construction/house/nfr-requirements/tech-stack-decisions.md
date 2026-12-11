# Tech Stack Decisions (whole project)

| Choice | Reason |
|---|---|
| Godot 4.7.2, statically typed GDScript | Requested engine and language. Version installed here |
| Forward+, OpenGL fallback | Good lighting, still starts on older PCs |
| GUT 9.7.1 | Standard GDScript test runner |
| In-project PBT harness, `tests/support/prop.gd` | No GDScript framework exists. Supports domain generators, shrinking and seeds |
| No imported art or audio | Originality, small download |
| Fixed PBT seed by default, `PROP_SEED` to vary | Repeatable runs |
