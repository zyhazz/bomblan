local Input = require "src.ui.input"
local Sprites = require "src.ui.sprites"
local Audio = require "src.ui.audio"
local Config = require "src.config"
local Scene = require "src.scene"
local W, H = 640, 480
local dev = os.getenv("BL_AUTO") and require "src.dev"

function love.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.mouse.setVisible(false)
  if dev then dev.config(Config) else Config.load() end
  Sprites.load()
  Audio.load()
  Scene.go("menu")
  if dev then dev.start() end
end

function love.update(dt)
  dt = math.min(dt, 0.1)
  Input.update()
  if dev then dev.update(dt) end
  -- Select + Start leaves the game from anywhere
  if Input.down.select and Input.down.start then return love.event.quit() end
  Scene.current:update(dt)
  Audio.update()
end

function love.draw()
  local sw, sh = love.graphics.getDimensions()
  local k = math.min(sw / W, sh / H)
  love.graphics.push()
  love.graphics.translate(math.floor((sw - W * k) / 2), math.floor((sh - H * k) / 2))
  love.graphics.scale(k)
  Scene.current:draw()
  love.graphics.pop()
end

function love.keypressed(k) Input.key(k, true) end
function love.keyreleased(k) Input.key(k, false) end
function love.gamepadpressed(_, b) Input.pad(b, true) end
function love.gamepadreleased(_, b) Input.pad(b, false) end
function love.joystickpressed(j, b) Input.raw(j, b, true) end
function love.joystickreleased(j, b) Input.raw(j, b, false) end
function love.quit() Scene.leave() end
