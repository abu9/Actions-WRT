#!/usr/bin/env bash
set -euo pipefail

source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_set_default_ip
# PonWrt owns its package/feed baseline; no generic vlmcsd patch is applied.
