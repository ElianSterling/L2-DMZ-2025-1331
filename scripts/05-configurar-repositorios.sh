#!/bin/bash
# Reconstrucción documental. Ejecutar en Proxmox.
set -Eeuo pipefail
pct exec 192 -- bash -s <<'SCRIPT'
set -Eeuo pipefail
if [ ! -f /etc/apt/sources.list.l2-backup ]; then
    cp -a /etc/apt/sources.list /etc/apt/sources.list.l2-backup
fi
cat > /etc/apt/sources.list <<'EOF'
deb https://archive.ubuntu.com/ubuntu noble main restricted universe multiverse
deb https://archive.ubuntu.com/ubuntu noble-updates main restricted universe multiverse
deb https://security.ubuntu.com/ubuntu noble-security main restricted universe multiverse
EOF
apt-get -o Acquire::ForceIPv4=true -o Acquire::Retries=0 -o APT::Update::Error-Mode=any update
SCRIPT
