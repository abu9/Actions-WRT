#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#


# ./scripts/feeds update
# ./scripts/feeds uninstall luci-app-fileassistant zerotier cloudflared golang
# ./scripts/feeds install -p immortal_pkg -f golang zerotier cloudflared luci-app-filebrowser
# ./scripts/feeds install -p jell -f luci-app-fileassistant luci-app-adguardhome luci-app-log

# Modify default IP
sed -i 's/192.168.1.1/192.168.2.254/g' package/base-files/files/bin/config_generate

# Apply ZWRT-specific LuCI menu and dependency adjustments after feeds are installed.
if [[ "${REPO_URL:-}" == "fxfall/ZWRT" ]]; then
    # Select the customfeed versions explicitly after the generic feeds install.
    # This ensures ZWRT's bundled AdGuardHome package is replaced by the latest
    # MinimaxFlora package, and both IPTV-RS packages come from the same upstream checkout.
    for package_name in luci-app-adguardhome iptv luci-app-iptv; do
        ./scripts/feeds uninstall "$package_name" || {
            echo "Failed to uninstall existing feed package: $package_name" >&2
            exit 1
        }
    done
    ./scripts/feeds install -p custom -f luci-app-adguardhome iptv luci-app-iptv || {
        echo "Failed to install selected ZWRT customfeed packages." >&2
        exit 1
    }

    PRISM_MENU="package/fxfall/luci-app-prism/root/usr/share/luci/menu.d/luci-app-prism.json"
    TAILSCALE_MENU="feeds/luci/applications/luci-app-tailscale-community/root/usr/share/luci/menu.d/luci-app-tailscale-community.json"
    TAILSCALE_MAKEFILE="feeds/luci/applications/luci-app-tailscale-community/Makefile"
    CLOUDFLARED_MAKEFILE="feeds/luci/applications/luci-app-cloudflared/Makefile"
    ZEROTIER_MAKEFILE="feeds/luci/applications/luci-app-zerotier/Makefile"

    for file in "$PRISM_MENU" "$TAILSCALE_MENU" "$TAILSCALE_MAKEFILE" "$CLOUDFLARED_MAKEFILE" "$ZEROTIER_MAKEFILE"; do
        if [ ! -f "$file" ]; then
            echo "Required ZWRT integration file missing: $file" >&2
            exit 1
        fi
    done

    # Move Prism and Tailscale from Services to the VPN menu.
    sed -i 's|admin/services/prism|admin/vpn/prism|g' "$PRISM_MENU"
    sed -i 's|admin/services/tailscale|admin/vpn/tailscale|g' "$TAILSCALE_MENU"

    # Keep the LuCI frontend selectable without pulling in the Tailscale daemon binary.
    sed -i 's|LUCI_DEPENDS:=+tailscale +ip +luci-base|LUCI_DEPENDS:=+ip +luci-base|' "$TAILSCALE_MAKEFILE"
    if grep -q 'LUCI_DEPENDS:.*+tailscale' "$TAILSCALE_MAKEFILE"; then
        echo "Tailscale daemon dependency was not removed from LuCI package." >&2
        exit 1
    fi

    # Keep Cloudflared and ZeroTier LuCI frontends selectable without pulling in their daemons.
    sed -i 's|LUCI_DEPENDS:=+cloudflared|LUCI_DEPENDS:=|' "$CLOUDFLARED_MAKEFILE"
    sed -i 's|LUCI_DEPENDS:=+zerotier|LUCI_DEPENDS:=|' "$ZEROTIER_MAKEFILE"
    if grep -q 'LUCI_DEPENDS:.*+cloudflared' "$CLOUDFLARED_MAKEFILE"; then
        echo "Cloudflared daemon dependency was not removed from LuCI package." >&2
        exit 1
    fi
    if grep -q 'LUCI_DEPENDS:.*+zerotier' "$ZEROTIER_MAKEFILE"; then
        echo "ZeroTier daemon dependency was not removed from LuCI package." >&2
        exit 1
    fi

    echo "ZWRT LuCI VPN menu and daemon dependency adjustments applied."
fi

# ZWRT's pinned packages feed already carries the TARGET_CC_NOCACHE fix.
if [[ "${REPO_URL:-}" == "fxfall/ZWRT" ]]; then
    echo "ZWRT source detected; skipping generic vlmcsd patch."
else
    #fix vlmcsd compile issue with ccache and external-toolchain
    patch -p1 -d feeds/packages <../patchs/vlmcsd.patch
fi
