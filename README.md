# L2 — DMZ aislada con actualizaciones controladas

**Elian Sterling Severino Mejía · 2025-1331**  
Seguridad de Redes — ITLA · 30 de noviembre de 2026

**Video de demostración:** pendiente de grabación y enlace de YouTube.

## Objetivo

Segmentar las redes de usuarios y administración, proteger un servidor Ubuntu en una DMZ independiente y restringir sus conexiones salientes a los repositorios de actualización mediante objetos FQDN de FortiGate. Se aplica denegación explícita con registros y acceso diferenciado por servicio.

## Arquitectura

Proxmox VE aloja FortiGate (VM 161), el controlador GNS3 (VM 100) y tres contenedores. GNS3 contiene el router ISP, el switch Cisco y las interfaces Cloud que conectan los segmentos virtuales. La DMZ está conectada directamente a FortiGate por vmbr8; no es un enlace físico dibujado en GNS3.

![Topología anotada, versión preliminar](imagenes/03-topologia-gns3-preliminar.png)

| Equipo / interfaz | IPv4 | Bridge / función |
|---|---|---|
| R-ISP-20251331 Gi0/0 | DHCP (192.168.122.25/24 observado) | GNS3 NAT |
| R-ISP-20251331 Gi0/1 | 10.13.31.1/30 | vmbr4 |
| FGT-20251331 port2 | 10.13.31.2/30 | vmbr4, WAN |
| FGT-20251331 port3 | Trunk 802.1Q | vmbr5 |
| VLAN10-USUARIOS | 10.25.10.1/24 | VLAN 10 |
| VLAN20-ADMIN | 10.25.20.1/24 | VLAN 20 |
| SW-20251331 SVI VLAN 20 | 10.25.20.2/24 | Gestión switch |
| PC-USUARIOS CT190 | 10.25.10.100/24 (DHCP) | vmbr6 |
| PC-ADMIN CT191 | 10.25.20.100/24 (DHCP) | vmbr7 |
| FGT-20251331 port4 | 10.25.31.1/28 | vmbr8, DMZ |
| SRV-WEB-DMZ CT192 | 10.25.31.10/28 | vmbr8, estática |
| FGT-20251331 port1 | DHCP, gestión separada | vmbr0 |

El direccionamiento utiliza los dígitos de la matrícula 2025-1331. El switch transporta VLAN 10 y 20 por Gi0/0 y utiliza Gi0/1 y Gi0/2 como puertos de acceso. FortiGate proporciona DHCP (.100–.200 de cada VLAN) y una ruta predeterminada vía 10.13.31.1. El router realiza NAT overload hacia GNS3 NAT. El servidor usa 10.25.31.1 como gateway y DNS.

![Máquinas de Proxmox](imagenes/01-proxmox-maquinas.png)

![Bridges de Proxmox](imagenes/02-proxmox-bridges.png)

![Interfaces del router ISP](imagenes/04-isp-interfaces.png)

![Rutas, NAT y pruebas del router](imagenes/05-isp-rutas-nat-conectividad.png)

![VLAN, trunk, puertos y gestión del switch](imagenes/08-switch-vlan-trunk-puertos-gestion.png)

![Interfaces y rangos DHCP](imagenes/13-fortigate-interfaces.png)

![Ruta estática de FortiGate](imagenes/16-fortigate-ruta-estatica.png)

![IP DHCP de Usuarios y gateway](imagenes/19-pc-usuarios-dhcp.png)

![IP DHCP de Administración y gateway](imagenes/20-pc-admin-dhcp.png)

![Direccionamiento estático del servidor DMZ](imagenes/21-servidor-dmz-ip.png)

## Servicios en el servidor DMZ

Nginx escucha en TCP/80 y TCP/443 para demostrar el filtrado de red; OpenSSH utiliza el usuario `labadmin` y clave pública, con acceso root y autenticación por contraseña deshabilitados. HTTPS se verifica con el certificado de laboratorio confiado por los clientes.

![Servicios Nginx](imagenes/22-nginx-servicios.png)

![HTTPS local](imagenes/23-https-local.png)

![HTTP local](imagenes/24-http-local.png)

![Hardening SSH](imagenes/25-ssh-hardening.png)

![Servicio SSH](imagenes/26-ssh-servicio.png)

![Huella de clave pública](imagenes/27-ssh-clave-publica.png)

## Políticas de seguridad

| ID | Política | Origen | Destino | Servicio | Acción | NAT |
|---|---|---|---|---|---|---|
| 1 | ALLOW-VLAN10-HTTPS | VLAN 10 | SRV-WEB-DMZ | HTTPS | ACCEPT | No |
| 2 | ALLOW-VLAN20-SSH | VLAN 20 | SRV-WEB-DMZ | SSH | ACCEPT | No |
| 3 | DENY-VLAN10-DMZ | VLAN 10 | DMZ | ALL | DENY | — |
| 4 | DENY-VLAN20-DMZ | VLAN 20 | DMZ | ALL | DENY | — |
| 5 | DENY-DMZ-VLAN10 | DMZ | VLAN 10 | ALL | DENY | — |
| 6 | DENY-DMZ-VLAN20 | DMZ | VLAN 20 | ALL | DENY | — |
| 7 | DENY-DMZ-MGMT | DMZ | port1 | ALL | DENY | — |
| 8 | ALLOW-DMZ-UPDATES | SRV-WEB-DMZ | GRP-UBUNTU-UPDATE | HTTPS | ACCEPT | Sí |
| 9 | DENY-DMZ-INTERNET | DMZ | WAN | ALL | DENY | — |

