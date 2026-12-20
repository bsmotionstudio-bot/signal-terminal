#!/bin/bash
# Tylko odczyt stanu, bez wyświetlania danych, adresu ani klucza.
set -u
for unit in us100 signal-live signal-link; do
 printf '%s: ' "$unit"
 systemctl is-active "$unit" || :
done
probe(){
 local rc=0 code
 code=$(curl -s --connect-timeout 5 --max-time 12 -o /dev/null -w '%{http_code}' -H 'Origin: https://bsmotionstudio-bot.github.io' "$2/stan") || rc=$?
 printf '%s: HTTP %s, curl %s\n' "$1" "$code" "$rc"
}
probe Panel http://127.0.0.1:8873
probe Szyfrowanie http://127.0.0.1:8875
id=$(sudo systemctl show -p InvocationID --value signal-link)
[ -n "$id" ] || exit 1
host=$(sudo journalctl "_SYSTEMD_INVOCATION_ID=$id" --no-pager -o cat | grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1)
if [ -n "$host" ]; then probe Cloudflare "$host"; else echo "Brak adresu aktualnego tunelu"; fi
