#!/bin/bash
# Tear down the hidden test: stop the test OrcaSlicer (only processes on DISPLAY=:78), Xvfb, and
# delete the copied config (it holds Jay's Bambu login).
T=/var/tmp/orcafb/test
systemctl stop orcafb-test 2>/dev/null || true
for p in $(pgrep -f '[o]rca-slicer'); do
  if tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -qx 'DISPLAY=:78'; then kill -TERM "$p"; echo "stopped test orca pid $p"; fi
done
sleep 3
systemctl stop orcafb-xvfb 2>/dev/null || true
[ "${KEEP:-0}" = 1 ] || rm -rf "$T/home" "$T/run" "$T/shots"
echo "test torn down"
