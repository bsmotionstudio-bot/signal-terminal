#!/bin/bash
set -euo pipefail
curl -fsS --max-time 10 http://127.0.0.1:8873/stan | python3 -c 'import json,sys; assert json.load(sys.stdin)["items"]' || { echo "Najpierw uruchom terminal v63 lub v64."; exit 1; }
if ! command -v tailscale >/dev/null; then
  f=$(mktemp)
  trap 'rm -f "$f"' EXIT
  curl -fsSL https://tailscale.com/install.sh -o "$f"
  sudo sh "$f"
fi
sudo tailscale status --json | python3 -c 'import json,sys;sys.exit(json.load(sys.stdin).get("BackendState")!="Running")' || sudo tailscale up
sudo install -m 644 "$(dirname "$0")/most.py" /usr/local/lib/signal-monitor.py
sudo tee /etc/systemd/system/signal-monitor.service >/dev/null <<'UNIT'
[Unit]
Description=Signal Terminal - odczyt
After=network.target
[Service]
DynamicUser=yes
ExecStart=/usr/bin/python3 -I /usr/local/lib/signal-monitor.py
Restart=on-failure
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable signal-monitor
sudo systemctl restart signal-monitor
s=$(sudo tailscale serve status --json)
if [ -n "$s" ] && ! python3 -c 'import json,sys;sys.exit(bool(json.load(sys.stdin)))' <<<"$s"; then
 echo "Istniejąca konfiguracja Serve pozostawiona bez zmian. Wymagany cel 127.0.0.1:8874."
else
 sudo tailscale serve --bg http://127.0.0.1:8874
fi
sudo tailscale serve status
