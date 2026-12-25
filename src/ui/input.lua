-- Turns keyboard, gamepad, hat and stick into the same set of buttons.
-- down[b]: held; hit[b]: pressed this frame (with repeat for directions and del).
local Config = require "src.config"
local L = require "src.lang"
local Input = { down = {}, hit = {}, order = {}, last = "-", held = {} }
local pressed, since = {}, {}
local DIRS = { left = 1, right = 2, up = 3, down = 4 }
local REPEAT = { left = true, right = true, up = true, down = true, del = true }

local KEYS = { left = "left", right = "right", up = "up", down = "down", z = "a", space = "a", ["return"] = "a",
  x = "b", backspace = "del", delete = "del", escape = "start", tab = "select", q = "l", e = "r" }
local PAD = { a = "a", b = "b", x = "del", y = "del", dpleft = "left", dpright = "right", dpup = "up", dpdown = "down", start = "start", back = "select",
  leftshoulder = "l", rightshoulder = "r" }

local function set(src, b, on)
  Input.held[src .. b] = on and b or nil
  if on then pressed[b] = true end
end
function Input.key(k, on)
  if KEYS[k] then set("k" .. k, KEYS[k], on) end
end
function Input.pad(b, on)
  if on then Input.last = "gamepad: " .. b end
  -- muOS maps A and B by the label printed on the button ("retro" layout).
  local x = PAD[b]
  if Config.swap and (x == "a" or x == "b") then x = x == "a" and "b" or "a" end
  if x then set("p" .. b, x, on) end
end
function Input.raw(j, b, on)
  if j:isGamepad() then return end
  if on then Input.last = L "botão %d":format(b) end
  -- button numbers of "muOS-Keys", in case SDL has no mapping for it
  local x = ({ [4] = "a", [5] = "b", [6] = "del", [7] = "del", [8] = "l", [9] = "r", [10] = "select", [11] = "start" })[b]
  if Config.swap and (x == "a" or x == "b") then x = x == "a" and "b" or "a" end
  if x then set("j" .. b, x, on) end
end

local axis
local function stick()
  local dir = {}
  for _, j in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
    local x, y = 0, 0
    if j:isGamepad() then x, y = j:getGamepadAxis("leftx"), j:getGamepadAxis("lefty")
    else
      if j:getAxisCount() >= 2 then x, y = j:getAxis(1), j:getAxis(2) end
      if j:getHatCount() > 0 then
        local h = j:getHat(1)
        if h:find("l") then x = -1 elseif h:find("r") then x = 1 end
        if h:find("u") then y = -1 elseif h:find("d") then y = 1 end
      end
    end
    local ax, ay = math.abs(x), math.abs(y)
    if math.max(ax, ay) > 0.45 then
      -- some slack before switching axis, so that diagonals do not flicker
      if axis == "x" and ay > ax * 1.3 then axis = "y"
      elseif axis == "y" and ax > ay * 1.3 then axis = "x"
      elseif not axis then axis = ax > ay and "x" or "y" end
      if axis == "x" and ax > 0.3 then dir[x < 0 and "left" or "right"] = true end
      if axis == "y" and ay > 0.3 then dir[y < 0 and "up" or "down"] = true end
    else
      axis = nil
    end
  end
  for d in pairs(DIRS) do Input.held["s" .. d] = dir[d] and d or nil end
end

function Input.update()
  stick()
  local now, t = {}, love.timer.getTime()
  for _, b in pairs(Input.held) do now[b] = true end
  Input.hit = pressed
  pressed = {}
  for b in pairs(now) do
    if not Input.down[b] then
      since[b] = t + 0.35
      Input.hit[b] = true
      if DIRS[b] then table.insert(Input.order, 1, b) end
    elseif REPEAT[b] and t > since[b] then
      since[b] = t + 0.09
      Input.hit[b] = true
    end
  end
  for k = #Input.order, 1, -1 do if not now[Input.order[k]] then table.remove(Input.order, k) end end
  Input.down = now
end

-- The two most recent directions, newest first.
function Input.dirs() return DIRS[Input.order[1]] or 0, DIRS[Input.order[2]] or 0 end

return Input
