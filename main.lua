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

-- Frame times wobble around 1/60 s. Fed straight to the 60 Hz simulation that
-- gives frames with zero or two steps, seen as stutter while walking. Treat
-- those frames as exactly one step and pay the difference back when it adds up.
local STEP, debt = 1 / 60, 0
local function steady(dt)
  if math.abs(dt - STEP) > 0.005 then return math.min(dt, 0.1) end
  debt = debt + dt - STEP
  if debt > STEP then debt = debt - STEP; return 2 * STEP end
  if debt < -STEP then debt = debt + STEP; return 0 end
  return STEP
end

function love.update(dt)
  dt = steady(dt)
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
