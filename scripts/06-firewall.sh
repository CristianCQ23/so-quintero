#!/bin/bash
# Firewall ufw: bloquea todo lo entrante y permite solo SSH
# Ejecutar desde la raiz del repo con: sudo bash scripts/06-firewall.sh
# Importante: permitir SSH ANTES de activar, para no quedar fuera de la VM.
set -e

ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw --force enable

# Comprobacion
ufw status verbose
