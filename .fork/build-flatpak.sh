#!/bin/bash
# Build this fork as the flatpak com.orcaslicer.OrcaSlicer, branch "fb", into a local ostree repo.
# Runs on firebug (32 threads). Same manifest as upstream's build_flatpak.sh, minus debuginfo.
#   SRC   source checkout            (default: the checkout this script lives in)
#   REPO  ostree repo to export to   (default /var/lib/orcafb/repo)
#   STATE flatpak-builder state/cache (default /var/tmp/orcafb/state; keeps built deps between runs)
#   JOBS  parallel jobs              (default 12: leaves the desktop usable and RAM in bounds)
set -euo pipefail
SRC=${SRC:-$(cd "$(dirname "$0")/.." && pwd)}
REPO=${REPO:-/var/lib/orcafb/repo}
STATE=${STATE:-/var/tmp/orcafb/state}
JOBS=${JOBS:-12}
BRANCH=${BRANCH:-fb}

cd "$SRC"
echo "== $(date -u +%FT%TZ) building $(git rev-parse --short HEAD) ($(git describe --tags --always)) branch=$BRANCH jobs=$JOBS"
./scripts/flatpak/make_deps_tar.sh

MAN=scripts/flatpak/com.orcaslicer.OrcaSlicer.fb.yml
sed '/^build-options:/a\  no-debuginfo: true\n  strip: true' scripts/flatpak/com.orcaslicer.OrcaSlicer.yml > "$MAN"
trap 'rm -f "$SRC/$MAN"' EXIT

mkdir -p "$REPO" "$STATE"
rm -rf "$STATE/build-dir"
export FLATPAK_BUILDER_N_JOBS=$JOBS
flatpak-builder \
    --arch=x86_64 --user --install-deps-from=flathub \
    --repo="$REPO" --state-dir="$STATE" --jobs="$JOBS" \
    --default-branch="$BRANCH" \
    --subject="OrcaSlicer fb $(git rev-parse --short HEAD)" \
    --mirror-screenshots-url=https://dl.flathub.org/media/ \
    "$STATE/build-dir" "$MAN"
echo "== BUILD OK $(git rev-parse --short HEAD) $(date -u +%FT%TZ)"
