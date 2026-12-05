#!/usr/bin/env bash
# Copy a .prg onto a USB-connected Garmin watch (MTP, mounted by gvfs).
set -euo pipefail

prg="${1:?usage: install-mtp.sh path/to/App.prg}"

mount=$(gio mount -l 2>/dev/null | grep -oE "mtp://[^ ]+" | head -n1 || true)
if [[ -z "$mount" ]]; then
    for dev in $(gio mount -li 2>/dev/null | grep -oE "activation_root=mtp://[^ ]+" | cut -d= -f2); do
        gio mount "$dev" && mount="$dev" && break
    done
fi
if [[ -z "$mount" ]]; then
    echo "No MTP device found. Connect the watch over USB and unlock it." >&2
    exit 1
fi

for storage in "Primary" "Internal Storage" "Media"; do
    target="${mount%/}/${storage}/GARMIN/Apps"
    if gio info "$target" >/dev/null 2>&1; then
        gio copy -p "$prg" "$target/"
        echo "Installed $(basename "$prg") to $target"
        echo "Unplug the watch, then pick the face under Watch Face on the watch."
        exit 0
    fi
done

echo "Could not find GARMIN/Apps on $mount. Contents:" >&2
gio list "$mount" >&2
exit 1
