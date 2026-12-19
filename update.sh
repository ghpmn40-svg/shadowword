#!/usr/bin/env bash
# One-command update from the original vpn-ui to the fixed shadowword build:
#
#   bash <(curl -Ls https://raw.githubusercontent.com/ghpmn40-svg/shadowword/main/update.sh)
#
# Backs up the current binary + database, swaps in the latest shadowword
# release, and restarts only the panel process. OpenVPN tunnels stay
# connected (the new panel adopts the running daemons); Xray is restarted
# once so its routing config is regenerated with the fix, which pauses
# traffic for a few seconds but does not disconnect OpenVPN users.
set -euo pipefail

REPO="ghpmn40-svg/shadowword"
DEST="/opt/vpn-ui/vpn-ui-amd64"
[ "$(id -u)" = "0" ] || { echo "run as root" >&2; exit 1; }
[ -x "$DEST" ] || { echo "vpn-ui not found at $DEST" >&2; exit 1; }

TS="$(date +%Y%m%d-%H%M%S)"
BACKUP="/root/vpn-ui-backups/update-$TS"
mkdir -p "$BACKUP"
cp -a "$DEST" "$BACKUP/vpn-ui-amd64.prev"
if [ -f /opt/vpn-ui/vpn-ui.db ]; then
  python3 - "$BACKUP" <<'PY' || cp -a /opt/vpn-ui/vpn-ui.db "$BACKUP/vpn-ui.db"
import sqlite3, sys
src = sqlite3.connect('/opt/vpn-ui/vpn-ui.db')
dst = sqlite3.connect(sys.argv[1] + '/vpn-ui.db')
src.backup(dst); dst.close(); src.close()
PY
fi
echo "backup: $BACKUP"

echo "downloading latest shadowword release..."
curl -fL --retry 3 -o "$DEST.new" \
  "https://github.com/$REPO/releases/latest/download/vpn-ui-amd64"
chmod +x "$DEST.new"

# Keep tunnels alive across the panel swap.
mkdir -p /etc/systemd/system/vpn-ui.service.d
printf '[Service]\nKillMode=process\n' > /etc/systemd/system/vpn-ui.service.d/killmode.conf
systemctl daemon-reload

OLD_PANEL="$(systemctl show vpn-ui -p MainPID --value || true)"
mv "$DEST.new" "$DEST"
"$DEST" install-menu >/dev/null 2>&1 || true
if [ -n "${OLD_PANEL:-}" ] && [ "$OLD_PANEL" != "0" ]; then
  kill -9 "$OLD_PANEL" || true
else
  systemctl restart vpn-ui || true
fi
sleep 8
systemctl is-active vpn-ui >/dev/null && echo "panel: active (pid $(systemctl show vpn-ui -p MainPID --value))"

# One Xray restart so the regenerated config carries the routing fix.
XRAY_PID="$(pgrep -f xray-linux-amd64 | head -1 || true)"
if [ -n "${XRAY_PID:-}" ]; then
  kill "$XRAY_PID" || true
  for _ in $(seq 1 15); do
    sleep 2
    NEW_XRAY="$(pgrep -f xray-linux-amd64 | head -1 || true)"
    if [ -n "${NEW_XRAY:-}" ] && [ "$NEW_XRAY" != "$XRAY_PID" ]; then
      echo "xray: restarted once (pid $NEW_XRAY), OpenVPN untouched"
      break
    fi
  done
fi
echo "done: updated to shadowword fixed build. Creating a user now restarts nothing and new users get traffic automatically."
