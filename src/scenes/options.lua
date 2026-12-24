local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local Config = require "src.config"
local Discovery = require "src.net.discovery"
local M = {}
M.__index = M

function M.new()
  local self = setmetatable({ t = 0, ip = Discovery.localIp() }, M)
  local function toggle(k) return function() Config[k] = not Config[k]; Config.save() end end
  local function yes(k) return function() return Config[k] and "sim" or "não" end end
  self.list = U.list {
    { label = "Nome", value = function() return Config.name end, ok = function()
      Scene.go("edit", "Seu nome", Config.name, "name", function(v)
        if v then Config.name = v; Config.save() end
        Scene.go("options")
      end)
    end },
    { label = "Efeitos sonoros", value = yes "sound", change = toggle "sound" },
    { label = "Música", value = yes "music", change = toggle "music" },
    { label = "Trocar A e B", value = yes "swap", change = toggle "swap" },
    { label = "Voltar", ok = function() Scene.go("menu") end },
  }
  return self
end
function M:update(dt)
  self.t = self.t + dt
  if Input.hit.b then return Scene.go("menu") end
  self.list:update()
end
function M:draw()
  U.background(self.t)
  S.text("Opções", 0, 34, "l", 640, "center")
  U.panel(90, 92, 460, 200)
  self.list:draw(102, 108, 436)
  -- quick check of the handheld: buttons, screen, network
  U.panel(90, 306, 460, 132)
  local held = {}
  for b in pairs(Input.down) do held[#held + 1] = b end
  table.sort(held)
  local w, h = love.graphics.getDimensions()
  local j = love.joystick.getJoysticks()[1]
  S.text(("Botões: %s   (%s)\nControle: %s\nTela: %dx%d   %d FPS   %s\nIP: %s"):format(
    #held > 0 and table.concat(held, " ") or "-", Input.last,
    j and (j:getName() .. (j:isGamepad() and "" or " (sem mapa)")) or "nenhum", w, h, love.timer.getFPS(),
    (select(4, love.graphics.getRendererInfo())), self.ip or "sem rede"), 106, 318, "s", 430)
  U.hint("A muda    B volta")
end
return M
