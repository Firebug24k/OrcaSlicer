# Firebug24k/OrcaSlicer — fork notes

Branch `fb/main` = upstream tag `v2.5.2` + the changes below. Built as the flatpak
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

## Build and install (firebug)

    git clone --filter=blob:none -b fb/main https://github.com/Firebug24k/OrcaSlicer /var/tmp/orcafb/OrcaSlicer
    systemd-run --unit=orcafb-build --collect -p MemoryMax=26G -p MemorySwapMax=0 -p Nice=19 \
        -p CPUWeight=10 -p IOSchedulingClass=idle --setenv=HOME=/root \
        -p StandardOutput=truncate:/var/tmp/orcafb/build.log -p StandardError=truncate:/var/tmp/orcafb/build.log \
        /var/tmp/orcafb/OrcaSlicer/.fork/build-flatpak.sh
    .fork/install-firebug.sh     # adds remote orcafb (file:///var/lib/orcafb/repo), installs //fb, make-current

The first build compiles every dependency (cached in `/var/tmp/orcafb/state`); later builds
rebuild only OrcaSlicer itself.

## Rollback

    flatpak make-current --system com.orcaslicer.OrcaSlicer master   # official 2.5.2 again
    flatpak uninstall --system com.orcaslicer.OrcaSlicer//fb          # optional

## Upstream updates

    git fetch upstream --tags && git rebase --onto vX.Y.Z v2.5.2 fb/main   # then build + install
