#!/bin/bash
# Corrección temporal comprobada. Ejecutar como root en Proxmox.
# La persistencia mediante hookscript requiere verificación independiente.
set -Eeuo pipefail
for ID in 190 191 192; do
    PID=$(lxc-info -n "$ID" -pH)
    test "$PID" -gt 0
    nsenter -t "$PID" -n ethtool -k eth0 | grep -E 'checksumming:|segmentation-offload:'
    nsenter -t "$PID" -n ethtool -K eth0 tx off
    nsenter -t "$PID" -n ethtool -k eth0 | grep -E 'checksumming:|segmentation-offload:'
done
