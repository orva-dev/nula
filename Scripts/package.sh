#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ $# -ne 2 ]]; then
  echo "Usage: $0 RELEASE_EXECUTABLE NEW_OUTPUT_DIRECTORY" >&2
  exit 64
fi
BIN="$1"
OUT="$2"
[[ -x "$BIN" && -f "$BIN" ]] || { echo "Executable not found: $BIN" >&2; exit 1; }
[[ ! -e "$OUT" && ! -L "$OUT" ]] || { echo "Output already exists: $OUT" >&2; exit 1; }
mkdir "$OUT"
OUT="$(cd "$OUT" && pwd -P)"
APP="$OUT/Nula.app"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/nula-package.XXXXXX")"
trap 'rm -rf -- "$STAGE"' EXIT
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$STAGE/dmg"
cp "$BIN" "$APP/Contents/MacOS/Nula"
cp "$ROOT/Resources/AppIcon.icns" "$ROOT/Resources/Mark.png" "$APP/Contents/Resources/"
if [[ -d "$ROOT/Resources/Wallpapers" ]]; then
  mkdir -p "$APP/Contents/Resources/Wallpapers"
  cp "$ROOT/Resources/Wallpapers/"*.jpg "$APP/Contents/Resources/Wallpapers/"
fi
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleDisplayName</key><string>Nula</string>
<key>CFBundleExecutable</key><string>Nula</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIdentifier</key><string>dev.orva.nula</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>Nula</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSSupportsAutomaticGraphicsSwitching</key><true/>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>Web URL</string><key>CFBundleURLSchemes</key><array><string>http</string><string>https</string></array></dict></array>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
codesign --verify --strict --verbose=2 "$APP"
ditto "$APP" "$STAGE/dmg/Nula.app"
ln -s /Applications "$STAGE/dmg/Applications"
hdiutil create -volname Nula -srcfolder "$STAGE/dmg" -format UDZO "$OUT/Nula.dmg"
printf 'App: %s\nDMG: %s\n' "$APP" "$OUT/Nula.dmg"
