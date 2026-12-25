-- Rooms found on the network, plus typing the address by hand.
local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local Config = require "src.config"
local P = require "src.net.protocol"
local Client = require "src.net.client"
local Discovery = require "src.net.discovery"
local M = {}
M.__index = M

function M.join(ip, port)
  local c, err = Client.new(ip, port, Config.name)
  if not c then return err end
  Scene.session = c
  Scene.go("lobby")
end

function M.new()
  local self = setmetatable({ t = 0, finder = Discovery.finder(), list = U.list {} }, M)
  self:refresh()
  return self
end
function M:leave() self.finder:close() end

function M:refresh()
  local old = self.list.items[self.list.i]
  local items = {}
  for _, r in ipairs(self.finder:list()) do
    local why = r.version ~= P.VERSION and L "outra versão" or r.phase ~= "lobby" and L "jogando"
    items[#items + 1] = { key = r.key, label = L.room(r.name), off = r.version ~= P.VERSION,
      value = function() return (why and why .. "  " or "") .. r.players .. "/" .. r.max end,
      ok = function()
        if r.version ~= P.VERSION then self.msg = "Essa sala usa outra versão do jogo"
        else self.msg = M.join(r.ip, r.port) end
      end }
  end
  items[#items + 1] = { key = "ip", label = L "Digitar endereço IP", ok = function()
    Scene.go("edit", L "Endereço IP do host", Config.ip, "ip", function(v)
      if not v then return Scene.go("rooms") end
      Config.ip = v; Config.save()
      local err = M.join((v:gsub("%d+", function(d) return tostring(tonumber(d)) end)), P.PORT)
      if err then Scene.go("menu", err) end
    end)
  end }
  self.list.items = items
  -- keep the cursor on the same room when the list changes
  if old then for k, it in ipairs(items) do if it.key == old.key then self.list.i = k end end end
end

function M:update(dt)
  self.t = self.t + dt
  self.finder:update(dt)
  self:refresh()
  if Input.hit.b then return Scene.go("menu") end
  self.list:update()
end
function M:draw()
  U.background(self.t)
  S.text(L "Salas na rede", 0, 34, "l", 640, "center")
  U.panel(50, 92, 540, 330)
  self.list:draw(62, 108, 516)
  if #self.list.items == 1 then
    S.text(L "Procurando salas" .. ("."):rep(math.floor(self.t * 2) % 4), 0, 220, "m", 640, "center", { .8, .84, .95 })
    S.text(L "Os aparelhos precisam estar no mesmo Wi-Fi.", 0, 254, "s", 640, "center", { .7, .74, .85 })
  end
  local msg = self.msg or self.finder.err and L "Busca indisponível: %s":format(self.finder.err)
  if msg then S.text(L(msg), 50, 390, "s", 540, "center", { 1, .55, .45 }) end
  U.hint(L "A entra    B volta")
end
return M
