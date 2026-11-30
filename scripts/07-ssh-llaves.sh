#!/bin/bash
# SSH solo con llaves: desactiva la autenticacion por contrasena
# Ejecutar desde la raiz del repo con: sudo bash scripts/07-ssh-llaves.sh
# Importante: instalar ANTES tu llave publica en ~/.ssh/authorized_keys
# (desde tu equipo: ssh-keygen -t ed25519, y copiar la linea de id_ed25519.pub)
# y comprobar que entras con ella. Si no, quedas fuera de la VM.
# Deja una sesion abierta mientras pruebas.
set -e

cat > /etc/ssh/sshd_config.d/05-sin-contrasena.conf << 'CONF'
PasswordAuthentication no
CONF

sshd -t && echo sintaxis-ok
systemctl restart ssh

# Comprobacion
sshd -T | grep passwordauthentication
