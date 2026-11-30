#!/bin/bash
# Respaldo de /srv/proyecto hacia /srv/respaldos con instantaneas (enlaces duros)
# Cada copia queda en una carpeta con fecha; lo que no cambio se enlaza, no se copia.
# Ejecutar como root: sudo bash scripts/respaldo.sh
set -e

ORIGEN=/srv/proyecto/
DESTINO=/srv/respaldos
FECHA=$(date +%Y-%m-%d_%H%M%S)
ULTIMA=$(ls -1d "$DESTINO"/20* 2>/dev/null | tail -1)

if [ -n "$ULTIMA" ]; then
  rsync -aAXH --link-dest="$ULTIMA" "$ORIGEN" "$DESTINO/$FECHA/"
else
  rsync -aAXH "$ORIGEN" "$DESTINO/$FECHA/"
fi

# Conservar solo las 7 copias mas recientes
ls -1d "$DESTINO"/20* | head -n -7 | xargs -r rm -rf

echo "Respaldo creado: $DESTINO/$FECHA"
