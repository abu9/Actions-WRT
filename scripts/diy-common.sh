#!/usr/bin/env bash

diy_handle_conflict() {
    local localdir="$1"
    if [[ -d "$localdir" ]]; then
        if [[ "${OVERWRITE_ALL:-}" == "1" ]]; then
            rm -rf -- "$localdir"
        elif [[ "${SKIP_ALL:-}" == "1" ]]; then
            echo "Skipping $localdir"
            return 1
        else
            echo -n "Directory $localdir already exists. Overwrite? [Y] Yes  [A] Yes to All  [N] No  [L] No to All  [S] Suspend  [?] Help (default is \"Y\"): "
            local choice
            read -r choice
            case "$choice" in
                Y|y ) rm -rf -- "$localdir" ;;
                N|n ) echo "Skipping $localdir"; return 1 ;;
                A|a ) rm -rf -- "$localdir"; export OVERWRITE_ALL=1 ;;
                L|l ) echo "Skipping $localdir"; export SKIP_ALL=1; return 1 ;;
                S|s ) echo "Suspending script"; exit 1 ;;
                * ) echo "Invalid choice"; return 1 ;;
            esac
        fi
    fi
}

git_sparse_clone() {
    local branch="$1"
    local rurl="$2"
    local localdir="$3"
    local tempdir="${localdir}_temp"
    local path
    shift 3

    diy_handle_conflict "$localdir" || return 1
    echo "Cloning into temporary directory $tempdir"
    git clone -b "$branch" --depth 1 --filter=blob:none --sparse "$rurl" "$tempdir" || {
        echo "Clone failed" >&2
        rm -rf -- "$tempdir"
        return 1
    }
    (
        cd "$tempdir" || exit 1
        git sparse-checkout init --cone
        git sparse-checkout set "$@"
        mkdir -p "../$localdir"
        for path in "$@"; do
            mkdir -p "../$localdir/$(dirname "$path")"
            mv -n -- "$path" "../$localdir/$path"
            if [[ -f "../$localdir/$path/Makefile" ]]; then
                # shellcheck disable=SC2016
                sed -i 's|include ../../luci.mk|include $(TOPDIR)/feeds/luci/luci.mk|' "../$localdir/$path/Makefile"
            fi
        done
    ) || {
        rm -rf -- "$tempdir"
        return 1
    }
    echo "Cleaning up temporary directory $tempdir"
    rm -rf -- "$tempdir"
}

git_clone() {
    local localdir
    localdir="$(basename "$1" .git)"
    diy_handle_conflict "$localdir" || return 1
    git clone --depth 1 --filter=blob:none "$1"
}

diy_setup_custom_feed() {
    local adguardhome_owner="$1"
    local custom_feed_path="$PWD/customfeed"

    if ! grep -Fqx "src-link custom $custom_feed_path" feeds.conf.default; then
        sed -i "1isrc-link custom $custom_feed_path" feeds.conf.default
    fi

    mkdir -p "$custom_feed_path"
    cd "$custom_feed_path" || exit 1

    git_sparse_clone master "https://github.com/immortalwrt/packages" "main_pkgs" lang/perl
    git_sparse_clone master "https://github.com/immortalwrt/luci" "main_luci" applications/luci-app-filemanager

    git_clone https://github.com/tty228/luci-app-wechatpush
    git_clone "https://github.com/$adguardhome_owner/luci-app-adguardhome"
    git_clone https://github.com/gSpotx2f/luci-app-log

    case "${REPO_URL:-}" in
        immortalwrt/immortalwrt)
            git apply "${GITHUB_WORKSPACE:?}/patchs/0001-fix-default-settings-depends.patch"
            git_sparse_clone master "https://github.com/openwrt/packages" "officialpkgs" libs/libffi
            ;;
    esac
}

diy_set_default_ip() {
    sed -i 's/192.168.1.1/192.168.2.254/g' package/base-files/files/bin/config_generate
}

diy_apply_vlmcsd_patch() {
    case "${REPO_URL:-}" in
        openwrt/openwrt|immortalwrt/immortalwrt)
            patch -p1 -d feeds/packages < "${GITHUB_WORKSPACE:?}/patchs/vlmcsd.patch"
            ;;
        *)
            echo "Skipping vlmcsd patch for ${REPO_URL:-unknown}."
            ;;
    esac
}
