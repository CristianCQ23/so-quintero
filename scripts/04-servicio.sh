#!/bin/bash
# Paso 4: servicio estado (pagina de estado con systemd)
# Ejecutar desde la raiz del repo con: sudo bash scripts/04-servicio.sh
# Requiere que el usuario de sistema "estado" ya exista (scripts/02-usuarios.sh)
set -e

install -D -m 644 app/index.html /opt/estado/index.html
install -m 644 config/estado.service /etc/systemd/system/estado.service
mkdir -p /etc/systemd/system/estado.service.d
install -m 644 config/estado.service.d/limites.conf /etc/systemd/system/estado.service.d/limites.conf

systemctl daemon-reload
systemctl enable --now estado

# Comprobaciones
systemctl is-enabled estado
systemctl is-active estado
systemctl show estado -p MemoryMax -p TasksMax
systemd-analyze security estado --no-pager | tail -1
