#!/bin/bash
# Drive the hidden OrcaSlicer test (Xvfb :78) step by step. Never touches display :0.
# hid.sh up <branch> <project.3mf|-> [preset] | shot <name> | click X Y | key K | alive | log <regex> [n] | crash | down
T=/var/tmp/orcafb/test; H=$T/home
X="runuser -u firebug -- env DISPLAY=:78 xdotool"
case "$1" in
up) BR=$2; SRCF="$3"; PRESET=${4:-"Bambu Lab H2D 0.4 nozzle"}
    BRANCH=$BR /var/tmp/orcafb/bin/test-up.sh "$PRESET" >/dev/null 2>&1
    systemctl stop orcafb-test 2>/dev/null; systemctl reset-failed orcafb-test orcafb-wm 2>/dev/null
    ARG=""; if [ "$SRCF" != "-" ]; then cp "$SRCF" $H/repro.3mf; chown firebug:firebug $H/repro.3mf; ARG=$H/repro.3mf; fi
    systemd-run -q --unit=orcafb-wm --collect --uid=firebug --gid=firebug --setenv=DISPLAY=:78 --setenv=HOME=$H /usr/bin/openbox --sm-disable
    date '+%F %T' > $T/start
    systemd-run -q --unit=orcafb-test --collect --uid=firebug --gid=firebug -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
      --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
      /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=$BR com.orcaslicer.OrcaSlicer $ARG
    for i in $(seq 30); do timeout 5 sleep 3; W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1); [ -n "$W" ] && break; done
    for i in 1 2 3; do timeout 8 sleep 6; done
    W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1)
    $X windowactivate $W 2>/dev/null; $X windowmove $W 0 0 windowsize $W 2560 1440; timeout 6 sleep 3
    echo "up: window ${W:-NONE}, $(systemctl is-active orcafb-test)";;
relaunch) BR=$2; systemctl stop orcafb-test 2>/dev/null; timeout 6 sleep 3; systemctl reset-failed orcafb-test 2>/dev/null
    date '+%F %T' > $T/start
    systemd-run -q --unit=orcafb-test --collect --uid=firebug --gid=firebug -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
      --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
      /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=$BR com.orcaslicer.OrcaSlicer $H/repro.3mf
    for i in $(seq 30); do timeout 5 sleep 3; W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1); [ -n "$W" ] && break; done
    for i in 1 2 3; do timeout 8 sleep 6; done
    W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1)
    $X windowactivate $W 2>/dev/null; $X windowmove $W 0 0 windowsize $W 2560 1440; timeout 6 sleep 3
    echo "relaunch: window ${W:-NONE}, $(systemctl is-active orcafb-test)";;
shortmap) python3 - $H/repro.3mf <<'PYX'
import zipfile,re,sys,shutil,os
f=sys.argv[1]; z=zipfile.ZipFile(f); tmp=f+'.new'; o=zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED)
for it in z.infolist():
    d=z.read(it.filename)
    if it.filename=='Metadata/model_settings.config':
        s=d.decode(); print('before:',re.findall(r'key="(filament_maps|filament_volume_maps)" value="([^"]*)"',s))
        s=re.sub(r'(key="filament_maps" value=")[^"]*(")',r'\g<1>1\g<2>',s); s=re.sub(r'(key="filament_volume_maps" value=")[^"]*(")',r'\g<1>1\g<2>',s)
        print('after: ',re.findall(r'key="(filament_maps|filament_volume_maps)" value="([^"]*)"',s)); d=s.encode()
    if it.filename=='Metadata/project_settings.config':
        import json; c=json.loads(d); print('project filaments:',len(c.get('filament_settings_id',[])),'| filament_map',c.get('filament_map'))
    o.writestr(it,d)
o.close(); os.replace(tmp,f); os.chown(f,1000,1000)
PYX
    ;;
up-p3c) BR=${2:-p3c}; PRESET=${3:-"Bambu Lab P3C 0.4 nozzle"}
    SRC=/home/firebug/.var/app/com.orcaslicer.OrcaSlicer; DST=$H/.var/app/com.orcaslicer.OrcaSlicer
    systemctl stop orcafb-test 2>/dev/null; systemctl reset-failed orcafb-test orcafb-wm orcafb-xvfb 2>/dev/null
    mkdir -p "$DST" $T/run $T/shots
    rsync -a --delete --exclude 'config/OrcaSlicer/log/' --exclude 'config/OrcaSlicer/user_backup-*' --exclude 'orca_refresh_token.sec' --exclude '*.lock' "$SRC/" "$DST/"
    D=$DST/config/OrcaSlicer-p3c; rm -rf $D; cp -a $DST/config/OrcaSlicer $D
    python3 - "$D/OrcaSlicer.conf" "$PRESET" <<'PYC'
import json,sys
p,preset=sys.argv[1],sys.argv[2]; d=json.load(open(p))
d["app"]["sync_user_preset"]=False
if not any(m.get("model")=="Bambu Lab P3C" for m in d.get("models",[])):
    d.setdefault("models",[]).append({"model":"Bambu Lab P3C","nozzle_diameter":"0.2;0.4;0.6;0.8","vendor":"BBL"})
d.setdefault("presets",{})["machine"]=preset
open(p,"w").write(json.dumps(d,indent=4))
PYC
    python3 - $H/cube.stl <<'PYS'
