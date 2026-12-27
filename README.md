# BombLAN

**Português** | [English](README.en.md) | [Español](README.es.md)

Jogo de bombas em rede local, para até 8 jogadores (pessoas e bots), em mapas
grandes que rolam. App nativo para Anbernic com MustardOS (muOS).

| | |
|:---:|:---:|
| ![Menu inicial do BombLAN](docs/menu.png) | ![Sala com oito jogadores, entre pessoas e bots](docs/sala.png) |
| Menu | Sala |
| ![Partida com uma explosão em cruz e itens no chão](docs/partida.png) | ![Paredes ocupando as bordas da arena](docs/arena-fechando.png) |
| Partida | Arena fechando no modo Último vivo |

Testado em RG40XX H (2601.0 Jacaranda, 2612 Supernova) e RG35XX H (2508.4 Loose Goose).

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
| X ou Y | apagar letra, na tela do nome |
| Select + Start | sair do jogo |

Idiomas: português, inglês e espanhol. Na primeira vez o jogo segue o idioma do
muOS; para trocar, vá em **Opções > Idioma**. Cada aparelho usa o seu, mesmo
estando na mesma sala.

Modos: **Último vivo** (a arena fecha após 2 min, melhor de N rodadas) e
**Mata-mata** (5 min, com retorno em 3 s). Se o host sair, a sala acaba.

## Instalar
Baixe a última versão em [Releases](https://github.com/zyhazz/bomblan/releases).

### Pelo cartão SD
1. Baixe o arquivo `BombLAN-<versão>.muxapp`. Não descompacte.
2. Desligue o aparelho, tire o cartão e abra-o no computador.
3. Copie o arquivo para a pasta `ARCHIVE`, na raiz da partição onde fica a pasta `MUOS`.
4. Coloque o cartão de volta e ligue o aparelho.
5. Abra **Aplicativos > Gerenciador de Pacotes** (*Applications > Archive Manager*) e escolha o BombLAN.
6. Quando terminar, abra **Aplicativos > BombLAN**.

### Pela rede (SSH)
Com o SSH ligado no aparelho, troque o passo do cartão por este comando:

```sh
scp BombLAN-<versão>.muxapp root@<ip-do-aparelho>:/mnt/mmc/ARCHIVE/
```

Depois siga a partir do passo 5.

### Atualizar e remover
- **Atualizar:** feche o jogo e instale a versão nova por cima. Nome e opções são mantidos.
  Todos os aparelhos devem usar a mesma versão.
- **Remover:** apague a pasta `MUOS/application/BombLAN` do cartão.

### Direto do código
`SSHPASS=<senha> scripts/deploy.sh <ip> [<ip>...]` gera o pacote e instala em vários aparelhos de uma vez.

Problemas? Veja `bomblan.log` na pasta do app.

## Desenvolver (Mac com Docker)
| Comando | O que faz |
|---|---|
| `scripts/build_runtime.sh` | compila LÖVE 11.5 e LuaJIT para aarch64 (uma vez) |
| `scripts/build.sh` | gera o `.muxapp` |
| `scripts/test.sh` | testes da simulação, dos bots, da rede e das traduções |
| `scripts/smoke.sh` | jogo completo em vários containers, com capturas em `shots/` (`MODE=last` para uma partida até o fim) |
| `scripts/device_test.sh <host> <cliente>` | partida automática entre dois aparelhos, com FPS e atraso |
| `scripts/dev.sh [n]` | abre n janelas, se houver LÖVE no computador |

`src/sim` é Lua puro e roda só no host; `src/net` cuida de salas e
sincronização; `src/scenes` e `src/ui` são a interface. Ao mudar mensagens da
rede, aumente `P.VERSION` em `src/net/protocol.lua`. As traduções ficam em
`src/lang.lua`: o texto em português é a chave (`L "Criar sala"`).
