local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Config = require "src.config"
local Server = require "src.net.server"
local Discovery = require "src.net.discovery"
local M = {}
M.__index = M

-- Opens a room and goes to the lobby. Returns an error message on failure.
function M.host(opts)
  opts = opts or {}
  opts.name = Config.name
  local s, err = Server.new(opts)
  if not s then return err end
  Scene.session = s
  Scene.announcer = Discovery.announcer()
  Scene.go("lobby")
end

function M.new(msg)
  Scene.leave()
  local self = setmetatable({ t = 0, msg = msg }, M)
  self.list = U.list {
    { label = L "Criar sala", ok = function() self.msg = M.host() end },
    { label = L "Entrar em uma sala", ok = function() Scene.go("rooms") end },
    { label = L "Opções", ok = function() Scene.go("options") end },
    { label = L "Sair", ok = function() love.event.quit() end },
  }
  return self
end
function M:update(dt)
  self.t = self.t + dt
  self.list:update()
end
function M:draw()
  U.background(self.t)
  S.text("BombLAN", 0, 48, "xl", 640, "center", { 1, .83, .25 })
  for k = 1, 8 do
    S.robot(k, 4, true, 68 + (k - 1) * 64, 138 + math.sin(self.t * 4 + k) * 4, 3.5, self.t + k * .1)
  end
  U.panel(150, 222, 340, 164)
  self.list:draw(162, 238, 316)
  if self.msg then S.text(L(self.msg), 20, 402, "m", 600, "center", { 1, .55, .45 }) end
  U.hint(L "A escolhe    Select+Start sai do jogo")
end
return M
