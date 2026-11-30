#!/usr/bin/env bash
# Dice que tuvo de raro una corrida del refresco, una linea por motivo.
# Sin salida, la corrida fue normal y no hace falta avisar a nadie.
#
#   ./scripts/revisar-corrida.sh salida.log [anterior.log]
#
# Con el log de la corrida anterior, ademas compara cuantos productos trajo
# cada cadena. En noviembre de 2026 la variacion normal entre corridas no
# paso del 3 %, asi que una caida del 10 % ya no es ruido: suele ser una
# cadena que cambio su sitio y el scraper sigue "bien" trayendo la mitad.
#
# Los codigos de barras en disputa NO cuentan: salen en todas las corridas.
set -uo pipefail

LOG="${1:?falta el log}"
ANTERIOR="${2:-}"
CAIDA_MAX=10      # %
MINUTOS_MAX=140   # una corrida normal tarda 85 a 100

[ -s "$LOG" ] || { echo "El log de la corrida esta vacio."; exit 0; }

# Sin el prefijo de hora "[hh:mm:ss] ".
limpio() { sed -E 's/^\[[0-9:]+\] //' "$1"; }

limpio "$LOG" | grep -E '^[a-z_]+: FALLO' | cut -c1-160
limpio "$LOG" | grep -E '^(Ninguna cadena|Error inesperado)' | cut -c1-160
limpio "$LOG" | grep -oE 'Pasos salteados: [^.]*' | head -1

LISTO="$(limpio "$LOG" | grep -E '^Listo en [0-9]+ minutos' | tail -1)"
if [ -z "$LISTO" ]; then
  echo "La corrida no llego al final (no hay linea de \"Listo\")."
else
  MIN="$(echo "$LISTO" | grep -oE '[0-9]+' | head -1)"
  [ "$MIN" -gt "$MINUTOS_MAX" ] && echo "Tardo $MIN minutos (lo normal es 85 a 100)."
fi

# "clave: N productos" de cada log, como "clave N".
totales() { limpio "$1" | sed -nE 's/^([a-z_]+): ([0-9]+) productos.*/\1 \2/p'; }

if [ -n "$ANTERIOR" ] && [ -s "$ANTERIOR" ]; then
  while read -r CLAVE AHORA; do
    ANTES="$(totales "$ANTERIOR" | awk -v c="$CLAVE" '$1 == c { print $2 }' | tail -1)"
    [ -n "$ANTES" ] && [ "$ANTES" -gt 0 ] || continue
    if [ $((AHORA * 100)) -lt $((ANTES * (100 - CAIDA_MAX))) ]; then
      echo "$CLAVE: $AHORA productos, la corrida anterior trajo $ANTES."
    fi
  done < <(totales "$LOG")
fi
exit 0
