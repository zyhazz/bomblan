local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local Map = require "src.sim.map"
local Discovery = require "src.net.discovery"
local M = {}
M.__index = M
local MODES = { last = "Último vivo", dm = "Mata-mata" }

function M.new()
  local s = Scene.session
  local self = setmetatable({ t = 0, ip = Discovery.localIp() }, M)
  if s.isHost then
    local function st(k) return s.state[k] end
    self.list = U.list {
      { label = L "Modo", value = function() return L(MODES[st "mode"]) end,
        change = function() s:set("mode", st "mode" == "dm" and "last" or "dm") end },
      { label = L "Mapa", value = function() return L(Map.SIZES[st "size"].name) end,
        change = function() s:set("size", st "size" % #Map.SIZES + 1) end },
      { label = L "Bots", value = function() return L "%d de %d":format(st "bots", s:maxBots()) end,
        change = function(d) s:set("bots", (st "bots" + d) % (s:maxBots() + 1)) end },
      { label = L "Rodadas", off = function() return st "mode" == "dm" end,
        value = function() return st "mode" == "dm" and "5 min" or L "melhor de %d":format(st "rounds") end,
        change = function(d)
          if st "mode" ~= "dm" then s:set("rounds", (st "rounds" - 1 + d * 2) % 8 + 1) end
        end },
      { label = L "Começar", off = function() return not s:canStart() end, ok = function() s:startMatch() end },
    }
    self.list.i = 5
  end
  return self
end

function M:update(dt)
  self.t = self.t + dt
  local s = Scene.session
  if Input.hit.b then return Scene.go("menu") end
  if self.list then self.list:update() end
  s:update(dt)
  if s.error then return Scene.go("menu", s.error) end
  if Scene.announcer then Scene.announcer:update(dt, s:info()) end
  if s.world then return Scene.go("game") end
end

function M:draw()
  U.background(self.t)
  local s = Scene.session
  local st = s.state
  if not st then
    S.text(L "Conectando" .. ("."):rep(math.floor(self.t * 2) % 4), 0, 210, "l", 640, "center")
    return U.hint(L "B cancela")
  end
  S.text(L.room(st.name), 0, 24, "l", 640, "center", { 1, .83, .25 })
  U.panel(24, 80, 286, 346)
  for k = 1, 8 do
    local p, y = nil, 90 + (k - 1) * 41
    for _, q in ipairs(st.slots) do if q.id == k then p = q end end
    if p then
      S.robot(k, 4, true, 36, y, 2, self.t + k * .1)
      S.text(L.who(p), 80, y + 5, "m", 170, "left", p.id == s.me and { 1, .9, .5 } or nil)
      if p.bot then S.text("bot", 230, y + 9, "s", 66, "right", { .7, .74, .85 }) end
      if p.id == 1 then S.text("host", 230, y + 9, "s", 66, "right", { .7, .74, .85 }) end
    else
      S.text(L "livre", 80, y + 7, "s", 170, "left", { .45, .48, .6 })
    end
  end
  U.panel(326, 80, 290, 346)
  if self.list then
    self.list:draw(336, 100, 270, 40)
    if not s:canStart() then
      S.text(L "Espere alguém entrar ou adicione bots.", 340, 316, "s", 262, "center", { 1, .8, .5 })
    end
    S.text(L "Endereço desta sala" .. "\n" .. (self.ip or L "sem rede"), 340, 372, "s", 262, "center", { .75, .8, .92 })
  else
    local dm = st.mode == "dm"
    S.text(("%s\n%s\n\n%s\n%s\n\n%s"):format(L "Modo", L(MODES[st.mode]), L "Mapa", L(Map.SIZES[st.size].name),
      dm and L "5 minutos" or L "Melhor de %d":format(st.rounds)), 340, 110, "m", 262, "center")
    S.text(L "Esperando o host começar...", 340, 380, "s", 262, "center", { 1, .8, .5 })
  end
  U.hint(self.list and L "Direcional muda    A escolhe    B fecha a sala" or L "B sai da sala")
end
return M
