# so-quintero — Mi servidor en producción

## Qué es
Servidor Linux en una VM de VirtualBox (`srv-Quintero`) que sirve una página de estado con systemd y una copia de ella en un contenedor Docker aislado, con respaldos automáticos con instantáneas. Se entra por SSH con llave: `ssh srv`, que usa el reenvío de puertos de VirtualBox `127.0.0.1:2222 → 22` (usuario `vboxuser`). La contraseña de SSH está desactivada.

## Reconstruir desde cero
Todo lo configurado a mano está en `scripts/` y `config/`. Los scripts se ejecutan desde la raíz del repositorio, con `sudo bash scripts/<nombre>.sh`.

1. **Instalación y SSH con llaves.** VM de VirtualBox con red NAT y reenvío `127.0.0.1:2222 → 22`. Desde el equipo propio: `ssh-keygen -t ed25519`, y se copia la línea de `id_ed25519.pub` a `~/.ssh/authorized_keys` de la VM. Se comprueba que se entra con la llave y solo entonces se ejecuta `scripts/07-ssh-llaves.sh`, que crea `/etc/ssh/sshd_config.d/05-sin-contrasena.conf` con `PasswordAuthentication no`, revisa la sintaxis y reinicia SSH. Hay que dejar una sesión abierta mientras se prueba.
2. **Usuarios, grupos, /srv/proyecto, sudo mínimo y SUID.** `scripts/02-usuarios.sh`. Los usuarios `beto` y `carla` y el grupo `auditoria` ya existían del curso.
3. **Límite de procesos.** El límite está en el servicio, no en PAM: `config/estado.service.d/limites.conf` define `TasksMax=50` (procesos e hilos) y `MemoryMax=64M`. En `/etc/security/limits.conf` no hay ninguna línea `nproc` activa. Se comprueba con `systemctl show estado -p MemoryMax -p TasksMax`.
4. **Servicio estado, firewall y actualizaciones automáticas.**
   - `scripts/04-servicio.sh` copia `app/index.html` a `/opt/estado`, instala `config/estado.service` y su drop-in, y ejecuta `systemctl enable --now estado`. El servicio corre como el usuario de sistema `estado`, con `Restart=always`, sin capabilities (`CapabilityBoundingSet=` vacío), `NoNewPrivileges=true` y `ProtectSystem=strict`, entre otras opciones de endurecimiento.
   - `scripts/06-firewall.sh` configura `ufw`: bloquea todo lo entrante y permite solo SSH, que se permite antes de activar el firewall para no quedar fuera.
   - Actualizaciones automáticas: `unattended-upgrades` está habilitado (`systemctl is-enabled unattended-upgrades` → `enabled`).
5. **Discos, LVM, fstab y respaldos.** El volumen LVM `datos/respaldos` (1 GB, ext4) ya existía del curso y se monta en `/srv/respaldos` con las opciones `defaults,nodev,nosuid,noexec` (línea en `/etc/fstab`). `scripts/05-respaldos.sh` instala `scripts/respaldo.sh` (rsync con enlaces duros: cada copia queda en una carpeta con fecha y lo que no cambió se enlaza, no se copia), `config/respaldo.service` y `config/respaldo.timer`.
6. **Docker y contenedor.** `scripts/contenedor.sh` crea el contenedor `estado-c` con la imagen `python:3-alpine`: usuario `65534:65534` (nobody), `--cap-drop ALL`, `no-new-privileges`, `--read-only`, memoria de 128 MB (`--memory 128m --memory-swap 128m`), `--pids-limit 50`, publicado solo en `127.0.0.1:8081` y con `/opt/estado` montado en solo lectura.

## SUID encontrados
Se buscó con `sudo find / -xdev -perm -4000 -type f 2>/dev/null | grep -vE '^/usr/(bin|lib)/'`. Aparece un solo binario fuera de `/usr/bin` y `/usr/lib`:

- `/usr/libexec/pam-tmpdir/pam-tmpdir-helper`: lo instala el paquete `libpam-tmpdir`, que se agregó en el Cambio 1 del Hardening (DEB-0280). Es el ayudante que prepara el `/tmp` privado de cada sesión. Es legítimo, viene del paquete de Debian y se deja como está.

## Hardening
Índice de Lynis: línea base 56 → final 62 (`docs/lynis-linea-base.txt` y `docs/lynis-final.txt`). Antes de los cambios, y ya con el firewall y SSH con llaves, el índice era 59. Antes de empezar se tomó una instantánea de la VM llamada `antes-hardening`. Los tres cambios están en `scripts/08-hardening.sh`.

### Cambio 1: DEB-0280 (libpam-tmpdir)
- Qué se cambió: `sudo apt install -y libpam-tmpdir`.
- Por qué: da a cada sesión su propio directorio temporal privado, de modo que otros usuarios no pueden leer ni predecir sus archivos en `/tmp`. Es de bajo riesgo.
- Cómo se comprobó: tras volver a medir con Lynis, DEB-0280 ya no aparece entre las sugerencias (`grep -oE 'suggestion\[\]=DEB-0280' ~/lynis-final.txt` no devuelve nada). Este paquete trae el binario SUID explicado arriba.

### Cambio 2: PKGS-7394 (apt-show-versions)
- Qué se cambió: `sudo apt install -y apt-show-versions`.
- Por qué: permite ver qué versión de cada paquete está instalada y cuáles tienen actualización, lo que ayuda a vigilar los parches pendientes. No cambia el comportamiento del sistema.
- Cómo se comprobó: PKGS-7394 ya no aparece en `lynis-final.txt`.

