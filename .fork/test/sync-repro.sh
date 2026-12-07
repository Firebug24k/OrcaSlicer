#!/bin/bash
# Hidden repro of the AMS-sync abort: open a project in <branch>, click Sync on Prepare, report whether it died.
# usage: sync-repro.sh <branch> <project.3mf> [printer preset]
BR=${1:-fb}; SRCF="$2"; PRESET=${3:-"Bambu Lab H2D 0.4 nozzle"}
T=/var/tmp/orcafb/test; H=$T/home
BRANCH=$BR /var/tmp/orcafb/bin/test-up.sh "$PRESET" >/dev/null 2>&1
systemctl stop orcafb-test 2>/dev/null; systemctl reset-failed orcafb-test orcafb-wm 2>/dev/null
cp "$SRCF" $H/repro.3mf; chown firebug:firebug $H/repro.3mf
systemd-run -q --unit=orcafb-wm --collect --uid=firebug --gid=firebug --setenv=DISPLAY=:78 --setenv=HOME=$H /usr/bin/openbox --sm-disable
START=$(date '+%F %T')
systemd-run -q --unit=orcafb-test --collect --uid=firebug --gid=firebug -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
  --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
  /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=$BR com.orcaslicer.OrcaSlicer $H/repro.3mf
X="runuser -u firebug -- env DISPLAY=:78 xdotool"
for i in $(seq 30); do timeout 5 sleep 3; W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1); [ -n "$W" ] && break; done
for i in 1 2 3 4; do timeout 8 sleep 6; done
W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1)
$X windowactivate $W 2>/dev/null; $X windowmove $W 0 0 windowsize $W 2560 1440; timeout 6 sleep 4
for w in $($X search --onlyvisible --name "." 2>/dev/null); do n=$($X getwindowname $w); [ -n "$n" ] && echo "  window: $n"; done | sort -u | head -6
runuser -u firebug -- env DISPLAY=:78 timeout 15 import -window root $T/shots/r1.png; cp $T/shots/r1.png /var/tmp/orcafb/repro-$BR-1.png
echo "alive before Sync: $(systemctl is-active orcafb-test)"
$X mousemove 458 114; timeout 2 sleep 0.4; $X click 1
for i in 1 2; do timeout 8 sleep 6; done
runuser -u firebug -- env DISPLAY=:78 timeout 15 import -window root $T/shots/r2.png; cp $T/shots/r2.png /var/tmp/orcafb/repro-$BR-2.png
echo "alive after Sync:  $(systemctl is-active orcafb-test)"
L=$(ls -t $H/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer/log/debug_* 2>/dev/null | head -1)
grep -aE "Show SyncAmsInfoDialog|reset_and_sync_ams_list|follow_printer_preset_with_device|sync_extruder_list|pop_warning|select_preset_by_name.*machine|load_ams_list" "$L" | sed -E 's/^\[[a-z]+\]\s+[0-9-]+ ([0-9:.]+)\[Thread [0-9a-fx]+\]:/\1 /; s/[0-9A-Z]{15,24}/<id>/g' | cut -c1-160 | tail -5
grep -aE "Assertion|terminate called" $T/run.log | tail -2 | sed -E 's|.*bits/||' | cut -c1-220
coredumpctl list --no-pager --since "$START" 2>/dev/null | grep -i orca | awk '{print "coredump:",$2,$3,"signal",$8}'
systemctl stop orcafb-wm 2>/dev/null
/var/tmp/orcafb/bin/test-down.sh
