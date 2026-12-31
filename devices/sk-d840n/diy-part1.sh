#!/usr/bin/env bash
set -euo pipefail

if [[ "${REPO_URL:-}" != "fxfall/ZWRT" ]]; then
    echo "SK-D840N configuration requires fxfall/ZWRT." >&2
    exit 1
fi

source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_setup_custom_feed "MinimaxFlora"
git_clone https://github.com/abu9/iptv-rs
