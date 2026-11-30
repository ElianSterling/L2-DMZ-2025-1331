#!/bin/bash
# Reconstrucción documental. No copiar ni publicar claves privadas.
set -Eeuo pipefail
umask 077
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pct exec 191 -- bash -c '
mkdir -p /root/.ssh; chmod 700 /root/.ssh
if [ ! -f /root/.ssh/dmz_ed25519 ]; then
    ssh-keygen -t ed25519 -f /root/.ssh/dmz_ed25519 -N "" -C "PC-ADMIN-20251331"
fi'
pct pull 191 /root/.ssh/dmz_ed25519.pub "$TMP/admin.pub"
pct push 192 "$TMP/admin.pub" /tmp/admin.pub
pct exec 192 -- install -m 600 -o labadmin -g labadmin /tmp/admin.pub /home/labadmin/.ssh/authorized_keys
pct exec 192 -- rm -f /tmp/admin.pub
pct pull 192 /etc/nginx/tls/dmz.crt "$TMP/dmz.crt"
for ID in 190 191; do
    pct push "$ID" "$TMP/dmz.crt" /usr/local/share/ca-certificates/l2-dmz.crt
    pct exec "$ID" -- update-ca-certificates
done
