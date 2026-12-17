#!/usr/bin/env bash

set -u

BACKUP_DIR="/home/pacheco/Escritorio/practicas Fidel/respaldos"
LOG_FILE="$BACKUP_DIR/registro-respaldos.log"

if ! mkdir -p "$BACKUP_DIR"; then
    echo "No se pudo crear la carpeta de respaldos."
    exit 1
fi

FECHA=$(date '+%Y%m%d_%H%M%S')
ARCHIVO="$BACKUP_DIR/bdventas_$FECHA.dump"
INICIO=$(date '+%Y-%m-%d %H:%M:%S')
SEGUNDOS_INICIO=$(date +%s)

if pg_dump --host=localhost --port=5432 --username=postgres \
    --format=custom --dbname=bdventas --file="$ARCHIVO"; then
    CODIGO=0
else
    CODIGO=$?
fi

DURACION=$(( $(date +%s) - SEGUNDOS_INICIO ))

if [ "$CODIGO" -eq 0 ]; then
    TAMANO=$(du -h "$ARCHIVO" | cut -f1)
    RESULTADO="exitoso"
else
    TAMANO="no disponible"
    RESULTADO="fallido"
fi

printf '%s | resultado=%s | codigo=%s | duracion=%ss | tamano=%s | archivo=%s\n' \
    "$INICIO" "$RESULTADO" "$CODIGO" "$DURACION" "$TAMANO" "$ARCHIVO" \
    | tee -a "$LOG_FILE"

exit "$CODIGO"
