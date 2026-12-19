#!/usr/bin/env bash
# One-link installer for the fixed vpn-ui fork:
#
#   bash <(curl -Ls https://raw.githubusercontent.com/ghpmn40-svg/vpn-ui-no-restart-fix/main/install.sh)
#
# Downloads this fork's deploy.sh and runs it against this fork's releases,
# so the installed binary includes the no-restart fix (creating/editing a
# user does not restart OpenVPN/Xray or disconnect subscriptions).
set -euo pipefail

REPO="ghpmn40-svg/vpn-ui-no-restart-fix"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

if command -v curl >/dev/null 2>&1; then
  curl -fsSL "https://raw.githubusercontent.com/$REPO/main/deploy.sh" -o "$TMP"
elif command -v wget >/dev/null 2>&1; then
  wget -qO "$TMP" "https://raw.githubusercontent.com/$REPO/main/deploy.sh"
else
  echo "need curl or wget" >&2
  exit 1
fi

VPN_UI_REPO="$REPO" bash "$TMP" "$@"
