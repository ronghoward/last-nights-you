# Build Instructions

## Prerequisites
- **Build Tool**: Godot 4.7.2-stable with export templates for macOS and Windows
- **Dependencies**: GUT 9.7.1, included in `addons/`
- **Environment Variables**: none

## Build Steps
```bash
godot --headless --import
mkdir -p build/macos build/windows
godot --headless --export-release "macOS" build/macos/LastNightsYou.zip
godot --headless --export-release "Windows" build/windows/LastNightsYou.exe
```

## Build Artifacts
- `build/macos/LastNightsYou.zip`: universal app (Apple silicon and Intel), ad-hoc signed
- `build/windows/LastNightsYou.exe`: single 64-bit file

Co-op (CR6 unit 4) uses raw ENet UDP. `export_presets.cfg` sets
`app_sandbox/network_server=true` and `network_client=true`; the builds are not
sandboxed, so UDP needs no entitlement today - the flags keep co-op working if
sandboxing is ever enabled. Verify with a codesign check at export time.

## Troubleshooting
- **macOS blocks the app on another Mac**: it is not notarised. Open it once, then allow it under System Settings, Privacy & Security.
- **Windows SmartScreen warns**: the file is unsigned. Choose More info, then Run anyway.
- **Missing templates**: install them in the Godot editor under Editor, Manage Export Templates.
