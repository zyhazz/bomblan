# BombLAN

[Português](README.md) | [English](README.en.md) | **Español**

Juego de bombas en red local para hasta 8 jugadores (personas y bots), en mapas
grandes con desplazamiento. App nativa para consolas Anbernic con MustardOS (muOS).

| | |
|:---:|:---:|
| ![Menú principal de BombLAN](docs/es/menu.png) | ![Sala con ocho jugadores, entre personas y bots](docs/es/sala.png) |
| Menú | Sala |
| ![Partida con una explosión en cruz y objetos en el suelo](docs/es/partida.png) | ![Muros ocupando los bordes de la arena](docs/es/arena-cerrandose.png) |
| Partida | La arena se cierra en el modo Último vivo |

Probado en RG40XX H (2601.0 Jacaranda, 2612 Supernova) y RG35XX H (2508.4 Loose Goose).

## Jugar
1. Conecta todas las consolas al mismo Wi-Fi.
2. En muOS: Applications > BombLAN.
3. Un jugador elige **Crear sala**; los demás, **Unirse a una sala**.
   Si la sala no aparece, usa **Escribir dirección IP** (el host ve la suya en pantalla).

| Botón | Acción |
|---|---|
| Cruceta / stick | mover |
| A | poner una bomba, confirmar |
| B | volver |
| Start | menú de la partida |
| L / R | cambiar a quién miras |
| X o Y | borrar una letra, en la pantalla del nombre |
| Select + Start | salir del juego |

Idiomas: portugués, inglés y español. La primera vez el juego sigue el idioma de
muOS; para cambiarlo, ve a **Opciones > Idioma**. Cada consola usa el suyo,
aunque estén en la misma sala.

Modos: **Último vivo** (la arena se cierra a los 2 min, al mejor de N rondas) y
**Combate** (5 min, con reaparición a los 3 s). Si el host sale, la sala se cierra.

## Instalar
Descarga la última versión en [Releases](https://github.com/zyhazz/bomblan/releases).

Los nombres de los menús de muOS aparecen aquí en inglés; pueden cambiar según el
idioma de la consola.

### Con la tarjeta SD
1. Descarga el archivo `BombLAN-<versión>.muxapp`. No lo descomprimas.
2. Apaga la consola, saca la tarjeta y ábrela en el ordenador.
3. Copia el archivo a la carpeta `ARCHIVE`, en la raíz de la partición donde está la carpeta `MUOS`.
4. Vuelve a poner la tarjeta y enciende la consola.
5. Abre **Applications > Archive Manager** y elige BombLAN.
6. Cuando termine, abre **Applications > BombLAN**.

### Por la red (SSH)
Con SSH activado en la consola, sustituye los pasos de la tarjeta por este comando:

```sh
scp BombLAN-<versión>.muxapp root@<ip-de-la-consola>:/mnt/mmc/ARCHIVE/
```

Después sigue desde el paso 5.

### Actualizar y eliminar
- **Actualizar:** cierra el juego e instala la versión nueva encima. Se conservan el nombre y las opciones.
  Todas las consolas deben usar la misma versión.
- **Eliminar:** borra la carpeta `MUOS/application/BombLAN` de la tarjeta.

### Desde el código
`SSHPASS=<contraseña> scripts/deploy.sh <ip> [<ip>...]` genera el paquete y lo instala en varias consolas a la vez.

¿Problemas? Mira `bomblan.log` en la carpeta de la app.

## Desarrollar (Mac con Docker)
| Comando | Qué hace |
|---|---|
| `scripts/build_runtime.sh` | compila LÖVE 11.5 y LuaJIT para aarch64 (una vez) |
| `scripts/build.sh` | genera el `.muxapp` |
| `scripts/test.sh` | pruebas de la simulación, los bots, la red y las traducciones |
| `scripts/smoke.sh` | el juego completo en varios contenedores, con capturas en `shots/` (`MODE=last` para una partida hasta el final) |
| `scripts/device_test.sh <host> <cliente>` | partida automática entre dos consolas, con FPS y latencia |
| `scripts/dev.sh [n]` | abre n ventanas, si LÖVE está instalado en el ordenador |

`src/sim` es Lua puro y se ejecuta solo en el host; `src/net` se encarga de las
salas y la sincronización; `src/scenes` y `src/ui` son la interfaz. Si cambian los
mensajes de red, aumenta `P.VERSION` en `src/net/protocol.lua`. Las traducciones
están en `src/lang.lua`: el texto en portugués es la clave (`L "Criar sala"`).
