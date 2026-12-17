#!/bin/bash
# ./run.sh        build the app and open it in an iPhone simulator
# ./run.sh test   run the tests
# Set SIM=<simulator id> to choose the simulator.
set -euo pipefail
cd "$(dirname "$0")"

iphones=$(xcrun simctl list devices available | grep "iPhone" || true)
pick() { grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | head -1; }
SIM=${SIM:-$(grep Booted <<<"$iphones" | pick || true)}
SIM=${SIM:-$(pick <<<"$iphones" || true)}
[ -n "$SIM" ] || { echo "No iPhone simulator found. Add one in Xcode > Settings > Components."; exit 1; }

xcb() {
  xcodebuild -quiet -project ShopVisits.xcodeproj -scheme ShopVisits \
    -destination "id=$SIM" -derivedDataPath build "$@"
}

if [ "${1:-}" = test ]; then
  xcb test -collect-test-diagnostics never
  echo "Tests passed."
  exit
fi

xcb build
xcrun simctl bootstatus "$SIM" -b >/dev/null
# Xcode 27 shows simulators in DeviceHub; earlier versions use Simulator.
xcode=$(dirname "$(xcode-select -p)")
open "$xcode/Applications/DeviceHub.app" 2>/dev/null ||
  open "$xcode/Developer/Applications/Simulator.app" 2>/dev/null ||
  echo "Couldn't open the simulator window; please open it from Xcode."
xcrun simctl install "$SIM" build/Build/Products/Debug-iphonesimulator/ShopVisits.app
xcrun simctl launch "$SIM" com.example.ShopVisits
