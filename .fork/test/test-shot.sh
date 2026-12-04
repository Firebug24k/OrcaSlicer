#!/bin/bash
# Screenshot the hidden test display, and print the device-selection log lines of the test run.
# usage: test-shot.sh <name>
T=/var/tmp/orcafb/test
N=${1:-shot}
sudo -u firebug env DISPLAY=:78 timeout 15 import -window root "$T/shots/$N.png" && echo "$T/shots/$N.png"
L=$(ls -t $T/home/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer/log/debug_* 2>/dev/null | head -1)
[ -n "$L" ] && grep -aE "Current OrcaSlicer Version|switch_printer_agent|set_selected_machine[=:]|load_last_machine|follow_printer_preset_with_device|select new cloud machine|Tab::select_preset|select preset" "$L" | cut -c1-220 | tail -${LINES_N:-25}
