#!/bin/bash
# Build Caret Cursor. Nothing is installed.
#   ./build.sh          universal (arm64 + x86_64) app and build/Caret-Cursor.zip
#   ./build.sh --local  app for this Mac's architecture only, no zip
set -euo pipefail

usage() { sed -n '2,4s/^# \{0,1\}//p' "$0"; }

LOCAL=0
case "${1:-}" in
  "") ;;
  --local) LOCAL=1 ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
[ $# -le 1 ] || { usage >&2; exit 2; }

cd "$(dirname "$0")"

EXECUTABLE=CaretCursor
MIN_MACOS=14.0
APP="build/Caret Cursor.app"
ZIP="build/Caret-Cursor.zip"

shopt -s nullglob
SOURCES=(Sources/*.swift)
[ ${#SOURCES[@]} -gt 0 ] || { echo "error: no Swift files in Sources/" >&2; exit 1; }

FLAGS=(-swift-version 5 -O -whole-module-optimization -module-name "$EXECUTABLE")
# Without main.swift the entry point is @main, which needs library parsing.
[ -f Sources/main.swift ] || FLAGS+=(-parse-as-library)

if [ "$LOCAL" = 1 ]; then ARCHS=("$(uname -m)"); else ARCHS=(arm64 x86_64); fi

mkdir -p build
STAGE="$(mktemp -d build/.stage.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT

# Compile each architecture in parallel, then check every exit status.
PIDS=()
SLICES=()
for arch in "${ARCHS[@]}"; do
  echo "Compiling $arch"
  xcrun --sdk macosx swiftc "${FLAGS[@]}" -target "$arch-apple-macosx$MIN_MACOS" \
    "${SOURCES[@]}" -o "$STAGE/$arch" &
  PIDS+=($!)
  SLICES+=("$STAGE/$arch")
done
STATUS=0
for pid in "${PIDS[@]}"; do wait "$pid" || STATUS=1; done
[ "$STATUS" = 0 ] || { echo "error: compilation failed" >&2; exit 1; }

BUNDLE="$STAGE/app"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
lipo -create "${SLICES[@]}" -output "$BUNDLE/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$BUNDLE/Contents/Info.plist"
cp Resources/AppIcon.icns "$BUNDLE/Contents/Resources/AppIcon.icns"
cp Resources/Caret.metal "$BUNDLE/Contents/Resources/"
printf 'APPL????' > "$BUNDLE/Contents/PkgInfo"

# Replace the old output only after a successful build. A zip from an earlier
# build would not match the new app, so remove it too.
rm -rf "$APP" "$ZIP"
mv "$BUNDLE" "$APP"
xattr -cr "$APP"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/$EXECUTABLE"))"

if [ "$LOCAL" = 0 ]; then
  ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
  echo "Built $ZIP"
fi