Todas las políticas explícitas tienen logging habilitado. Las respuestas de sesiones autorizadas pueden regresar por el seguimiento de estado; las conexiones nuevas desde DMZ hacia LAN se deniegan. DNS al gateway es tráfico local, no una autorización general de salida.

![Objeto del servidor](imagenes/28-objeto-servidor-dmz.png)

![Política HTTPS](imagenes/30a-politica-vlan10-https.png)

![Política SSH](imagenes/30b-politica-vlan20-ssh.png)

![Políticas de acceso y aislamiento con logging](imagenes/30-politicas-acceso-aislamiento.png)

## Pruebas

- VLAN 10: HTTPS respondió 200 OK; SSH y HTTP agotaron el tiempo de conexión, según la salida de terminal compartida durante el laboratorio. La captura de esta prueba exitosa aún no está en este conjunto de imágenes.
- VLAN 20: sesión SSH autenticada como `labadmin` desde 10.25.20.100 hacia 10.25.31.10:22, confirmada mediante `SSH_CONNECTION`; HTTP y HTTPS agotaron el tiempo de conexión.
- DMZ: ICMP hacia ambas VLAN y el switch registró 100% de pérdida; TCP/22 hacia las dos PCs agotó el tiempo de conexión. Los logs confirman las políticas de denegación.

![Sesión SSH autenticada](imagenes/34-vlan20-ssh-permitido.png)

![HTTP y HTTPS bloqueados en VLAN 20](imagenes/35-vlan20-accesos-bloqueados.png)

![Pruebas de aislamiento](imagenes/37-aislamiento-dmz-lan.png)

![Registros de aislamiento](imagenes/42-log-aislamiento-dmz.png)

## Actualizaciones controladas

Se crearon objetos FQDN para `archive.ubuntu.com` y `security.ubuntu.com`, agrupados en `GRP-UBUNTU-UPDATE`. El servidor usa APT sobre HTTPS. La política 8 aplica SNAT a 10.13.31.2; la política 9 deniega el resto del tráfico hacia WAN.

El 30 de noviembre de 2026 se actualizaron los índices APT y se instaló `tzdata`, de `2024a-2ubuntu1` a `2026f-0ubuntu0.24.04.1`. Luego se verificó nuevamente APT con la política restringida a HTTPS. Google, GitHub y el repositorio por HTTP no resultaron accesibles.

![DNS del firewall](imagenes/43-fortigate-dns.png)

![DNS forwarding en DMZ](imagenes/44-servicio-dns-dmz.png)

![Resolución DNS de repositorios](imagenes/45-resolucion-dns-dmz.png)

![Objetos FQDN de Ubuntu](imagenes/46-fqdn-ubuntu-archive-security.png)

![Grupo de repositorios](imagenes/48-grupo-repositorios-ubuntu.png)

![Denegación explícita de salida](imagenes/49b-politica-deny-dmz-internet.png)

![APT update](imagenes/52-apt-update-exitoso.png)

![Actualización de tzdata](imagenes/53-instalacion-actualizacion-real.png)

![Internet restringido](imagenes/54-internet-restringido.png)

![Validación HTTPS exclusiva](imagenes/57-validacion-final-actualizaciones.png)

![Sesiones permitidas](imagenes/55-log-actualizaciones-permitidas.png)

![Detalle de NAT y HTTPS](imagenes/55b-log-actualizaciones-detalles.png)

![Denegaciones de salida](imagenes/56-log-internet-bloqueado.png)

## Resolución de incidencias

Inicialmente ICMP al gateway funcionaba, pero TCP/22 y TCP/443 fallaban. La captura en vmbr5 y vmbr8 mostró que los SYN se reenviaban y que no había SYN-ACK. Los contadores de Ubuntu `TcpInErrs` y `TcpInCsumErrors` aumentaron de 30 a 35 en una prueba. Tras desactivar TX checksum offloading en eth0 de CT190, CT191 y CT192, HTTPS respondió 200 OK y TCP/22 se estableció, sin nuevos errores de checksum (35 antes y después). No se relajaron las políticas del firewall. La persistencia tras reinicio requiere una prueba independiente.

## Configuraciones y scripts

- [Router ISP](configuraciones/R-ISP-20251331.txt)
- [Switch](configuraciones/SW-20251331.txt)
- [FortiGate — copia documental sanitizada](configuraciones/FGT-20251331.conf)
- [Scripts de implementación](scripts/)

Las configuraciones corresponden a las exportaciones disponibles. La copia del firewall no es un respaldo restaurable; se eliminaron bloques sensibles. Los scripts se reconstruyeron a partir de los procedimientos del laboratorio; no son transcripciones certificadas ni se ejecutaron nuevamente durante la preparación documental. No se distribuyen claves privadas.

## Alcance y limitaciones

El filtrado FQDN se basa en IP resueltas; no garantiza exclusividad de nombre cuando varios dominios comparten IP. El alcance probado es IPv4. FortiOS 7.0.3 y el acceso HTTP de gestión se mantienen en este laboratorio aislado, no como recomendación de producción. La actualización de un paquete no implica que todo Ubuntu esté actualizado.

## Evidencias pendientes de cierre

- Captura de VLAN 10 con HTTPS 200 y SSH/HTTP bloqueados después de corregir el checksum.
- Captura de las nueve políticas finales sin ventanas superpuestas, con HTTPS como único servicio de la política 8.
- Dashboard con hostname final, tablas de rutas y leases DHCP si se requieren como evidencias independientes; detalle de logs HTTPS, SSH y bloqueos LAN.
- Topología final con enlace lógico `port4 — vmbr8` identificado y textos legibles.
- Comprobación de persistencia del offloading tras reinicio controlado.
- Video de demostración y enlace al inicio del README.
