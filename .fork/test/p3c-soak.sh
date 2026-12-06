#!/bin/bash
# Hidden soak test: does this build survive receiving the P3C's status messages?
# usage: p3c-soak.sh <flatpak branch> <minutes>     (never Jay's display or config; copy deleted at the end)
set -uo pipefail
BR=${1:-fb}; MIN=${2:-10}
T=/var/tmp/orcafb/test; H=$T/home
SRC=/home/firebug/.var/app/com.orcaslicer.OrcaSlicer; DST=$H/.var/app/com.orcaslicer.OrcaSlicer
if pgrep -f '[o]rca-slicer' >/dev/null; then echo "NOTE: an OrcaSlicer is running on firebug right now (not touched)"; fi
systemctl stop orcafb-test 2>/dev/null; systemctl reset-failed orcafb-test 2>/dev/null
mkdir -p "$DST" "$T/run" "$T/shots"
rsync -a --delete --exclude 'config/OrcaSlicer/log/' --exclude 'config/OrcaSlicer/user_backup-*' \
  --exclude 'orca_refresh_token.sec' --exclude '*.lock' "$SRC/" "$DST/"
P3=$(python3 - "$DST/config/OrcaSlicer/OrcaSlicer.conf" "$SRC/config/OrcaSlicer/log" <<'PY'
import json,sys,re,glob,os
conf,logdir=sys.argv[1],sys.argv[2]
P3=None
for f in sorted(glob.glob(logdir+'/debug_*'),key=os.path.getmtime,reverse=True)[:6]:
    for l in open(f,errors='replace'):
        m=re.search(r'product_name":"Bambu Lab P3C","sn":"([0-9A-Z]+)"',l)
        if m: P3=m.group(1); break
    if P3: break
d=json.load(open(conf))
d["app"]["sync_user_preset"]=False
d["app"]["device_follows_printer_preset"]=False        # stay on the P3C; do not follow the preset to the H2D
lsm=d.get("last_selected_machine")
if isinstance(lsm,dict): lsm["bbl"]=P3
else: d["last_selected_machine"]=P3
open(conf,"w").write(json.dumps(d,indent=4))
print(P3 or "")
PY
)
[ -z "$P3" ] && { echo "could not find the P3C serial in the logs"; exit 2; }
chown -R firebug:firebug "$T"; chmod 700 "$T/run"
systemctl is-active -q orcafb-xvfb || { systemd-run -q --unit=orcafb-xvfb --collect --uid=firebug --gid=firebug /usr/bin/Xvfb :78 -screen 0 2560x1440x24 -nolisten tcp; sleep 2; }
START=$(date '+%F %T')
systemd-run -q --unit=orcafb-test --collect --uid=firebug --gid=firebug \
  -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
  --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
  /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=$BR com.orcaslicer.OrcaSlicer
echo "started branch=$BR at $START, soaking up to $MIN min"
END=$(( $(date +%s) + MIN*60 )); RESULT="SURVIVED $MIN min"
while [ $(date +%s) -lt $END ]; do
  sleep 10
  if ! systemctl is-active -q orcafb-test; then RESULT="DIED after $(( $(date +%s) - $(date -d "$START" +%s) )) s"; break; fi
done
L=$(ls -t $DST/config/OrcaSlicer/log/debug_* 2>/dev/null | head -1)
python3 - "$L" "$P3" <<'PY'
import sys,re,json
f,P3=sys.argv[1],sys.argv[2]
pat=re.compile(r'parse_json: dev_id=([0-9A-Z]+), origin playload=(.*)$')
n=dict(p3c=0,p3c_ext=0,p3c_missing=0,other=0); ver=None; last=None
for l in open(f,errors='replace'):
    if 'Current OrcaSlicer Version' in l: ver=l.strip()[-40:]
    m=pat.search(l.rstrip('\n'))
    if not m: continue
    who='p3c' if m.group(1)==P3 else 'other'; n[who]+=1; last=who
    if who=='p3c':
        try:
            info=((json.loads(m.group(2)).get('print') or {}).get('device') or {}).get('extruder',{}).get('info')
            if info is not None:
                n['p3c_ext']+=1
                if not all('filam_bak' in e for e in info): n['p3c_missing']+=1
        except Exception: pass
print("log:",ver,"| P3C status messages:",n['p3c'],"| with extruder info:",n['p3c_ext'],"| of those missing filam_bak:",n['p3c_missing'],"| other printers:",n['other'],"| last message from:",last)
PY
echo "RESULT[$BR]: $RESULT"
coredumpctl list --no-pager --since "$START" 2>/dev/null | grep -i orca | awk '{print "coredump:",$2,$3,"signal",$8}'
grep -aE "^\[(error|fatal)\]" "$L" 2>/dev/null | sed -E 's/^\[[a-z]+\]\s+[0-9-]+ [0-9:.]+\[Thread [0-9a-fx]+\]://; s/[0-9A-Z]{15,24}/<id>/g' | sort | uniq -c | sort -rn | head -6 | cut -c1-170
runuser -u firebug -- env DISPLAY=:78 timeout 15 import -window root /var/tmp/orcafb/soak-$BR.png 2>/dev/null && echo "shot /var/tmp/orcafb/soak-$BR.png"
/var/tmp/orcafb/bin/test-down.sh