import sys
v=[(0,0,0),(20,0,0),(20,20,0),(0,20,0),(0,0,20),(20,0,20),(20,20,20),(0,20,20)]
f=[(0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),(1,2,6),(1,6,5),(2,3,7),(2,7,6),(3,0,4),(3,4,7)]
s="solid c\n"+"".join("facet normal 0 0 0\nouter loop\n"+"".join("vertex %g %g %g\n"%v[i] for i in t)+"endloop\nendfacet\n" for t in f)+"endsolid c\n"
open(sys.argv[1],"w").write(s)
PYS
    ( cd $DST/config/OrcaSlicer && sha256sum OrcaSlicer.conf | cut -c1-16; find system -type f | wc -l; find system user -type f -printf '%T@ %p\n' | sort | sha256sum | cut -c1-16 ) > $T/shared-before 2>/dev/null
    chown -R firebug:firebug $T; chmod 700 $T/run
    systemctl is-active -q orcafb-xvfb || { systemd-run -q --unit=orcafb-xvfb --collect --uid=firebug --gid=firebug /usr/bin/Xvfb :78 -screen 0 2560x1440x24 -nolisten tcp; timeout 5 sleep 2; }
    systemd-run -q --unit=orcafb-wm --collect --uid=firebug --gid=firebug --setenv=DISPLAY=:78 --setenv=HOME=$H /usr/bin/openbox --sm-disable
    date '+%F %T' > $T/start
    systemd-run -q --unit=orcafb-test --collect --uid=firebug --gid=firebug -p StandardOutput=truncate:$T/run.log -p StandardError=truncate:$T/run.log \
      --setenv=HOME=$H --setenv=DISPLAY=:78 --setenv=XDG_RUNTIME_DIR=$T/run --setenv=USER=firebug --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
      /usr/bin/dbus-run-session -- /usr/bin/flatpak run --branch=$BR com.orcaslicer.OrcaSlicer --datadir $D $H/cube.stl
    for i in $(seq 30); do timeout 5 sleep 3; W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1); [ -n "$W" ] && break; done
    for i in 1 2 3; do timeout 8 sleep 6; done
    W=$($X search --onlyvisible --name "OrcaSlicer" 2>/dev/null | tail -1)
    $X windowactivate $W 2>/dev/null; $X windowmove $W 0 0 windowsize $W 2560 1440; timeout 6 sleep 3
    for w in $($X search --onlyvisible --name "." 2>/dev/null); do n=$($X getwindowname $w); [ -n "$n" ] && echo "  window: $n"; done | sort -u | head -6
    echo "up-p3c: window ${W:-NONE}, $(systemctl is-active orcafb-test); p3c log files: $(ls $D/log 2>/dev/null | wc -l); shared-dir log files: $(ls $DST/config/OrcaSlicer/log 2>/dev/null | wc -l)";;
shared) DST=$H/.var/app/com.orcaslicer.OrcaSlicer
    ( cd $DST/config/OrcaSlicer && sha256sum OrcaSlicer.conf | cut -c1-16; find system -type f | wc -l; find system user -type f -printf '%T@ %p\n' | sort | sha256sum | cut -c1-16 ) > $T/shared-after 2>/dev/null
    if cmp -s $T/shared-before $T/shared-after; then echo "shared 2.5.2 config dir: UNCHANGED"; else echo "shared 2.5.2 config dir: CHANGED"; paste $T/shared-before $T/shared-after; fi;;
plog) L=$(ls -t $H/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer-p3c/log/debug_* 2>/dev/null | head -1)
     grep -aE "$2" "$L" | sed -E 's/^\[[a-z]+\]\s+[0-9-]+ ([0-9:.]+)\[Thread [0-9a-fx]+\]:/\1 /; s/[0-9A-Z]{15,24}/<id>/g' | cut -c1-200 | tail -${3:-12};;
shot) runuser -u firebug -- env DISPLAY=:78 timeout 15 import -window root $T/shots/$2.png && cp $T/shots/$2.png /var/tmp/orcafb/hid-$2.png && echo "/var/tmp/orcafb/hid-$2.png";;
click) $X mousemove $2 $3; timeout 2 sleep 0.4; $X click 1; timeout 4 sleep ${4:-2}; echo "clicked $2 $3; $(systemctl is-active orcafb-test)";;
key) $X key $2; timeout 3 sleep 1.5; echo "key $2; $(systemctl is-active orcafb-test)";;
alive) systemctl is-active orcafb-test;;
log) L=$(ls -t $H/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer/log/debug_* 2>/dev/null | head -1)
     grep -aE "$2" "$L" | sed -E 's/^\[[a-z]+\]\s+[0-9-]+ ([0-9:.]+)\[Thread [0-9a-fx]+\]:/\1 /; s/[0-9A-Z]{15,24}/<id>/g' | cut -c1-190 | tail -${3:-12};;
crash) grep -aE "Assertion|terminate called" $T/run.log | tail -2 | sed -E 's|.*bits/||' | cut -c1-240
       coredumpctl list --no-pager --since "$(cat $T/start)" 2>/dev/null | grep -i orca | awk '{print "coredump:",$2,$3,"signal",$8}';;
down) systemctl stop orcafb-wm 2>/dev/null; /var/tmp/orcafb/bin/test-down.sh; rm -f /var/tmp/orcafb/hid-*.png /var/tmp/orcafb/repro-*.png;;
esac
