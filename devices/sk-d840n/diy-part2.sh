#!/usr/bin/env bash
set -euo pipefail

# Apply SK-D840N-specific package, LuCI menu, and dependency adjustments.
source "${GITHUB_WORKSPACE:?}/scripts/diy-common.sh"

# Set the default LAN address used by the SK-D840N configuration.
diy_set_default_ip

# Replace the upstream feed selections with the versions cloned into customfeed.
./scripts/feeds uninstall luci-app-adguardhome iptv luci-app-iptv
./scripts/feeds install -p custom -f luci-app-adguardhome iptv luci-app-iptv

# Move the Prism application menu entry from Services to VPN.
PRISM_MENU="package/fxfall/luci-app-prism/root/usr/share/luci/menu.d/luci-app-prism.json"
diy_luci_app_menu_path_replacement "$PRISM_MENU" "admin/services/prism" "admin/vpn/prism"

# Move the Tailscale application menu entry from Services to VPN.
TAILSCALE_MENU="feeds/luci/applications/luci-app-tailscale-community/root/usr/share/luci/menu.d/luci-app-tailscale-community.json"
diy_luci_app_menu_path_replacement "$TAILSCALE_MENU" "admin/services/tailscale" "admin/vpn/tailscale"

# Keep the LuCI front ends installable without pulling in the corresponding daemons.
TAILSCALE_MAKEFILE="feeds/luci/applications/luci-app-tailscale-community/Makefile"
diy_luci_remove_dependency "$TAILSCALE_MAKEFILE" tailscale

CLOUDFLARED_MAKEFILE="feeds/luci/applications/luci-app-cloudflared/Makefile"
diy_luci_remove_dependency "$CLOUDFLARED_MAKEFILE" cloudflared

ZEROTIER_MAKEFILE="feeds/luci/applications/luci-app-zerotier/Makefile"
diy_luci_remove_dependency "$ZEROTIER_MAKEFILE" zerotier
