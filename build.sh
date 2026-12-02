#!/bin/bash
# Builds RemindMe.app. Pass --install to copy it to ~/Applications and open it, or --dmg to package a DMG.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/RemindMe.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -parse-as-library \
  -target "$(uname -m)-apple-macos14.0" \
  Sources/*.swift \
  -o "$APP/Contents/MacOS/RemindMe"

cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

if [[ "${1:-}" == "--dmg" ]]; then
  STAGE="build/dmg"
  RW="build/RemindMe-rw.dmg"
  DMG="build/RemindMe.dmg"
  rm -rf "$STAGE" "$RW" "$DMG"
  mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  cp Resources/AppIcon.icns "$STAGE/.VolumeIcon.icns"

  # Build read-write, flag the volume as having a custom icon, then compress.
  hdiutil create -volname "Remind Me" -srcfolder "$STAGE" -ov -format UDRW "$RW" >/dev/null
  MOUNT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | awk -F'\t' '/\/Volumes\//{print $NF}')"
  SetFile -a C "$MOUNT"
  hdiutil detach "$MOUNT" -quiet
  hdiutil convert "$RW" -format UDZO -o "$DMG" >/dev/null
  rm -rf "$STAGE" "$RW"

  # Give the .dmg file itself the app icon in Finder.
  swift scripts/SetFileIcon.swift Resources/AppIcon.icns "$DMG"
  echo "Created $DMG"
fi

if [[ "${1:-}" == "--install" ]]; then
  DEST="$HOME/Applications/RemindMe.app"
  pkill -x RemindMe 2>/dev/null || true
  mkdir -p "$HOME/Applications"
  rm -rf "$DEST"
  cp -R "$APP" "$DEST"
  open "$DEST"
  echo "Installed and opened $DEST"
fi
