local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local World = require "src.sim.world"
local Hud = {}
local floor = math.floor

local function clock(ticks)
  local s = math.max(0, math.ceil(ticks / 60))
  return ("%d:%02d"):format(floor(s / 60), s % 60)
end

-- The minimap is a small texture. Painting all of it takes several
-- milliseconds on the handhelds, so after the first time only the tiles that
-- changed are painted (Hud.tile), and uploads are limited to 5 per second.
local mini = {}
local function paint(m, i)
  local t = m.tiles[i]
  local x, y = (i - 1) % m.w, floor((i - 1) / m.w)
  if t == 1 then mini.data:setPixel(x, y, .42, .45, .56, .9)
  elseif t == 2 then mini.data:setPixel(x, y, .50, .36, .22, .8)
  else mini.data:setPixel(x, y, .10, .15, .16, .75) end
end
function Hud.tile(map, i)
  if mini.map == map then paint(map, i); mini.dirty = true end
end

local function minimap(game, w, me)
  local g, m = love.graphics, w.map
  if mini.map ~= m then
    if mini.w ~= m.w or mini.h ~= m.h then
      mini = { w = m.w, h = m.h, data = love.image.newImageData(m.w, m.h) }
    end
    mini.map = m
    for i = 1, m.w * m.h do paint(m, i) end
    if mini.img then mini.img:replacePixels(mini.data)
    else
      mini.img = g.newImage(mini.data)
      mini.img:setFilter("nearest", "nearest")
    end
    mini.dirty, mini.at = false, game.t
  elseif mini.dirty and game.t - mini.at > .2 then
    mini.img:replacePixels(mini.data)
    mini.dirty, mini.at = false, game.t
  end
  local k = 2
  local x0, y0 = 640 - m.w * k - 6, 480 - m.h * k - 6
  -- switch sides when the player walks under the map
  local p = w.players[me]
  if not (p and p.alive) then p = w.players[game.watch] end
  if p then
    local px, py = p.x - game.cx, p.y - game.cy + 32
    if py > y0 - 30 then
      if px > x0 - 30 then game.miniLeft = true elseif px < m.w * k + 40 then game.miniLeft = false end
    end
  end
  if game.miniLeft then x0 = 6 end
  g.setColor(1, 1, 1, .85)
  g.draw(mini.img, x0, y0, 0, k, k)
  g.setColor(1, .6, .15)
  for i in pairs(w.flames) do
    local x, y = m:xy(i)
    S.draw("white", x0 + x * k, y0 + y * k, .125)
  end
  g.setColor(1, 1, 1, .35)
  g.rectangle("line", x0 + game.cx / 32 * k, y0 + game.cy / 32 * k, 20 * k, 14 * k)
  for _, p in pairs(w.players) do
    if p.alive and (p.id ~= me or floor(game.t * 5) % 2 == 0) then
      local c = p.id == me and { 1, 1, 1 } or S.colors[(p.id - 1) % 8 + 1]
      g.setColor(c)
      g.rectangle("fill", x0 + p.x / 32 * k - 2, y0 + p.y / 32 * k - 2, 4, 4)
    end
  end
  g.setColor(1, 1, 1)
end

