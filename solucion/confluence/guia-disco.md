# Guía de resolución: disco saturado (iowait)

## Síntoma

Zabbix abre el problema "Disco saturado" cuando la CPU pasa más del 20 % del tiempo esperando al disco durante un minuto.

## Comprobar

1. Entrar por SSH a la VM que aparece en el ticket.
2. Ver qué proceso escribe más: `sudo iotop -o -b -n 3` (si no está, `sudo apt-get install -y iotop`).
3. Ver el uso por dispositivo: `iostat -x 2 3` (paquete `sysstat`).
4. Comprobar el espacio libre: `df -h`.

## Resolver

1. Parar el proceso que escribe sin parar o limitar su ritmo.
2. Si es una base de datos, revisar consultas o copias que se estén ejecutando.
3. Si el disco está lleno, liberar espacio o ampliarlo.

## Escalar

Si el iowait sigue alto con el disco casi en reposo, puede ser el almacenamiento del anfitrión. Abrir una incidencia de nivel 2 con la salida de `iostat`.
