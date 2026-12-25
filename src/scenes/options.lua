local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local Config = require "src.config"
local Discovery = require "src.net.discovery"
local M = {}
M.__index = M

function M.new()
  local self = setmetatable({ t = 0, ip = Discovery.localIp() }, M)
  self:build()
  return self
end
function M:build()
  local function toggle(k) return function() Config[k] = not Config[k]; Config.save() end end
  local function yes(k) return function() return Config[k] and L "sim" or L "não" end end
  self.list = U.list {
    { label = L "Nome", value = function() return Config.name end, ok = function()
      Scene.go("edit", L "Seu nome", Config.name, "name", function(v)
        if v then Config.name = v; Config.save() end
        Scene.go("options")
      end)
    end },
    { label = L "Idioma", value = function() return L.names[L.current] end, change = function(d)
      Config.setLang(L.step(d)); Config.save()
      local at = self.list.i
      self:build()
      self.list.i = at
    end },
    { label = L "Efeitos sonoros", value = yes "sound", change = toggle "sound" },
    { label = L "Música", value = yes "music", change = toggle "music" },
    { label = L "Trocar A e B", value = yes "swap", change = toggle "swap" },
    { label = L "Voltar", ok = function() Scene.go("menu") end },
  }
end
function M:update(dt)
  self.t = self.t + dt
  if Input.hit.b then return Scene.go("menu") end
  self.list:update()
end
function M:draw()
  U.background(self.t)
  S.text(L "Opções", 0, 34, "l", 640, "center")
  U.panel(90, 92, 460, 228)
  self.list:draw(102, 108, 436)
  -- quick check of the handheld: buttons, screen, network
  U.panel(90, 330, 460, 110)
  local held = {}
  for b in pairs(Input.down) do held[#held + 1] = b end
  table.sort(held)
  local w, h = love.graphics.getDimensions()
  local j = love.joystick.getJoysticks()[1]
  S.text(L "Botões: %s   (%s)\nControle: %s\nTela: %dx%d   %d FPS   %s\nIP: %s":format(
    #held > 0 and table.concat(held, " ") or "-", Input.last,
    j and (j:getName() .. (j:isGamepad() and "" or L " (sem mapa)")) or L "nenhum", w, h, love.timer.getFPS(),
    (select(4, love.graphics.getRendererInfo())), self.ip or L "sem rede"), 106, 340, "s", 430)
  U.hint(L "A muda    B volta")
end
return M