### Cambio 3: SSH-7408 (opciones de SSH)
- Qué se cambió: se creó `/etc/ssh/sshd_config.d/10-endurecimiento.conf` con `MaxAuthTries 3`, `X11Forwarding no`, `LogLevel VERBOSE` y `ClientAliveCountMax 2`.
- Por qué: `MaxAuthTries 3` limita los intentos de autenticación por conexión; `X11Forwarding no` quita el reenvío gráfico, que este servidor no usa; `LogLevel VERBOSE` deja más detalle en el registro (por ejemplo, la huella de la llave con la que se entra); `ClientAliveCountMax 2` cierra las sesiones que dejaron de responder.
- Qué no se cambió: `AllowTcpForwarding` se dejó activo a propósito, porque desactivarlo puede romper VS Code Remote-SSH. Por eso SSH-7408 puede seguir apareciendo en Lynis.
- Cómo se comprobó: `sudo sshd -t` dio sintaxis correcta y `sudo sshd -T` mostró los cuatro valores aplicados. Después de reiniciar SSH, con una sesión abierta, se entró desde otra terminal con `ssh -p 2222 vboxuser@127.0.0.1`.

### Sugerencias que no se aplicaron
KRNL-6000 (parámetros del kernel) y BANN-7126 (aviso legal) no eran obligatorias y no se atendieron. AUTH-9286 (caducidad de contraseñas) no se aplica: nadie entra al servidor con contraseña, porque SSH solo acepta llaves.

## Comprobar que funciona
Comandos para verificar el servidor y lo que debe salir en cada uno (resultados reales de esta VM).

| Qué se comprueba | Comando | Debe salir |
|---|---|---|
| sudo mínimo | `sudo -l -U beto` | Solo `(root) /usr/bin/systemctl restart ssh` |
| Carpeta del equipo | `ls -ld /srv/proyecto` | `drwxrws---+ 2 root equipo ...` (SGID y ACL) |
| Servicio habilitado | `systemctl is-enabled estado` | `enabled` |
| Se recupera de un fallo | `sudo systemctl kill -s KILL estado; sleep 4; systemctl is-active estado` | `active` |
| Exposición del servicio | `systemd-analyze security estado --no-pager \| tail -1` | `Overall exposure level for estado.service: 3.0 OK` (menor que 7) |
| Límites del servicio | `systemctl show estado -p MemoryMax -p TasksMax` | `MemoryMax=67108864` y `TasksMax=50` |
| LVM | `sudo lvs datos; sudo vgs datos` | Volumen `respaldos` de 1.00g; `VFree` de 1.07g |
| Opciones del volumen | `findmnt -no OPTIONS /srv/respaldos` | `rw,nosuid,nodev,noexec,relatime` |
| Respaldo automático | `systemctl list-timers respaldo.timer --no-pager` | `respaldo.timer` activo, con próxima ejecución a las 02:00 UTC |
| Contenedor sin root | `sudo docker exec estado-c id` | `uid=65534(nobody) gid=65534(nobody)` |
| Límite del contenedor | `sudo docker stats --no-stream estado-c` | Memoria `... / 128MiB` |
| Contenedor publicado | `curl -s http://127.0.0.1:8081/ \| head -3` | Las primeras líneas de la página (`<!DOCTYPE html>`) |

## Restaurar un archivo desde el respaldo
Prueba hecha en esta VM: se borra un archivo de `/srv/proyecto` y se recupera de una instantánea con sus permisos.

1. Guardar los permisos de antes: `sudo getfacl -p /srv/proyecto/informe.txt > ~/acl-antes.txt` (dueño `root`, grupo `equipo`, `user::rw-`, `group::r--`, `other::r--`).
2. Comprobar que el archivo está en la instantánea: `sudo ls -la /srv/respaldos/2026-11-30_173857`.
3. Borrar el archivo: `sudo rm /srv/proyecto/informe.txt`. `ls -la /srv/proyecto` ya no lo muestra.
4. Restaurar con `cp -a`, que conserva dueño, grupo, permisos y fechas: `sudo cp -a /srv/respaldos/2026-11-30_173857/informe.txt /srv/proyecto/`.
5. Guardar los permisos de después y compararlos: `sudo getfacl -p /srv/proyecto/informe.txt > ~/acl-despues.txt` y `diff ~/acl-antes.txt ~/acl-despues.txt`.

Resultado: `diff` no muestra diferencias (los permisos son idénticos) y el contenido sigue siendo `informe de prueba`.

Cada carpeta de `/srv/respaldos` tiene la fecha y hora en que se hizo la copia, así que para otra restauración se elige la instantánea que se necesite.

## Requisitos previos
Antes de ejecutar los scripts, la VM debe tener esto:

- **Sistema operativo:** Ubuntu 26.04 LTS (`cat /etc/os-release`).
- **Docker:** paquete `docker.io` de los repositorios de Ubuntu (versión `29.1.3-0ubuntu4.1`): `sudo apt install -y docker.io`. `scripts/contenedor.sh` descarga la imagen `python:3-alpine` con `docker pull`.
- **Actualizaciones automáticas:** paquete `unattended-upgrades` (`2.12ubuntu9`): `sudo apt install -y unattended-upgrades`. Se comprueba con `systemctl is-enabled unattended-upgrades` → `enabled`.
- **Volumen de respaldos:** el volumen LVM `datos/respaldos` (1 GB, ext4) ya existía del curso y se monta en `/srv/respaldos` con la línea de `/etc/fstab`: `UUID=ee77c7db-6149-45eb-bf4f-8f5dda7dd1ad /srv/respaldos ext4 defaults,nodev,nosuid,noexec 0 2`. Si se reconstruye en otra VM, el UUID cambia: se obtiene con `sudo blkid`.
- **Herramienta de auditoría:** `lynis` (se usa en la sección Hardening).
