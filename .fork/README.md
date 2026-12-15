# Firebug24k/OrcaSlicer — fork notes

Branch `fb/main` = upstream tag `v2.5.4` + the changes below (rebased from v2.5.2 on 2026-12-15;
the 2.5.2 version is kept as branch `fb/2.5.2`). Built as the flatpak
`com.orcaslicer.OrcaSlicer`, branch `fb`, and run on firebug alongside the official install.

## Changes

1. **The Device printer follows the printer preset** (Preferences > General > Preset >
   "Switch the Device printer with the printer preset", app config `device_follows_printer_preset`,
   default on).
   - Choosing a Bambu Lab printer preset on Prepare (or opening a project with one) connects the
     Device tab to one of your printers of that model, online ones first. Before this change the
     Device tab kept whichever printer was picked there, so Prepare's Sync said "The currently
     connected printer on the device page is not X".
   - At startup, the printer reconnected is one that fits the preset when the last-used printer is
     another model (a new window opened on an A1 project connects the A1, not the X1C).
   - Nothing changes when the connected printer already fits the preset, when the preset's model
     is unknown, or when none of your printers is that model.
   - Unlike picking on the Device tab, it does not queue the multi-extruder nozzle sync for the
     next visit to Prepare: choosing a preset never rewrites it. Sync stays a click.
   - Code: `GUI_App::device_for_printer_preset()` / `follow_printer_preset_with_device()` (hook at
     the end of the same-agent branch of `GUI_App::switch_printer_agent()`, which runs on every
     printer preset change), `DeviceManager::load_last_machine()`, `MonitorPanel::select_machine(
     sn, queue_nozzle_sync)`.

2. **No crash when a Bambu Lab hotend-rack printer (P3C, H3C) is on the account** - upstream
   #17974. Carried as a cherry-pick on 2.5.2; upstream shipped it in 2.5.4 (`3713dd2b3`), so the
   cherry-pick was dropped in the rebase onto v2.5.4. 2.5.2 read `filam_bak` from
   `device.extruder.info` without checking, and a window that received P3C status died within
   seconds to minutes. This does NOT add the P3C as a printer: its presets and rack support are
   upstream PR #18012.

3. **No abort in the AMS sync and Send dialogs when the plate's filament map is short**
   (`fb_pad_filament_map` in `SyncAmsInfoDialog.cpp` and `SelectMachine.cpp`). Located from two
   core dumps (assertion `std::vector<int>::operator[]: __n < this->size()` inside
   `SyncAmsInfoDialog::reset_and_sync_ams_list`, at `m_filaments_map[extruder]`); the session that
   crashed had a P1S project with a 7-entry plate map switched to the H2D with 8 filaments.
   NOT reproduced on the hidden display in six attempts, so this guard is unproven against the
   real trigger; it only replaces an out-of-range read with "nozzle 1". Still unguarded upstream.

## Build and install (firebug)

    git clone --filter=blob:none -b fb/main https://github.com/Firebug24k/OrcaSlicer /var/tmp/orcafb/OrcaSlicer
    systemd-run --unit=orcafb-build --collect -p MemoryMax=26G -p MemorySwapMax=0 -p Nice=19 \
        -p CPUWeight=10 -p IOSchedulingClass=idle --setenv=HOME=/root \
        -p StandardOutput=truncate:/var/tmp/orcafb/build.log -p StandardError=truncate:/var/tmp/orcafb/build.log \
        /var/tmp/orcafb/OrcaSlicer/.fork/build-flatpak.sh
    .fork/install-firebug.sh     # adds remote orcafb (file:///var/lib/orcafb/repo), installs //fb, make-current

The first build compiles every dependency (cached in `/var/tmp/orcafb/state`); later builds
rebuild only OrcaSlicer itself. The first build took about 85 min, capped at 16 cores
(`systemctl set-property --runtime orcafb-build CPUQuota=1600%`): the deps step ignores JOBS
and otherwise pushes firebug's load past 80.

