#!/usr/bin/env bash
set -euo pipefail

# PonWrt needs only the default LAN address adjustment; no part1 customization
# is required for its current source/feed layout.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_set_default_ip
