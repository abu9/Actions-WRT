#!/usr/bin/env bash
set -euo pipefail

source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_setup_custom_feed "stevenjoezhang"
