#!/usr/bin/env bash
set -euo pipefail

# Apply 360T7-specific post-feed adjustments.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"

# Set the default LAN address to the address used by this network.
diy_set_default_ip

# This compiler fix is needed only for OpenWrt and ImmortalWrt sources.
case "${REPO_URL:-}" in
    openwrt/openwrt|immortalwrt/immortalwrt)
        patch -p1 -d feeds/packages < "${GITHUB_WORKSPACE:?}/patchs/vlmcsd.patch"
        ;;
    *)
        echo "Skipping vlmcsd patch for ${REPO_URL:-unknown}."
        ;;
esac
