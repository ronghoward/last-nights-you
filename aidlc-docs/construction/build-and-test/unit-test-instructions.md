# Unit Test Execution

```bash
godot --headless --import
godot --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd
```

- **Expected**: 129 tests pass, 1158 asserts, "All tests passed!" (GUT 9.7.1, driven by `.gutconfig.json`: `tests/` recursively, `test_*.gd`).
- **Note**: GUT's exit code is not proof of passing - its early-error paths also exit 0. Grep the summary for "Passing Tests" / "[Failed]".
- **Property tests** use a fixed seed. To explore others: `PROP_SEED=123 godot --headless ...`. A failure prints the seed and the smallest failing input.
- After adding a new `class_name` file, run `godot --headless --path . --import` first so the `.uid` is generated.
- There is no CI pipeline yet. When one is added, the command above runs everything, property tests included (PBT-08).