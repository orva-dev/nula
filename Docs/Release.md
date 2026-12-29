# Release & Packaging Guide

Nula is licensed under the [MIT License](../LICENSE). All icon artwork (`Brand/`, `Resources/`, `Scripts/render_icons.swift`) and bundled orbital wallpapers (`Resources/Wallpapers/`) are original project assets.

## Building a Local `.app` and `.dmg`

1. Verify tests and build the release executable:
   ```bash
   swift test
   swift build -c release
   ```
2. Package into a fresh output directory (the output path must not exist yet):
   ```bash
   ./Scripts/package.sh .build/release/Orbit /tmp/nula-release
   ```
   This produces:
   - `/tmp/nula-release/Nula.app` (`CFBundleIdentifier`: `dev.orva.nula`, ad-hoc signed and verified with `codesign --verify --strict`)
   - `/tmp/nula-release/Nula.dmg` (compressed UDZO disk image with `/Applications` symlink)
3. Inspect the bundle (`Info.plist`, resources, wallpapers, icons) and test on a clean macOS 15+ profile before publishing a GitHub Release.

## Code Signing Note

`Scripts/package.sh` signs builds ad hoc (`codesign --sign -`). For Gatekeeper-notarized public distribution without a right-click bypass, sign with a Developer ID Application certificate and submit `Nula.dmg` via `xcrun notarytool`.
