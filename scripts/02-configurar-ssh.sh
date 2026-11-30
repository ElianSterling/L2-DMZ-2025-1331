#!/bin/bash
# Reconstrucción documental. Ejecutar en Proxmox.
set -Eeuo pipefail
pct exec 192 -- bash -s <<'SCRIPT'
set -Eeuo pipefail
if ! id labadmin >/dev/null 2>&1; then
    useradd -m -s /bin/bash labadmin
    printf 'labadmin:%s\n' "$(openssl rand -hex 32)" | chpasswd
fi
install -d -m 700 -o labadmin -g labadmin /home/labadmin/.ssh
mkdir -p /etc/ssh/sshd_config.d /run/sshd
cat > /etc/ssh/sshd_config.d/00-laboratorio.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowUsers labadmin
X11Forwarding no
AllowTcpForwarding no
PermitTunnel no
MaxAuthTries 3
EOF
sshd -t
systemctl disable --now ssh.socket
systemctl enable --now ssh.service
systemctl restart ssh.service
sshd -T | grep -E '^(permitrootlogin|passwordauthentication|pubkeyauthentication|allowusers|allowtcpforwarding|maxauthtries)'
SCRIPT
