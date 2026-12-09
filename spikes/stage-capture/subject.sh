#!/bin/sh
# Run one vids driver as the subject (a background, pid-mode Tug-apptest window) and record
# that window from outside with ScreenCaptureKit while Tug's own burst records it from inside.
#
#   subject.sh [shot] [seconds]      # default: short-time, 330
#
# Everything is written under $STAGE_SPIKE_OUT (default /tmp/stage-spike): the recorder's report
# in out-record/, the driver's own frames in shots/, and the driver's log in vid.log.
set -u
OUT=${STAGE_SPIKE_OUT:-/tmp/stage-spike}
APP=$HOME/Applications/StageSpike.app
VIDS=${VIDS_REPO:-/Users/kocienda/Mounts/u/vids}
SHOT=${1:-short-time}
SECS=${2:-330}
export TUG_SHOTS_OUT=$OUT/shots
mkdir -p "$OUT"
rm -rf "$OUT/out-record" "$OUT/out-windows" "$TUG_SHOTS_OUT"
cd "$VIDS" || exit 1
./vid shot "$SHOT" --record-only >"$OUT/vid.log" 2>&1 &
VID=$!
i=0
while [ $i -lt 240 ]; do
  kill -0 $VID 2>/dev/null || { echo "driver ended before a window appeared"; tail -15 "$OUT/vid.log"; exit 1; }
  rm -rf "$OUT/out-windows"
  /usr/bin/open -n -W -g "$APP" --args windows --bundle-id dev.tugapp.app.apptest --out "$OUT/out-windows"
  if grep -q '"id"' "$OUT/out-windows/windows.json" 2>/dev/null; then break; fi
  sleep 2; i=$((i + 1))
done
echo "window seen after about $((i * 2)) s"
/usr/bin/open -n -W -g "$APP" --args record --bundle-id dev.tugapp.app.apptest --seconds "$SECS" --fps 30 --out "$OUT/out-record"
echo "recorder exit: $?"
wait $VID
echo "driver exit: $?"
tail -4 "$OUT/vid.log"
