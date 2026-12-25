-- Arcade-style text entry with the d-pad. kind: "name" or "ip".
local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local M = {}
M.__index = M
local LETTERS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_."
local LEN = 10

function M.new(title, value, kind, done)
  local self = setmetatable({ title = title, kind = kind, done = done, t = 0, i = 1, ch = {} }, M)
  if kind == "name" then value = (value:upper():gsub("[^%w%-_%. ]", "") .. (" "):rep(LEN)):sub(1, LEN) end
  for c in value:gmatch(".") do self.ch[#self.ch + 1] = c end
  return self
end
-- Removes the letter under the cursor and closes the gap; past the end of the
-- text it removes the last letter, like backspace.
function M:erase()
  local last = #table.concat(self.ch):match("^(.-) *$")
  if last == 0 then self.i = 1; return end
  self.i = math.min(self.i, last)
  table.remove(self.ch, self.i)
  self.ch[#self.ch + 1] = " "
end
function M:update(dt)
  self.t = self.t + dt
  local n = #self.ch
  local set = self.kind == "ip" and "0123456789" or LETTERS
  local function go(d)
    repeat self.i = (self.i - 1 + d) % n + 1 until self.kind ~= "ip" or self.ch[self.i] ~= "."
  end
  if Input.hit.left then go(-1) end
  if Input.hit.right then go(1) end
  local d = (Input.hit.up and 1 or 0) - (Input.hit.down and 1 or 0)
  if d ~= 0 then
    local p = (set:find(self.ch[self.i], 1, true) or 1) - 1
    p = (p + d) % #set + 1
    self.ch[self.i] = set:sub(p, p)
  end
  if Input.hit.del and self.kind == "name" then self:erase(); self.msg = nil end
  if Input.hit.b then return self.done(nil) end
  if Input.hit.a or Input.hit.start then
    local v = table.concat(self.ch)
    if self.kind == "ip" then
      for q in v:gmatch("%d+") do if tonumber(q) > 255 then self.msg = L "Cada parte vai até 255"; return end end
    else
      v = v:match("^%s*(.-)%s*$")
      if v == "" then self.msg = L "Escreva um nome"; return end
    end
    self.done(v)
  end
end
function M:draw()
  U.background(self.t)
  S.text(self.title, 0, 90, "l", 640, "center")
  U.panel(30, 170, 580, 130)
  local n = #self.ch
  local w = math.min(48, 560 / n)
  local x0 = 320 - w * n / 2
  for k, c in ipairs(self.ch) do
    local x = x0 + (k - 1) * w
    if k == self.i then
      love.graphics.setColor(.25, .42, .85)
      love.graphics.rectangle("fill", x + 1, 208, w - 2, 48, 4)
      S.text("+", x, 180, "m", w, "center")
      S.text("-", x, 262, "m", w, "center")
    end
    S.text(c == " " and "_" or c, x, 214, "l", w, "center")
  end
  if self.msg then S.text(self.msg, 0, 330, "m", 640, "center", { 1, .55, .45 }) end
  U.hint(self.kind == "name" and L "Direcional escolhe    X apaga    A confirma    B cancela"
    or L "Direcional escolhe    A confirma    B cancela")
end
return M
