#!/usr/bin/env bash
set -uo pipefail

cd "$(dirname "$0")/.."

FALLOS=0
comprobar() {
  local nombre="$1"
  shift
  if "$@" > /dev/null 2>&1; then
    echo "OK     $nombre"
  else
    echo "FALLO  $nombre"
    FALLOS=$((FALLOS + 1))
  fi
}

for c in zabbix-mysql zabbix-server zabbix-web; do
  comprobar "contenedor $c en marcha" test "$(docker inspect -f '{{.State.Running}}' "$c")" = "true"
done
comprobar "MySQL healthy" test "$(docker inspect -f '{{.State.Health.Status}}' zabbix-mysql)" = "healthy"
comprobar ".env con permiso 600" test "$(stat -c '%a' .env)" = "600"
comprobar "frontend en el 8080" curl -fsS -o /dev/null http://localhost:8080/
comprobar "server en el 10051" nc -z localhost 10051
comprobar "agente de vm-ubu-zbx en el 10050" nc -z 192.168.60.62 10050
comprobar "agente de vm-ubu-app en el 10050" nc -z 192.168.60.60 10050
comprobar "agente de vm-ubu-pgsql en el 10050" nc -z 192.168.60.61 10050

LOGIN=$(curl -s -H "Content-Type: application/json-rpc" -d '{"jsonrpc":"2.0","method":"user.login","params":{"username":"Admin","password":"zabbix"},"id":1}' http://localhost:8080/api_jsonrpc.php)
comprobar "la contraseña por defecto de Admin ya no funciona" bash -c "! echo '$LOGIN' | grep -q '\"result\"'"

if [ "$FALLOS" -eq 0 ]; then
  echo "Todo correcto"
else
  echo "$FALLOS comprobaciones han fallado"
  exit 1
fi

# Opciones configuradas:
# ----------------------
# set -uo pipefail sin -e -> el script sigue tras un fallo para listarlos todos
# comprobar() -> imprime OK o FALLO y cuenta los fallos
# docker inspect -f -> estado de los contenedores sin depender del idioma
# stat -c '%a' -> permisos del .env en octal
# nc -z -> prueba el puerto sin enviar datos
# user.login con la contraseña por defecto -> si devuelve result, Admin no se cambió
