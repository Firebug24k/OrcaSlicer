#!/bin/bash
# Install (or update) the fork's flatpak on firebug next to the official one and make it current.
# The official install (branch master, origin orcaslicer-origin) stays installed for rollback:
#   flatpak make-current --system com.orcaslicer.OrcaSlicer master
# Both branches share ~/.var/app/com.orcaslicer.OrcaSlicer (settings, presets, network plugin).
# Running OrcaSlicer windows keep the version they started with until they are closed.
set -euo pipefail
REPO=${REPO:-/var/lib/orcafb/repo}
APP=com.orcaslicer.OrcaSlicer
flatpak --system remote-add --if-not-exists --no-gpg-verify orcafb "file://$REPO"
if flatpak --system info "$APP//fb" >/dev/null 2>&1; then
    flatpak --system update -y --noninteractive "$APP//fb"
else
    flatpak --system install -y --noninteractive orcafb "$APP//fb"
fi
flatpak --system make-current "$APP" fb
flatpak --system list --app --columns=application,version,branch,origin,active | grep -i orca
flatpak --system info "$APP//fb" | grep -E "Commit|Subject|Date"
