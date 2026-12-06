#!/bin/bash
# Hidden printer-switch regression test of a branch (README procedure), then teardown.
BR=${1:-fbtest}
BRANCH=$BR /var/tmp/orcafb/bin/test-up.sh "Bambu Lab A1 0.4 nozzle" 2>&1 | tail -2
systemctl reset-failed orcafb-wm 2>/dev/null
systemd-run -q --unit=orcafb-wm --collect --uid=firebug --gid=firebug --setenv=DISPLAY=:78 --setenv=HOME=/var/tmp/orcafb/test/home /usr/bin/openbox --sm-disable
X="runuser -u firebug -- env DISPLAY=:78 xdotool"
for i in $(seq 40); do sleep 3; W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1); [ -n "$W" ] && break; done
echo "window ${W:-NONE} after $((i*3)) s"; sleep 20
W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1)
$X windowactivate $W 2>/dev/null; $X windowmove $W 0 0 windowsize $W 2560 1440; sleep 4
L=$(ls -t /var/tmp/orcafb/test/home/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer/log/debug_* | head -1)
echo "=== startup"; grep -aE "load_last_machine|follow_printer_preset_with_device|set_selected_machine[=:]" "$L" | sed -E 's/[0-9A-Z]{15,24}/<id>/g' | cut -c1-200 | tail -6
sed -e 's/sudo -u firebug env/runuser -u firebug -- env/' /var/tmp/orcafb/bin/test-drive.sh > /var/tmp/orcafb/bin/.drive.sh
sed -e 's/sudo -u firebug env/runuser -u firebug -- env/' /var/tmp/orcafb/bin/test-shot.sh > /var/tmp/orcafb/bin/.shot.sh; chmod 755 /var/tmp/orcafb/bin/.drive.sh /var/tmp/orcafb/bin/.shot.sh
sed -i 's|^S=.*|S=/var/tmp/orcafb/bin/.shot.sh|' /var/tmp/orcafb/bin/.drive.sh
bash /var/tmp/orcafb/bin/.drive.sh 2>&1 | sed -E 's/[0-9A-Z]{15,24}/<id>/g' | cut -c1-210
echo "=== alive: $(systemctl is-active orcafb-test)"
mkdir -p /var/tmp/orcafb/keep; cp /var/tmp/orcafb/test/shots/d1.png /var/tmp/orcafb/test/shots/d2.png /var/tmp/orcafb/test/shots/d4.png /var/tmp/orcafb/test/shots/d5.png /var/tmp/orcafb/keep/ 2>/dev/null
systemctl stop orcafb-wm 2>/dev/null
/var/tmp/orcafb/bin/test-down.sh
rm -f /var/tmp/orcafb/bin/.drive.sh /var/tmp/orcafb/bin/.shot.sh
