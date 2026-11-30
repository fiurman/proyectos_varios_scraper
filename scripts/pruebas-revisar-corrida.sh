#!/usr/bin/env bash
# Pruebas de revisar-corrida.sh: que calle cuando todo anda y hable cuando no.
#
#   ./scripts/pruebas-revisar-corrida.sh
set -uo pipefail
R="$(cd "$(dirname "$0")" && pwd)/revisar-corrida.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASARON=0; FALLARON=0
caso() { # nombre, patron esperado ("" = sin salida), log, [anterior]
  local out; out="$("$R" "$3" "${4:-}")"
  if { [ -z "$2" ] && [ -z "$out" ]; } || { [ -n "$2" ] && echo "$out" | grep -qE "$2"; }; then
    PASARON=$((PASARON + 1)); echo "  ✔ $1"
  else
    FALLARON=$((FALLARON + 1)); echo "  ✘ $1 (salio: '${out}')"
  fi
}
log() { printf '%s\n' "$@" | sed 's/^/[05:00:00] /' > "$TMP/$1.log"; sed -i '1d' "$TMP/$1.log"; }

log normal 'coope: 6300 productos (0 nuevos)' 'chango: 13500 productos (2 nuevos) [4 reintentos, 30s esperando]' \
  'Codigos de barras en disputa: 4 nuevos, 8 sin resolver. Vealos con: npm run conflictos' 'Listo en 90 minutos.'
log caida 'coope: 6300 productos (0 nuevos)' 'chango: 7000 productos (0 nuevos)' 'Listo en 80 minutos.'
log leve 'coope: 6000 productos (0 nuevos)' 'chango: 13000 productos (0 nuevos)' 'Listo en 90 minutos.'
log fallo 'coope: FALLO tras 120 productos — fetch failed' 'chango: 13500 productos (0 nuevos)' 'Listo en 60 minutos. Fallaron: coope.'
log salteado 'coope: 6300 productos (0 nuevos)' 'Listo en 90 minutos. Pasos salteados: promociones, match.'
log lento 'coope: 6300 productos (0 nuevos)' 'Listo en 155 minutos.'
log cortado 'coope: 6300 productos (0 nuevos)' 'Generando el snapshot...'
log error 'Error inesperado: Error: connect ECONNREFUSED'
log ninguna 'coope: FALLO tras 0 productos — 503' 'Ninguna cadena respondio: no se publica nada y queda el catalogo anterior.'
: > "$TMP/vacio.log"

caso 'corrida normal, con disputas de siempre: nada'      ''                          "$TMP/normal.log" "$TMP/normal.log"
caso 'sin log anterior: nada'                              ''                          "$TMP/normal.log"
caso 'variacion de menos del 10 %: nada'                   ''                          "$TMP/leve.log" "$TMP/normal.log"
caso 'una cadena trae la mitad'                            '^chango: 7000 .* 13500'    "$TMP/caida.log" "$TMP/normal.log"
caso 'una cadena falla'                                    '^coope: FALLO'             "$TMP/fallo.log"
caso 'pasos salteados'                                     'Pasos salteados: promociones, match' "$TMP/salteado.log"
caso 'tarda de mas'                                        'Tardo 155 minutos'         "$TMP/lento.log"
caso 'corta antes de terminar'                             'no llego al final'         "$TMP/cortado.log"
caso 'error inesperado'                                    '^Error inesperado'         "$TMP/error.log"
caso 'ninguna cadena responde'                             '^Ninguna cadena'           "$TMP/ninguna.log"
caso 'log vacio'                                           'vacio'                     "$TMP/vacio.log"
caso 'log anterior inexistente: no rompe'                  ''                          "$TMP/normal.log" "$TMP/no-existe.log"

echo; echo "$PASARON pasaron, $FALLARON fallaron"; [ "$FALLARON" = 0 ]