## Hidden test (never Jay's screen or config)

    .fork/test/test-up.sh "Bambu Lab A1 0.4 nozzle"   # config copy (no Orca Cloud token), Xvfb :78
    systemd-run --unit=orcafb-wm --collect --uid=firebug --gid=firebug --setenv=DISPLAY=:78 \
        --setenv=HOME=/var/tmp/orcafb/test/home /usr/bin/openbox --sm-disable
    .fork/test/test-drive.sh      # clicks through Prepare/Device, screenshots + device log lines
    .fork/test/test-down.sh       # stops it and deletes the copy (it holds the Bambu login)

A window manager is required: without one, GTK popups (the printer dropdown) open unmapped and
close at once. xfwm4 exits on a missing xfconf; openbox works. Raise the main window to
2560x1440 first (`xdotool windowmove <id> 0 0 windowsize <id> 2560 1440`); `test-drive.sh`
coordinates assume that size.

Verified 2026-12-04 on build 41ec0bf: startup on an A1 preset with the X1C last used connected
the A1; picking X1 Carbon then H2D on Prepare switched the Device tab to X1C then H2D; Sync ran
with no mismatch warning; returning to Prepare after the switch ran no nozzle sync.

Verified 2026-12-06 on build e07698308 (flatpak commit 2dbaae33): `test/p3c-soak.sh fb 10` with the
Device tab on the P3C survived 10 min and 517 status messages without `filam_bak` (the build
before it died after 20 s, SIGABRT); `test/switch-test.sh` still connected the A1 at startup and
switched to the H2D with the preset. Both scripts copy the config, run on Xvfb :78 and delete the
copy. Build a candidate with `BRANCH=fbtest`, install `//fbtest` beside `//fb`, test it, then
promote: `flatpak build-commit-from --src-ref=app/<id>/x86_64/fbtest <repo> app/<id>/x86_64/fb`
(same for the `.Locale` runtime), `flatpak build-update-repo`, `flatpak update <id>//fb`.

Verified 2026-12-06 on build 7ea893f95 (flatpak commit 74e0a593): `test/switch-test.sh` passed again,
and the H2D sequence that preceded the abort (P1S project, switch to H2D, nozzle sync, filament sync;
driven with `test/hid.sh`) opened and closed the sync dialog. The same sequence also survived on the
build without the guard, so this shows no regression, not a proven fix.

Verified 2026-12-15 on build d1265967f (v2.5.4 + the fork; flatpak commit 34273638, promoted from
`fbtest` to `fb`): `test/switch-test.sh` connected the preset's printer at startup and followed the preset
to the H2D (Device tab screenshot shows the H2D, no mismatch warning); `test/p3c-soak.sh fbtest 10`
survived 10 min and 520 P3C status messages without `filam_bak`. The 2.5.2 build it replaced was flatpak
commit 74e0a593 (`flatpak update --system --commit=74e0a593ec54b7237c010836234ddbb06bfd410cd80af1edb25501a6472c8f04
com.orcaslicer.OrcaSlicer//fb` goes back to it while the repo still holds it).

`test/hid.sh` drives the hidden window step by step (`up`, `click X Y`, `key`, `shot`, `log`, `crash`,
`down`; `up-p3c` starts the `p3c` branch with its own `--datadir` copy and `shared` proves the 2.5.2
config dir was not written).

## The P3C trial build (branch `fb/p3c`, flatpak branch `p3c`)

Unreleased upstream main + PR #18012 + mlengle's send-dialog fixes + change 1; see the README on that
branch. On firebug it is installed beside `fb`, never current, and started by
`~/.local/share/applications/orcaslicer-p3c.desktop` with
`--datadir ~/.var/app/com.orcaslicer.OrcaSlicer/config/OrcaSlicer-p3c` (a copy made without the login
files). The branch lives only in block:/root/scratch/orca-p3c until the GitHub token has the
`workflow` scope (upstream main touches `.github/workflows`).

## Rollback

    flatpak make-current --system com.orcaslicer.OrcaSlicer master   # official build (2.5.2) again
    flatpak uninstall --system com.orcaslicer.OrcaSlicer//fb          # optional

## Upstream updates

    git fetch upstream --tags && git rebase --onto vX.Y.Z v2.5.4 fb/main   # then build + install
