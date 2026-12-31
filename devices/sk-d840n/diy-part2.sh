#!/usr/bin/env bash
set -euo pipefail

if [[ "${REPO_URL:-}" != "fxfall/ZWRT" ]]; then
    echo "SK-D840N configuration requires fxfall/ZWRT." >&2
    exit 1
fi

source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"
diy_set_default_ip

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
    if [[ ! -f "$file" ]]; then
        echo "Required ZWRT integration file missing: $file" >&2
        exit 1
    fi
done

sed -i 's|admin/services/prism|admin/vpn/prism|g' "$PRISM_MENU"
sed -i 's|admin/services/tailscale|admin/vpn/tailscale|g' "$TAILSCALE_MENU"

sed -i 's|LUCI_DEPENDS:=+tailscale +ip +luci-base|LUCI_DEPENDS:=+ip +luci-base|' "$TAILSCALE_MAKEFILE"
if grep -q 'LUCI_DEPENDS:.*+tailscale' "$TAILSCALE_MAKEFILE"; then
    echo "Tailscale daemon dependency was not removed from LuCI package." >&2
    exit 1
fi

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
# ZWRT implements the vlmcsd TARGET_CC_NOCACHE fix upstream.
