#!/bin/bash
# Paso 5: respaldos con instantaneas (rsync + enlaces duros) y timer de systemd
# Ejecutar desde la raiz del repo con: sudo bash scripts/05-respaldos.sh
# Nota: el volumen LVM datos/respaldos (1 GB, ext4) ya existia del curso, montado en
# /srv/respaldos con nodev,nosuid,noexec en /etc/fstab. Aqui solo se verifica.
set -e

# Comprobaciones del volumen
vgs datos
lvs datos
findmnt -no OPTIONS /srv/respaldos
grep respaldos /etc/fstab

# Instalar el script, el servicio y el timer
install -m 755 scripts/respaldo.sh /usr/local/bin/respaldo.sh
install -m 644 config/respaldo.service config/respaldo.timer /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now respaldo.timer

# Comprobacion
systemctl list-timers respaldo.timer --no-pager

# Para probar la restauracion (ejemplo, ajustar la carpeta de la fecha):
#   sudo getfacl /srv/proyecto/informe.txt
#   sudo rm /srv/proyecto/informe.txt
#   sudo rsync -aAX /srv/respaldos/<fecha>/informe.txt /srv/proyecto/
#   sudo getfacl /srv/proyecto/informe.txt
