#!/bin/bash
# Hardening segun Lynis: tres cambios de bajo riesgo
# Ejecutar desde la raiz del repo con: sudo bash scripts/08-hardening.sh
# Deja una sesion SSH abierta mientras lo ejecutas, por si algo falla.
set -e

# DEB-0280: /tmp privado por sesion
apt install -y libpam-tmpdir

# PKGS-7394: versiones de paquetes
apt install -y apt-show-versions

# SSH-7408: opciones de SSH mas estrictas
# (AllowTcpForwarding se deja activo para no romper VS Code Remote-SSH)
cat > /etc/ssh/sshd_config.d/10-endurecimiento.conf << 'CONF'
MaxAuthTries 3
X11Forwarding no
LogLevel VERBOSE
ClientAliveCountMax 2
CONF

sshd -t && echo sintaxis-ok
systemctl restart ssh

# Comprobacion
sshd -T | grep -E '^(maxauthtries|x11forwarding|loglevel|clientalivecountmax)'
