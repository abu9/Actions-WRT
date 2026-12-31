#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"
: "${CONFIG_PATH:?CONFIG_PATH is required}"

# Resolve the selected configuration to its device-specific pre-feed script.
case "$CONFIG_PATH" in
    devices/360t7/*) DEVICE_DIR="devices/360t7" ;;
    devices/nokia-xg-040g-md/*) DEVICE_DIR="devices/nokia-xg-040g-md" ;;
    devices/sk-d840n/*) DEVICE_DIR="devices/sk-d840n" ;;
    *)
        echo "No DIY script set is registered for config path: $CONFIG_PATH" >&2
        exit 1
        ;;
esac

DEVICE_SCRIPT="$GITHUB_WORKSPACE/$DEVICE_DIR/diy-part1.sh"

# Some devices have no pre-feed customization; run part1 only when provided.
if [[ -f "$DEVICE_SCRIPT" ]]; then
    bash "$DEVICE_SCRIPT"
fi
