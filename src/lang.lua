-- Interface languages. The Portuguese text is the key, so messages that cross
-- the network travel in Portuguese and each device shows them in its own
-- language. L "text" translates; unknown text comes back unchanged.
local Lang = { list = { "pt", "en", "es" }, names = { pt = "Português", en = "English", es = "Español" }, current = "pt",
  player = { pt = "JOGADOR", en = "PLAYER", es = "JUGADOR" } }

-- [Portuguese] = { English, Spanish }
Lang.text = {
  -- menu
  ["Criar sala"] = { "Create room", "Crear sala" },
  ["Entrar em uma sala"] = { "Join a room", "Unirse a una sala" },
  ["Opções"] = { "Options", "Opciones" },
  ["Sair"] = { "Quit", "Salir" },
  ["A escolhe    Select+Start sai do jogo"] = { "A select    Select+Start quit game", "A elegir    Select+Start salir del juego" },
  -- rooms
  ["Salas na rede"] = { "Rooms on the network", "Salas en la red" },
  ["outra versão"] = { "other version", "otra versión" },
  ["jogando"] = { "playing", "jugando" },
  ["Essa sala usa outra versão do jogo"] = { "This room uses another version of the game", "Esta sala usa otra versión del juego" },
  ["Digitar endereço IP"] = { "Enter IP address", "Escribir dirección IP" },
  ["Endereço IP do host"] = { "Host IP address", "Dirección IP del host" },
  ["Procurando salas"] = { "Looking for rooms", "Buscando salas" },
  ["Os aparelhos precisam estar no mesmo Wi-Fi."] = { "All devices must be on the same Wi-Fi.", "Las consolas deben estar en el mismo Wi-Fi." },
  ["Busca indisponível: %s"] = { "Search unavailable: %s", "Búsqueda no disponible: %s" },
  ["A entra    B volta"] = { "A join    B back", "A entrar    B volver" },
  -- text entry
  ["Seu nome"] = { "Your name", "Tu nombre" },
  ["Cada parte vai até 255"] = { "Each part goes up to 255", "Cada parte llega hasta 255" },
  ["Escreva um nome"] = { "Enter a name", "Escribe un nombre" },
  ["Direcional escolhe    X apaga    A confirma    B cancela"] = { "D-pad choose    X delete    A confirm    B cancel",
    "Cruceta elegir    X borrar    A confirmar    B cancelar" },
  ["Direcional escolhe    A confirma    B cancela"] = { "D-pad choose    A confirm    B cancel", "Cruceta elegir    A confirmar    B cancelar" },
  -- options
  ["Idioma"] = { "Language", "Idioma" },
  ["Nome"] = { "Name", "Nombre" },
  ["Efeitos sonoros"] = { "Sound effects", "Efectos de sonido" },
  ["Música"] = { "Music", "Música" },
  ["Trocar A e B"] = { "Swap A and B", "Intercambiar A y B" },
  ["Voltar"] = { "Back", "Volver" },
  ["sim"] = { "yes", "sí" },
  ["não"] = { "no", "no" },
  ["Botões: %s   (%s)\nControle: %s\nTela: %dx%d   %d FPS   %s\nIP: %s"] = {
    "Buttons: %s   (%s)\nController: %s\nScreen: %dx%d   %d FPS   %s\nIP: %s",
    "Botones: %s   (%s)\nMando: %s\nPantalla: %dx%d   %d FPS   %s\nIP: %s" },
  [" (sem mapa)"] = { " (no mapping)", " (sin mapa)" },
  ["botão %d"] = { "button %d", "botón %d" },
  ["nenhum"] = { "none", "ninguno" },
  ["sem rede"] = { "no network", "sin red" },
  ["A muda    B volta"] = { "A change    B back", "A cambiar    B volver" },
  -- room
  ["Sala de %s"] = { "%s's room", "Sala de %s" },
  ["Último vivo"] = { "Last alive", "Último vivo" },
  ["Mata-mata"] = { "Deathmatch", "Combate" },
  ["Médio"] = { "Medium", "Mediano" },
  ["Grande"] = { "Large", "Grande" },
  ["Modo"] = { "Mode", "Modo" },
  ["Mapa"] = { "Map", "Mapa" },
  ["Bots"] = { "Bots", "Bots" },
  ["%d de %d"] = { "%d of %d", "%d de %d" },
  ["Rodadas"] = { "Rounds", "Rondas" },
  ["5 min"] = { "5 min", "5 min" },
  ["melhor de %d"] = { "best of %d", "mejor de %d" },
  ["Começar"] = { "Start", "Empezar" },
  ["Conectando"] = { "Connecting", "Conectando" },
  ["B cancela"] = { "B cancel", "B cancelar" },
  ["bot"] = { "bot", "bot" },
  ["host"] = { "host", "host" },
  ["livre"] = { "open", "libre" },
  ["Espere alguém entrar ou adicione bots."] = { "Wait for someone to join or add bots.", "Espera a que alguien entre o añade bots." },
  ["Endereço desta sala"] = { "This room's address", "Dirección de esta sala" },
  ["5 minutos"] = { "5 minutes", "5 minutos" },
  ["Melhor de %d"] = { "Best of %d", "Mejor de %d" },
  ["Esperando o host começar..."] = { "Waiting for the host to start...", "Esperando a que el host empiece..." },
  ["Direcional muda    A escolhe    B fecha a sala"] = { "D-pad change    A select    B close room",
    "Cruceta cambiar    A elegir    B cerrar la sala" },
  ["B sai da sala"] = { "B leave room", "B salir de la sala" },
  -- match
  ["%s se explodiu"] = { "%s blew themselves up", "%s explotó con su propia bomba" },
  ["A parede pegou %s"] = { "The wall got %s", "El muro atrapó a %s" },
  ["%s saiu da arena"] = { "%s left the arena", "%s salió de la arena" },
  ["%s explodiu %s"] = { "%s blew up %s", "%s hizo explotar a %s" },
  ["Continuar"] = { "Resume", "Continuar" },
  ["Fechar a sala"] = { "Close room", "Cerrar la sala" },
  ["Sair da sala"] = { "Leave room", "Salir de la sala" },
  ["Carregando..."] = { "Loading...", "Cargando..." },
  ["%s é o campeão!"] = { "%s is the champion!", "¡%s gana la partida!" },
  ["%s venceu!"] = { "%s wins!", "¡%s gana!" },
  ["Empate!"] = { "Draw!", "¡Empate!" },
  ["mortes"] = { "deaths", "muertes" },
  ["vitórias"] = { "wins", "victorias" },
  ["abates"] = { "kills", "bajas" },
  ["A volta para a sala"] = { "A back to the room", "A volver a la sala" },
  ["Voltando para a sala..."] = { "Going back to the room...", "Volviendo a la sala..." },
  ["Próxima rodada em instantes..."] = { "Next round coming up...", "La próxima ronda empieza enseguida..." },
  ["FECHANDO!"] = { "CLOSING!", "¡SE CIERRA!" },
  ["Abates %d   Líder %d"] = { "Kills %d   Leader %d", "Bajas %d   Líder %d" },
  ["Rodada %d   Vivos %d"] = { "Round %d   Alive %d", "Ronda %d   Vivos %d" },
  ["VAI!"] = { "GO!", "¡YA!" },
  ["A arena está fechando!"] = { "The arena is closing!", "¡La arena se está cerrando!" },
  ["Você entra na próxima rodada"] = { "You join in the next round", "Entras en la próxima ronda" },
  ["Voltando em %d"] = { "Back in %d", "Vuelves en %d" },
  ["Assistindo %s    A troca"] = { "Watching %s    A switch", "Mirando a %s    A cambiar" },
  -- network
  ["Não foi possível abrir a rede"] = { "Could not open the network", "No se pudo abrir la red" },
  ["Endereço inválido"] = { "Invalid address", "Dirección no válida" },
  ["Entrada recusada"] = { "Could not join", "Entrada rechazada" },
  ["A sala foi encerrada"] = { "The room was closed", "La sala se cerró" },
  ["Não foi possível conectar"] = { "Could not connect", "No se pudo conectar" },
  ["A sala não respondeu"] = { "The room did not answer", "La sala no respondió" },
  ["Versão diferente do jogo. Atualize os aparelhos."] = { "Different game version. Update the devices.",
    "Versión diferente del juego. Actualiza las consolas." },
  ["Sala cheia"] = { "The room is full", "Sala llena" },
  ["Partida cheia. Tente quando ela acabar."] = { "The match is full. Try again when it ends.", "Partida llena. Inténtalo cuando termine." },
  -- bots
  ["Faísca"] = { "Spark", "Chispa" }, ["Pavio"] = { "Wick", "Mecha" }, ["Tição"] = { "Cinder", "Tizón" },
  ["Brasa"] = { "Ember", "Brasa" }, ["Trovão"] = { "Thunder", "Trueno" }, ["Estopim"] = { "Fuse", "Detonador" },
  ["Cinza"] = { "Ash", "Ceniza" }, ["Rojão"] = { "Rocket", "Cohete" },
}

local COLUMN = { en = 1, es = 2 }
setmetatable(Lang, { __call = function(_, s)
  local t = Lang.text[s]
  return t and t[COLUMN[Lang.current]] or s
end })

function Lang.set(code)
  if Lang.names[code] then Lang.current = code end
end
-- Language name or locale ("Portuguese (BR)", "es_ES.UTF-8") -> code
function Lang.detect(s)
  s = (s or ""):lower()
  if s == "" or s == "c" or s:match("^c%.") or s == "posix" or s:match("^pt") or s:match("portug") or s:match("brazil") then return "pt" end
  if s:match("^es") or s:match("spanish") or s:match("castil") then return "es" end
  return "en"
end
function Lang.step(d)
  for k, c in ipairs(Lang.list) do
    if c == Lang.current then return Lang.list[(k - 1 + d) % #Lang.list + 1] end
  end
end
-- Rooms and bots are named by the host, in Portuguese.
function Lang.room(name)
  local who = name:match("^Sala de (.+)$")
  return who and Lang "Sala de %s":format(who) or name
end
function Lang.who(slot) return slot.bot and Lang(slot.name) or slot.name end
return Lang
