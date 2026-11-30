#!/bin/bash
# Paso 6: contenedor aislado estado-c (Docker)
# Ejecutar desde la raiz del repo con: sudo bash scripts/contenedor.sh
# Sirve la pagina de /opt/estado (creada en el paso 4) con python http.server.
set -e

docker pull python:3-alpine
docker rm -f estado-c 2>/dev/null || true

docker run -d --name estado-c \
  --restart unless-stopped \
  --user 65534:65534 \
  --cap-drop ALL \
  --security-opt no-new-privileges \
  --read-only \
  --memory 128m --memory-swap 128m \
  --pids-limit 50 \
  -p 127.0.0.1:8081:8000 \
  -v /opt/estado:/app:ro \
  python:3-alpine python -m http.server 8000 --directory /app

# Comprobaciones
sleep 2
docker exec estado-c id
docker stats --no-stream estado-c
curl -s http://127.0.0.1:8081/ | head -3
