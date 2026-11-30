#!/bin/bash
# Paso 2: usuarios, grupos, /srv/proyecto, sudo minimo y revision de SUID
# Ejecutar con: sudo bash scripts/02-usuarios.sh
# Nota: los usuarios beto y carla y el grupo auditoria ya existian del curso.
set -e

getent group equipo >/dev/null || groupadd equipo
id dario >/dev/null 2>&1 || useradd -m -s /bin/bash -G equipo dario
usermod -aG equipo carla
id estado >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin estado

mkdir -p /srv/proyecto
chown root:equipo /srv/proyecto
chmod 2770 /srv/proyecto
setfacl -m g:auditoria:rx /srv/proyecto

echo 'beto ALL=(root) /usr/bin/systemctl restart ssh' > /etc/sudoers.d/beto
chmod 0440 /etc/sudoers.d/beto
visudo -cf /etc/sudoers.d/beto

# Revision de binarios SUID
find / -xdev -perm -4000 -type f 2>/dev/null
