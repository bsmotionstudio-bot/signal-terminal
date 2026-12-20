#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
curl -fsS --max-time 10 http://127.0.0.1:8873/stan | python3 -c 'import json,sys; assert json.load(sys.stdin)["items"]' || { echo "Panel lokalny nie działa. Sprawdź /wersja i usługę us100."; exit 1; }
d="$HOME/.signal-live"
mkdir -p "$d"
chmod 700 "$d"
if ! /usr/bin/python3 -c 'import cryptography.hazmat.primitives.ciphers.aead' 2>/dev/null; then
 sudo apt-get update -qq
 sudo apt-get install -y python3-cryptography
fi
if [ ! -x "$d/cloudflared" ]; then
 case "$(uname -m)" in x86_64) arch=amd64;; aarch64) arch=arm64;; *) exit 1;; esac
 curl -fsSL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$arch" -o "$d/new"
 chmod 700 "$d/new"; mv "$d/new" "$d/cloudflared"
fi
install -m 600 lacze.py "$d/lacze.py"
sudo tee /etc/systemd/system/signal-live.service >/dev/null <<UNIT
[Unit]
Description=Signal Terminal - zaszyfrowany odczyt
After=network.target
[Service]
User=$(id -un)
WorkingDirectory=$d
ExecStart=/usr/bin/python3 -I $d/lacze.py
Restart=always
RestartSec=5
NoNewPrivileges=true
UMask=0077
[Install]
WantedBy=multi-user.target
UNIT
sudo tee /etc/systemd/system/signal-link.service >/dev/null <<UNIT
[Unit]
Description=Signal Terminal - tunel testowy
After=network-online.target signal-live.service
Requires=signal-live.service
[Service]
User=$(id -un)
WorkingDirectory=$d
ExecStart=$d/cloudflared tunnel --no-autoupdate --url http://127.0.0.1:8875
Restart=always
RestartSec=10
NoNewPrivileges=true
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable signal-live signal-link
sudo systemctl restart signal-live
for i in {1..15}; do
 if curl -fsS -H 'Origin: https://bsmotionstudio-bot.github.io' http://127.0.0.1:8875/stan -o /dev/null 2>/dev/null; then break; fi
 sleep 1
done
curl -fsS -H 'Origin: https://bsmotionstudio-bot.github.io' http://127.0.0.1:8875/stan -o /dev/null
sudo systemctl restart signal-link
cat > "$d/kod" <<'CODE'
#!/bin/bash
set -eu
id=$(sudo systemctl show -p InvocationID --value signal-link)
[ -n "$id" ] || exit 1
host=$(sudo journalctl "_SYSTEMD_INVOCATION_ID=$id" --no-pager -o cat | grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1)
[ -n "$host" ] || exit 1
echo 'Kod prywatny – wklej tylko na stronie Signal Terminal. Nie przesyłaj go w czacie.'
printf '%s#' "$host"
base64 -w0 "$HOME/.signal-live/klucz"
echo
CODE
chmod 700 "$d/kod"
for i in {1..30}; do
 sleep 1
 if "$d/kod"; then exit 0; fi
done
echo 'Tunel jeszcze nie gotowy. Ponów odczyt: ~/.signal-live/kod'
exit 1
