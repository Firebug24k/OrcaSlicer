#!/bin/bash
# Drive the hidden test window through the rest of the checks. Coordinates are for 2560x1440.
X="sudo -u firebug env DISPLAY=:78 xdotool"
S=/var/tmp/orcafb/bin/test-shot.sh
click() { $X mousemove "$1" "$2"; sleep 0.3; $X click 1; }
L=$(ls -t /var/tmp/orcafb/test/home/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer/log/debug_* | head -1)
mark() { echo "=== $1"; }

mark "Device tab (expect X1C)"; click 470 54; sleep 6; LINES_N=0 $S d1
mark "Prepare + Sync (expect sync dialog, not the mismatch warning)"; click 144 54; sleep 3; click 458 114; sleep 6; LINES_N=0 $S d2
$X key Escape; sleep 2; LINES_N=0 $S d2b
mark "Dropdown -> H2D"; click 120 172; sleep 2; LINES_N=0 $S d3a; click 147 344; sleep 7; LINES_N=0 $S d3
mark "Device tab (expect H2D)"; click 470 54; sleep 6; LINES_N=0 $S d4
mark "Back to Prepare (no auto nozzle sync expected)"; click 144 54; sleep 5; LINES_N=0 $S d5
mark "log"
grep -aE "switch_printer_agent bbl|follow_printer_preset|set_selected_machine[=:]|select new cloud|sync_extruder_list|pop_warning|INCONSISTENT|need_auto_sync" "$L" | cut -c1-200 | tail -20
