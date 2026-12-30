#!/bin/bash
set -euo pipefail
adb reverse tcp:54321 tcp:54321
for phase in old candidate; do
  adb install -r "/tmp/$phase.apk"
  adb logcat -c
  adb shell am start -W -n com.qamvio.qamvio_pos/.MainActivity
  for i in $(seq 1 120); do
    adb logcat -d -s flutter > /tmp/test-log
    if grep -q "QA_OK_$phase" /tmp/test-log; then break; fi
    if grep -q QA_ERROR /tmp/test-log; then break; fi
    sleep 2
  done
  grep QA_ /tmp/test-log || true
  grep -q "QA_OK_$phase" /tmp/test-log || { tail -40 /tmp/test-log; exit 1; }
  adb shell am force-stop com.qamvio.qamvio_pos
done
