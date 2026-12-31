#!/usr/bin/env bash
set -euo pipefail

# Apply 360T7-specific source and custom-feed preparation before feeds are updated.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"

# Keep the OpenWrt root and custom feed path available while preparing the feed.
OPENWRT_DIR="$PWD"
CUSTOM_FEED_PATH="$OPENWRT_DIR/customfeed"

# Register the local custom feed once; feeds update/install will use this path.
if ! grep -Fqx "src-link custom $CUSTOM_FEED_PATH" feeds.conf.default; then
    sed -i "1isrc-link custom $CUSTOM_FEED_PATH" feeds.conf.default
fi

# This package Makefile patch applies only to ImmortalWrt.
if [[ "${REPO_URL:-}" == "immortalwrt/immortalwrt" ]]; then
    git -C "$OPENWRT_DIR" apply "${GITHUB_WORKSPACE:?}/patchs/0001-fix-default-settings-depends.patch"
fi

mkdir -p "$CUSTOM_FEED_PATH"
cd "$CUSTOM_FEED_PATH"

# Take only perl and luci-app-filemanager from the large upstream repositories.
diy_git_sparse_clone master "https://github.com/immortalwrt/packages" "main_pkgs" lang/perl
diy_git_sparse_clone master "https://github.com/immortalwrt/luci" "main_luci" applications/luci-app-filemanager

# Add standalone third-party LuCI applications to the custom feed.
diy_git_clone https://github.com/tty228/luci-app-wechatpush
diy_git_clone https://github.com/stevenjoezhang/luci-app-adguardhome
diy_git_clone https://github.com/gSpotx2f/luci-app-log

# Additional libffi source is required only by the ImmortalWrt build path.
if [[ "${REPO_URL:-}" == "immortalwrt/immortalwrt" ]]; then
    # Match the OpenWrt packages branch to the ImmortalWrt release series.
    # The current packages master branch no longer contains libs/libffi.
    if [[ "${REPO_BRANCH:-}" =~ ^openwrt-([0-9]+\.[0-9]+)$ ]]; then
        LIBFFI_BRANCH="$REPO_BRANCH"
    elif [[ "${REPO_BRANCH:-}" =~ ^v([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
        LIBFFI_BRANCH="openwrt-${BASH_REMATCH[1]}"
    else
        echo "Cannot map ImmortalWrt branch to an OpenWrt packages release: ${REPO_BRANCH:-<missing>}" >&2
        exit 1
    fi
    diy_git_sparse_clone "$LIBFFI_BRANCH" "https://github.com/openwrt/packages" "officialpkgs" libs/libffi
fi
