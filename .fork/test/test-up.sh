#!/bin/bash
# Hidden test of the fb OrcaSlicer build on firebug: copied config, Xvfb :78, private D-Bus.
# usage: test-up.sh "<printer preset name to start with>"
# Never touches Jay's display :0, his config dir, or his Orca Cloud login (token file excluded).
set -euo pipefail
PRESET=${1:-"Bambu Lab A1 0.4 nozzle"}
T=/var/tmp/orcafb/test
H=$T/home
SRC=/home/firebug/.var/app/com.orcaslicer.OrcaSlicer
DST=$H/.var/app/com.orcaslicer.OrcaSlicer

systemctl stop orcafb-test 2>/dev/null || true
mkdir -p "$DST" "$T/run" "$T/shots"
rsync -a --delete \
  --exclude 'config/OrcaSlicer/log/' --exclude 'config/OrcaSlicer/user_backup-*' \
  --exclude 'orca_refresh_token.sec' --exclude '*.lock' \
  "$SRC/" "$DST/"
python3 - "$DST/config/OrcaSlicer/OrcaSlicer.conf" "$PRESET" <<'EOF'
import json,sys
p,preset=sys.argv[1],sys.argv[2]
d=json.load(open(p))
d.setdefault("presets",{})["machine"]=preset
d["app"]["sync_user_preset"]=False          # no Orca Cloud traffic from the test copy
open(p,"w").write(json.dumps(d,indent=4))
print("conf: presets.machine =",preset,"| last_selected_machine =",d.get("last_selected_machine"))
EOF
chown -R firebug:firebug "$T"; chmod 700 "$T/run"

if ! systemctl is-active -q orcafb-xvfb; then
  systemd-run --unit=orcafb-xvfb --collect --uid=firebug --gid=firebug /usr/bin/Xvfb :78 -screen 0 2560x1440x24 -nolisten tcp
  sleep 2
fi
systemd-run --unit=orcafb-test --collect --uid=firebug --gid=firebug \
  -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
  --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug \
  --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
  /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=${BRANCH:-fb} com.orcaslicer.OrcaSlicer
echo "started; log dir: $DST/config/OrcaSlicer/log"
