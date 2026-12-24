# BombLAN

Jogo de bombas em rede local, para até 8 jogadores (pessoas e bots), em mapas
grandes que rolam. App nativo para Anbernic com MustardOS (muOS).

Testado em RG40XX H (2601.0 Jacaranda) e RG35XX H (2508.4 Loose Goose).

## Jogar
1. Todos os aparelhos no mesmo Wi-Fi.
2. No muOS: Applications > BombLAN.
3. Um jogador escolhe **Criar sala**; os outros, **Entrar em uma sala**.
   Se a sala não aparecer, use **Digitar endereço IP** (o host vê o seu na tela).

| Botão | Ação |
|---|---|
| Direcional / analógico | mover |
| A | soltar bomba, confirmar |
| B | voltar |
| Start | menu da partida |
| L / R | trocar quem você assiste |
| Select + Start | sair do jogo |

Modos: **Último vivo** (a arena fecha após 2 min, melhor de N rodadas) e
**Mata-mata** (5 min, com retorno em 3 s). Se o host sair, a sala acaba.

## Instalar
- **Por SSH:** `SSHPASS=<senha> scripts/deploy.sh <ip> [<ip>...]`
- **Manual:** copie `dist/BombLAN-<versão>.muxapp` para a pasta `ARCHIVE` do
  cartão e instale pelo Archive Manager.

Problemas? Veja `bomblan.log` na pasta do app.

## Desenvolver (Mac com Docker)
| Comando | O que faz |
|---|---|
| `scripts/build_runtime.sh` | compila LÖVE 11.5 e LuaJIT para aarch64 (uma vez) |
| `scripts/build.sh` | gera o `.muxapp` |
| `scripts/test.sh` | testes da simulação, dos bots e da rede |
| `scripts/smoke.sh` | jogo completo em vários containers, com capturas em `shots/` (`MODE=last` para uma partida até o fim) |
| `scripts/device_test.sh <host> <cliente>` | partida automática entre dois aparelhos, com FPS e atraso |
| `scripts/dev.sh [n]` | abre n janelas, se houver LÖVE no computador |

`src/sim` é Lua puro e roda só no host; `src/net` cuida de salas e
sincronização; `src/scenes` e `src/ui` são a interface. Ao mudar mensagens da
rede, aumente `P.VERSION` em `src/net/protocol.lua`.
