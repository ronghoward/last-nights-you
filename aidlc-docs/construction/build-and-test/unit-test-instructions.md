# Unit Test Execution

```bash
godot --headless --import
godot --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd
```

- **Expected**: 52 tests pass
- **Property tests** use a fixed seed. To explore others: `PROP_SEED=123 godot --headless ...`. A failure prints the seed and the smallest failing input.
- There is no CI pipeline yet. When one is added, the command above runs everything, property tests included (PBT-08).
