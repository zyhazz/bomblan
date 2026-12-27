# BombLAN

[Português](README.md) | **English** | [Español](README.es.md)

A bomb game over the local network for up to 8 players (people and bots), on
large scrolling maps. Native app for Anbernic handhelds running MustardOS (muOS).

| | |
|:---:|:---:|
| ![BombLAN main menu](docs/en/menu.png) | ![Room with eight players, people and bots](docs/en/room.png) |
| Menu | Room |
| ![Match with a cross-shaped explosion and items on the ground](docs/en/match.png) | ![Walls filling the edges of the arena](docs/en/closing.png) |
| Match | Arena closing in Last alive mode |

Tested on the RG40XX H (2601.0 Jacaranda, 2612 Supernova) and RG35XX H (2508.4 Loose Goose).

## Play
1. Connect all devices to the same Wi-Fi.
2. In muOS: Applications > BombLAN.
3. One player picks **Create room**; the others pick **Join a room**.
   If the room does not show up, use **Enter IP address** (the host sees theirs on screen).

| Button | Action |
|---|---|
| D-pad / stick | move |
| A | drop a bomb, confirm |
| B | back |
| Start | match menu |
| L / R | change who you are watching |
| X or Y | delete a letter, on the name screen |
| Select + Start | quit the game |

Languages: Portuguese, English and Spanish. On first run the game follows the
muOS language; to change it, go to **Options > Language**. Each device uses its
own, even in the same room.

Modes: **Last alive** (the arena closes after 2 min, best of N rounds) and
**Deathmatch** (5 min, back in 3 s). If the host leaves, the room closes.

## Install
Download the latest version from [Releases](https://github.com/zyhazz/bomblan/releases).

### From the SD card
1. Download `BombLAN-<version>.muxapp`. Do not unzip it.
2. Turn the device off, take the card out and open it on a computer.
3. Copy the file to the `ARCHIVE` folder, at the root of the partition that holds the `MUOS` folder.
4. Put the card back and turn the device on.
5. Open **Applications > Archive Manager** and pick BombLAN.
6. When it finishes, open **Applications > BombLAN**.

### Over the network (SSH)
With SSH enabled on the device, replace the card steps with this command:

```sh
scp BombLAN-<version>.muxapp root@<device-ip>:/mnt/mmc/ARCHIVE/
```

Then continue from step 5.

### Update and remove
- **Update:** close the game and install the new version over it. Your name and options are kept.
  All devices should run the same version.
- **Remove:** delete the `MUOS/application/BombLAN` folder from the card.

### From source
`SSHPASS=<password> scripts/deploy.sh <ip> [<ip>...]` builds the package and installs it on several devices at once.

Trouble? Check `bomblan.log` in the app folder.

## Develop (Mac with Docker)
| Command | What it does |
|---|---|
| `scripts/build_runtime.sh` | builds LÖVE 11.5 and LuaJIT for aarch64 (once) |
| `scripts/build.sh` | creates the `.muxapp` |
| `scripts/test.sh` | tests for the simulation, bots, network and translations |
| `scripts/smoke.sh` | the full game in several containers, with screenshots in `shots/` (`MODE=last` for a match played to the end) |
| `scripts/device_test.sh <host> <client>` | automatic match between two devices, with FPS and latency |
| `scripts/dev.sh [n]` | opens n windows, if LÖVE is installed on the computer |

`src/sim` is pure Lua and runs only on the host; `src/net` handles rooms and
synchronization; `src/scenes` and `src/ui` are the interface. When network
messages change, increase `P.VERSION` in `src/net/protocol.lua`. Translations
are in `src/lang.lua`: the Portuguese text is the key (`L "Criar sala"`).
