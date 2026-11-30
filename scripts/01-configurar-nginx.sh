#!/bin/bash
# Reconstrucción documental del procedimiento utilizado. Ejecutar en Proxmox.
set -Eeuo pipefail
pct exec 192 -- bash -s <<'SCRIPT'
set -Eeuo pipefail
mkdir -p /etc/nginx/tls /var/www/dmz
if [ ! -s /etc/nginx/tls/dmz.crt ] || [ ! -s /etc/nginx/tls/dmz.key ]; then
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
      -keyout /etc/nginx/tls/dmz.key -out /etc/nginx/tls/dmz.crt \
      -subj '/C=DO/O=Laboratorio L2/CN=10.25.31.10' \
      -addext 'subjectAltName=IP:10.25.31.10,DNS:srv-web-dmz'
fi
chmod 600 /etc/nginx/tls/dmz.key
cat > /var/www/dmz/index.html <<'EOF'
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<title>Laboratorio L2 - DMZ</title>
</head>
<body style="font-family:Arial;max-width:800px;margin:80px auto">
<h1>Laboratorio L2</h1>
<h2>DMZ aislada con actualizaciones controladas</h2>
<hr>
<p>Estudiante: Elian Sterling Severino Mejía</p>
<p>Matrícula: 2025-1331</p>
<p>Servidor: SRV-WEB-DMZ</p>
<p>IP: 10.25.31.10</p>
<p>Sistema: Ubuntu Server 24.04 LTS</p>
<p style="color:green">Servidor web operativo</p>
<hr>
<p>Seguridad de Redes - ITLA</p>
</body>
</html>
EOF
cat > /etc/nginx/sites-available/dmz <<'EOF'
server {
    listen 80;
    listen 443 ssl;
    server_name srv-web-dmz 10.25.31.10;
    root /var/www/dmz;
    index index.html;
    ssl_certificate /etc/nginx/tls/dmz.crt;
    ssl_certificate_key /etc/nginx/tls/dmz.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_session_tickets off;
    server_tokens off;
    access_log /var/log/nginx/dmz-access.log;
    error_log /var/log/nginx/dmz-error.log;
    location / { try_files $uri $uri/ =404; }
}
EOF
rm -f /etc/nginx/sites-enabled/default
ln -sfn /etc/nginx/sites-available/dmz /etc/nginx/sites-enabled/dmz
nginx -t
systemctl enable nginx
systemctl restart nginx
curl --cacert /etc/nginx/tls/dmz.crt -I https://10.25.31.10
curl -I http://10.25.31.10
SCRIPT