local function scoreboard(game, w, s)
  local st = s.state
  local dm = st.mode == "dm"
  local rows = {}
  for _, p in ipairs(st.slots) do if p.playing then rows[#rows + 1] = p end end
  local function kills(p) return w.players[p.id] and w.players[p.id].kills or 0 end
  table.sort(rows, function(a, b)
    if not dm and a.wins ~= b.wins then return a.wins > b.wins end
    if kills(a) ~= kills(b) then return kills(a) > kills(b) end
    return a.id < b.id
  end)
  local h = 118 + #rows * 34
  local y = 240 - h / 2 + 10
  U.panel(120, y, 400, h)
  local title = st.winner > 0 and L(st.phase == "match" and "%s é o campeão!" or "%s venceu!"):format(game:name(st.winner)) or L "Empate!"
  local fits = S.fonts.l:getWidth(title) <= 390 -- long names use the smaller font
  S.text(title, 120, y + (fits and 12 or 18), fits and "l" or "m", 400, "center", { 1, .83, .25 })
  S.text(dm and L "mortes" or L "vitórias", 410, y + 54, "s", 96, "right", { .7, .74, .85 })
  S.text(L "abates", 300, y + 54, "s", 100, "right", { .7, .74, .85 })
  for k, p in ipairs(rows) do
    local yy = y + 74 + (k - 1) * 34
    local wp = w.players[p.id]
    S.robot(p.id, 4, p.id == st.winner, 136, yy - 4, 2, game.t)
    S.text(L.who(p), 178, yy, "m", 196, "left", p.id == s.me and { 1, .9, .5 } or nil)
    S.text(tostring(kills(p)), 300, yy, "m", 100, "right")
    S.text(tostring(dm and (wp and wp.deaths or 0) or p.wins), 410, yy, "m", 96, "right")
  end
  S.text(st.phase == "match" and (s.isHost and L "A volta para a sala" or L "Voltando para a sala...") or L "Próxima rodada em instantes...",
    120, y + h - 32, "s", 400, "center", { .8, .84, .95 })
end

function Hud.draw(game, w, s)
  local g = love.graphics
  local me = w.players[s.me]
  g.setColor(.06, .07, .13)
  g.rectangle("fill", 0, 0, 640, 32)
  g.setColor(1, 1, 1)
  local p = me and (me.alive or w.mode == "dm") and me or w.players[game.watch]
  if p and p.bombs then
    for k, v in ipairs { p.bombs, p.range, p.speed } do
      S.draw("item" .. k, 8 + (k - 1) * 62, 4, 1.5)
      S.text(tostring(v), 38 + (k - 1) * 62, 5, "m", 40)
    end
    if p.kick then S.draw("item4", 194, 4, 1.5) end
  end
  local left = (w.mode == "dm" and World.DM_TICKS or World.SHRINK_AT) - math.max(0, w.tick)
  local late = w.mode == "last" and left <= 0
  S.text(late and L "FECHANDO!" or clock(left), 220, 5, "m", 200, "center",
    left < 600 and floor(game.t * 3) % 2 == 0 and { 1, .45, .35 } or nil)
  if w.mode == "dm" then
    local best = -99
    for _, q in pairs(w.players) do if not q.gone then best = math.max(best, q.kills or 0) end end
    S.text(L "Abates %d   Líder %d":format(me and me.kills or 0, best), 400, 8, "s", 232, "right")
  else
    local n = 0
    for _, q in pairs(w.players) do if q.alive then n = n + 1 end end
    S.text(L "Rodada %d   Vivos %d":format(s.state.round, n), 400, 8, "s", 232, "right")
  end
  minimap(game, w, s.me)
  for k, f in ipairs(game.feed) do
    if game.t - f.t < 5 then S.text(f.text, 8, 20 + k * 19, "s", 400) end
  end

  if s.state.phase == "round" or s.state.phase == "match" then return scoreboard(game, w, s) end
  if game.count and game.count > 0 then S.text(tostring(game.count), 0, 190, "xl", 640, "center", { 1, .83, .25 })
  elseif game.goAt and game.t - game.goAt < .8 and w.tick < 120 then S.text(L "VAI!", 0, 190, "xl", 640, "center", { 1, .83, .25 })
  elseif game.hurryAt and game.t - game.hurryAt < 2.5 then
    S.text(L "A arena está fechando!", 0, 200, "l", 640, "center", { 1, .45, .35 })
  end
  if not me then S.text(L "Você entra na próxima rodada", 0, 420, "m", 640, "center", { 1, .8, .5 })
  elseif not me.alive and w.mode == "dm" then
    S.text(L "Voltando em %d":format(math.max(1, math.ceil((me.respawn or 0) / 60))), 0, 300, "l", 640, "center")
  elseif game.watch and w.players[game.watch] then
    S.text(L "Assistindo %s    A troca":format(game:name(game.watch)), 0, 448, "s", 500, "center", { .8, .84, .95 })
  end
end
return Hud
