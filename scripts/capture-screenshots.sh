#!/usr/bin/env bash
# Captures every -screenshot screen from an already-booted simulator with Good Walk installed.
# Usage: bash scripts/capture-screenshots.sh "<simulator name or UDID>"
set -euo pipefail
DEVICE="${1:?simulator name or UDID}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/docs/screenshots"
mkdir -p "$OUT"

# A stalled runner can still be showing the white launch screen. Shrunk to 600 px, that is about
# 9 KB; the plainest real screen is about 27 KB.
looks_blank() {
  local probe size
  probe="$(mktemp -d)/probe.png"
  sips -Z 600 "$1" --out "$probe" >/dev/null 2>&1 || return 0
  size=$(stat -f%z "$probe")
  rm -rf "$(dirname "$probe")"
  [ "$size" -lt 16000 ]
}

for s in hook dog size breed usual reveal plan first result paywall home dogs walking log milestone stats day walkcard settings share; do
  for attempt in 1 2 3 4 5; do
    xcrun simctl launch --terminate-running-process "$DEVICE" app.getgoodwalk.goodwalk -screenshot "$s" >/dev/null
    sleep $((4 + attempt * 2))
    xcrun simctl io "$DEVICE" screenshot "$OUT/$s.png" >/dev/null 2>&1
    looks_blank "$OUT/$s.png" || break
    echo "  $s: blank frame, relaunching ($attempt)"
    # Fail rather than commit a white screen.
    [ "$attempt" -lt 5 ] || { echo "::error::$s never drew"; exit 1; }
  done
  echo "captured $s"
done
xcrun simctl terminate "$DEVICE" app.getgoodwalk.goodwalk >/dev/null 2>&1 || true
# Downscaled copies for quick review in the repo.
cd "$OUT" && for f in $(ls *.png | grep -v '^small-'); do sips -Z 600 "$f" --out "small-$f" >/dev/null; done
