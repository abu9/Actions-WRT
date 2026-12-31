#!/usr/bin/env bash
set -euo pipefail

# Prepare the SK-D840N custom feed before the standard feeds are updated.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"

# Register the local feed once so packages cloned below are available to feeds.
CUSTOM_FEED_PATH="$PWD/customfeed"
if ! grep -Fqx "src-link custom $CUSTOM_FEED_PATH" feeds.conf.default; then
    sed -i "1isrc-link custom $CUSTOM_FEED_PATH" feeds.conf.default
fi

mkdir -p "$CUSTOM_FEED_PATH"
cd "$CUSTOM_FEED_PATH"

# Clone the selected custom package sources into the local feed.
diy_git_clone https://github.com/MinimaxFlora/luci-app-adguardhome
diy_git_clone https://github.com/abu9/iptv-rs
