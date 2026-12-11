#!/usr/bin/env bash
set -euo pipefail

TIPO="${1:?Uso: bash scripts/carga.sh cpu|ram|disco [segundos]}"
DURACION="${2:-180}"

command -v stress-ng > /dev/null || { echo "Falta stress-ng" >&2; exit 1; }

case "$TIPO" in
  cpu)
    echo "Carga de CPU durante ${DURACION}s"
    stress-ng --cpu "$(nproc)" --timeout "${DURACION}s"
    ;;
  ram)
    KB=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
    BYTES=$((KB * 1024 * 98 / 100))
    echo "Reservo $BYTES bytes durante ${DURACION}s"
    stress-ng --vm 1 --vm-bytes "$BYTES" --vm-keep --timeout "${DURACION}s"
    ;;
  disco)
    echo "Carga de disco durante ${DURACION}s"
    stress-ng --hdd 2 --hdd-bytes 1G --hdd-opts direct,wr-seq --temp-path /var/tmp --timeout "${DURACION}s"
    ;;
  *)
    echo "Tipo desconocido: $TIPO" >&2
    exit 1
    ;;
esac

# Opciones configuradas:
# ----------------------
# --cpu "$(nproc)" -> un worker por CPU en línea, con 0 lanzaba 128 porque VMware declara 128 CPU posibles
# MemAvailable * 98 / 100 -> casi toda la memoria libre; con el 90 % el kernel libera caché y la disponible se queda en el 15 %
# --vm-keep -> mantiene la memoria reservada en lugar de liberarla y volver a pedirla
# --hdd 2 con direct,wr-seq -> O_DIRECT salta la caché y la CPU espera al disco (iowait 80-100 %); sync subía el tiempo de sistema y saltaba CPU alta
# --temp-path /var/tmp -> los archivos de prueba van al disco y no a la RAM de /tmp
# --timeout -> la carga termina sola y el problema pasa a RESOLVED
