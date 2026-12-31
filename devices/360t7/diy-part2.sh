#!/usr/bin/env bash
set -euo pipefail

source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_set_default_ip
diy_apply_vlmcsd_patch
