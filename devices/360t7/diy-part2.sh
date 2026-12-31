#!/usr/bin/env bash
set -euo pipefail

# Apply 360T7-specific post-feed adjustments.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"

# Set the default LAN address to the address used by this network.
diy_set_default_ip

# Apply the vlmcsd compiler workaround only when the package needs it.
case "${REPO_URL:-}" in
    openwrt/openwrt|immortalwrt/immortalwrt)
        VLMCSD_MAKEFILE="feeds/packages/net/vlmcsd/Makefile"
        if [[ ! -f "$VLMCSD_MAKEFILE" ]]; then
            echo "Skipping vlmcsd patch; net/vlmcsd is not present in feeds/packages."
        elif grep -Fq "CC=\"\$(TARGET_CC_NOCACHE)\"" "$VLMCSD_MAKEFILE"; then
            echo "Skipping vlmcsd patch; TARGET_CC_NOCACHE is already configured."
        else
            patch -p1 -d feeds/packages < "${GITHUB_WORKSPACE:?}/patchs/vlmcsd.patch"
        fi
        ;;
    *)
        echo "Skipping vlmcsd patch for ${REPO_URL:-unknown}."
        ;;
esac
