-- Shared pieces of the menu screens.
local S = require "src.ui.sprites"
local Input = require "src.ui.input"
local Audio = require "src.ui.audio"
local U = {}

function U.background(t)
  local g = love.graphics
  g.setColor(.42, .44, .62)
  local off = (t * 12) % 64
  for y = -1, 8 do
    for x = -1, 10 do
      S.draw((x + y) % 2 == 0 and "floor1" or "floor2", x * 64 + off, y * 64 + off, 4)
    end
  end
  g.setColor(1, 1, 1)
end

function U.panel(x, y, w, h)
  local g = love.graphics
  g.setColor(.06, .07, .13, .86)
  g.rectangle("fill", x, y, w, h, 8)
  g.setColor(.45, .5, .72)
  g.rectangle("line", x + .5, y + .5, w - 1, h - 1, 8)
  g.setColor(1, 1, 1)
end

function U.hint(str) S.text(str, 0, 452, "s", 640, "center", { .8, .84, .95 }) end

-- items: { label=, value=fn|nil, ok=fn|nil, change=fn(dir)|nil, off=bool|fn }
local List = {}
List.__index = List
function U.list(items) return setmetatable({ items = items, i = 1 }, List) end
function List:update()
  local n = #self.items
  if n == 0 then return end
  self.i = math.min(self.i, n)
  if Input.hit.up then self.i = (self.i - 2) % n + 1; Audio.play("move") end
  if Input.hit.down then self.i = self.i % n + 1; Audio.play("move") end
  local it = self.items[self.i]
  if it.change then
    if Input.hit.left then it.change(-1); Audio.play("move") end
    if Input.hit.right then it.change(1); Audio.play("move") end
  end
  if Input.hit.a then
    if it.ok then Audio.play("ok"); it.ok() elseif it.change then it.change(1); Audio.play("move") end
  end
end
function List:draw(x, y, w, step)
  step = step or 36
  for k, it in ipairs(self.items) do
    local sel = k == self.i
    local yy = y + (k - 1) * step
    if sel then
      love.graphics.setColor(.25, .42, .85, .75)
      love.graphics.rectangle("fill", x, yy - 4, w, step - 4, 5)
    end
    local off = it.off
    if type(off) == "function" then off = off() end
    local c = off and { .55, .57, .65 } or { 1, 1, 1 }
    local v = it.value and it.value()
    S.text(it.label, x + 14, yy, "m", w - 28, v and "left" or "center", c)
    if v then S.text((sel and it.change) and "< " .. v .. " >" or v, x + 14, yy, "m", w - 28, "right", c) end
  end
end

return U
