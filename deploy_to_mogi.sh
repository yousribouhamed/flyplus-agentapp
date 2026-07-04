#!/bin/bash
# Build + install + launch Fly+ Agent on the iPhone "Mogi".
# Prereqs (one-time):
#   1. Open Xcode ▸ Settings ▸ Accounts ▸ "+" ▸ add your Apple ID.
#   2. Connect Mogi by cable, unlock it, tap "Trust This Computer".
# Then just run:  ./deploy_to_mogi.sh
set -e
cd "$(dirname "$0")"

DEVICE_NAME="Mogi"
BUNDLE_ID="com.flyplus.agent"
# Set this to your Team ID (T6PC223MPK = personal, 2J36KMHNM9 = Ahoy dmcc)
TEAM="${DEVELOPMENT_TEAM:-T6PC223MPK}"

echo "▸ Locating $DEVICE_NAME ..."
CORE_DEVICE_ID=$(xcrun devicectl list devices 2>/dev/null | awk -v n="$DEVICE_NAME" '$1 == n {print $3; exit}')
XCODE_DEVICE_ID=$(xcrun xctrace list devices 2>/dev/null | awk -v n="$DEVICE_NAME" '$0 ~ "^" n " \\(" {gsub(/[()]/, "", $NF); print $NF; exit}')
if [ -z "$CORE_DEVICE_ID" ] || [ -z "$XCODE_DEVICE_ID" ]; then
  echo "✗ $DEVICE_NAME not found. Connect it by cable and unlock it."; exit 1
fi
echo "  found: $XCODE_DEVICE_ID"

echo "▸ Building (signed, team $TEAM) ..."
xcodebuild \
  -project FlyPlusAgent.xcodeproj \
  -scheme FlyPlusAgent \
  -destination "id=$XCODE_DEVICE_ID" \
  -configuration Debug \
  -derivedDataPath build \
  -allowProvisioningUpdates \
  CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" \
  build

APP="build/Build/Products/Debug-iphoneos/Fly+ Agent.app"
echo "▸ Installing onto $DEVICE_NAME ..."
xcrun devicectl device install app --device "$CORE_DEVICE_ID" "$APP"

echo "▸ Launching ..."
xcrun devicectl device process launch --device "$CORE_DEVICE_ID" "$BUNDLE_ID"
echo "✓ Done — Fly+ Agent is running on $DEVICE_NAME."
