#!/usr/bin/env bash
# Captures every -screenshot screen from an already-booted simulator with Good Walk installed.
# Usage: bash scripts/capture-screenshots.sh "<simulator name or UDID>"
set -euo pipefail
DEVICE="${1:?simulator name or UDID}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/docs/screenshots"
mkdir -p "$OUT"

# A stalled runner can still be showing the white launch screen or the iPhone's own home screen.
# Shrunk to 600 px, those are about 9 KB and over 200 KB; the app's screens run from 27 to 91 KB.
not_drawn() {
  local probe size
  probe="$(mktemp -d)/probe.png"
  sips -Z 600 "$1" --out "$probe" >/dev/null 2>&1 || return 0
  size=$(stat -f%z "$probe")
  rm -rf "$(dirname "$probe")"
  [ "$size" -lt 16000 ] || [ "$size" -gt 150000 ]
}

for s in hook dog size breed usual reveal plan first result paywall home dogs walking log milestone stats day walkcard settings share; do
  for attempt in 1 2 3 4 5; do
    pid=$(xcrun simctl launch --terminate-running-process "$DEVICE" app.getgoodwalk.goodwalk -screenshot "$s" | awk '{print $NF}')
    sleep $((4 + attempt * 2))
    xcrun simctl io "$DEVICE" screenshot "$OUT/$s.png" >/dev/null 2>&1
    # Simulator apps are ordinary processes on the Mac, so a crash shows as a missing pid.
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "::error::Good Walk quit on the $s screen"
      sleep 10
      cat "$HOME"/Library/Logs/DiagnosticReports/GoodWalk*.ips 2>/dev/null | head -c 20000 || true
      exit 1
    fi
    not_drawn "$OUT/$s.png" || break
    echo "  $s: not drawn yet, relaunching ($attempt)"
    # Fail rather than commit the wrong screen.
    [ "$attempt" -lt 5 ] || { echo "::error::$s never drew"; exit 1; }
  done
  echo "captured $s"
done
xcrun simctl terminate "$DEVICE" app.getgoodwalk.goodwalk >/dev/null 2>&1 || true
# Downscaled copies for quick review in the repo.
cd "$OUT" && for f in $(ls *.png | grep -v '^small-'); do sips -Z 600 "$f" --out "small-$f" >/dev/null; done
