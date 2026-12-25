local S = require "src.ui.sprites"
local U = require "src.ui.widgets"
local L = require "src.lang"
local Scene = require "src.scene"
local Input = require "src.ui.input"
local Audio = require "src.ui.audio"
local Hud = require "src.ui.hud"
local Move = require "src.sim.move"
local World = require "src.sim.world"
local M = {}
M.__index = M
local T, TOP = 32, 32
local VW, VH = 640, 480 - TOP
local floor = math.floor

function M.new() return setmetatable({ t = 0, cx = nil, parts = {}, shake = 0, feed = {} }, M) end

function M:target(w)
  local s = Scene.session
  local me = w.players[s.me]
  if me and me.alive then self.watch = nil; return me end
  if me and not me.gone and w.mode == "dm" then return me end
  -- dead or late: follow someone who is alive; L/R or A changes who
  local ids = {}
  for id = 1, 8 do if w.players[id] and w.players[id].alive then ids[#ids + 1] = id end end
  if #ids == 0 then return me or w.players[next(w.players)] end
  local at
  for k, id in ipairs(ids) do if id == self.watch then at = k end end
  if not at then
    -- stay a moment where the player died before moving away
    if me and self.t - (self.diedAt or -9) < 1.5 then return me end
    at = 1
  end
  if Input.hit.r or Input.hit.a then at = at % #ids + 1 elseif Input.hit.l then at = (at - 2) % #ids + 1 end
  self.watch = ids[at]
  return w.players[self.watch]
end

function M:name(id)
  for _, p in ipairs(Scene.session.state.slots) do if p.id == id then return L.who(p) end end
  return "?"
end

function M:effects(w)
  local s = Scene.session
  local list = s.events
  s.events = {}
  local cx, cy = (self.cx or 0) + VW / 2, (self.cy or 0) + VH / 2
  local function vol(i)
    local x, y = w.map:center(i)
    return math.max(0, 1 - math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / 620)
  end
  local function burst(x, y, n, c, sp)
    if #self.parts > 220 then return end
    for _ = 1, n do
      local a, v = love.math.random() * 6.28, love.math.random() * sp
      self.parts[#self.parts + 1] = { x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v - 40, l = .6, c = c }
    end
  end
  for _, e in ipairs(list) do
    if e.t == "tile" then
      Hud.tile(w.map, e.i)
      local x, y = w.map:xy(e.i)
      if self.bx and x >= self.bx and x <= self.bx + 20 and y >= self.by and y <= self.by + 15 then self.mapDirty = true end
    end
    if e.t == "start" then
      self.cx, self.watch, self.parts, self.feed, self.hurryAt = nil, nil, {}, {}, nil
      self.miniLeft = false
      self.count = nil
    elseif e.t == "bomb" then Audio.play("place", vol(e.i))
    elseif e.t == "boom" then
      local v = vol(e.i)
      Audio.play("boom", v)
      self.shake = math.max(self.shake, v * v * 5)
    elseif e.t == "tile" and e.v == 0 then
      if vol(e.i) > .2 then local x, y = w.map:center(e.i); burst(x, y, 6, { .78, .55, .3 }, 110) end
    elseif e.t == "tile" and e.v == 1 then
      if vol(e.i) > .4 then Audio.play("kick", vol(e.i) * .5) end
    elseif e.t == "pick" and e.id == s.me then Audio.play("pick")
    elseif e.t == "spawn" and e.id == s.me then Audio.play("spawn")
    elseif e.t == "kick" then Audio.play("kick", .5)
    elseif e.t == "die" then
      local p = w.players[e.id]
      if p then burst(p.x, p.y, 22, S.colors[(e.id - 1) % 8 + 1], 190) end
      if e.id == s.me then self.diedAt = self.t; Audio.play("die") else Audio.play("die", .35) end
      local text = e.killer == e.id and L "%s se explodiu":format(self:name(e.id))
        or e.killer == 0 and p and w.map.tiles[w.map:at(p.x, p.y)] == 1 and L "A parede pegou %s":format(self:name(e.id))
        or e.killer == 0 and L "%s saiu da arena":format(self:name(e.id))
        or L "%s explodiu %s":format(self:name(e.killer), self:name(e.id))
      table.insert(self.feed, 1, { text = text, t = self.t })
      self.feed[5] = nil
    elseif e.t == "hurry" then Audio.play("hurry"); self.hurryAt = self.t
    elseif e.t == "over" then Audio.play("win") end
  end
end

function M:update(dt)
  self.t = self.t + dt
  local s = Scene.session
  if Input.hit.start then self.menu = not self.menu and U.list {
    { label = L "Continuar", ok = function() self.menu = nil end },
    { label = s.isHost and L "Fechar a sala" or L "Sair da sala", ok = function() self.quit = true end },
  } or nil end
  local ph = s.state.phase
  if self.menu then
    if Input.hit.b then self.menu = nil else self.menu:update() end
    if self.quit then return Scene.go("menu") end
    s:press(0)
  else
    local d1, d2 = Input.dirs()
    local w = s:view()
    local me = w and w.players[s.me]
    s:press(Move.pack(d1, d2, Input.hit.a and me and me.alive))
    if ph == "match" and s.isHost and Input.hit.a then s:advance() end
  end
  s:update(dt)
  if s.error then return Scene.go("menu", s.error) end
  if Scene.announcer then Scene.announcer:update(dt, s:info()) end
  if not s.world then return Scene.go("lobby") end
  local w = s:view()
  if not w then return end
  self:effects(w)

  local n = w.tick < 0 and math.ceil(-w.tick / 60) or 0
  if n ~= self.count then
    if self.count and n < self.count then Audio.play(n == 0 and "go" or "beep") end
    self.count = n
    if n == 0 then self.goAt = self.t end
  end

  local p = self:target(w)
  if p then
    local tx = math.max(0, math.min(w.map.w * T - VW, p.x - VW / 2))
    local ty = math.max(0, math.min(w.map.h * T - VH, p.y - VH / 2))
    if not self.cx then self.cx, self.cy = tx, ty end
    local k = 1 - math.exp(-dt * ((p.id == s.me and p.alive) and 14 or 6))
    self.cx, self.cy = self.cx + (tx - self.cx) * k, self.cy + (ty - self.cy) * k
  end
  self.shake = math.max(0, self.shake - dt * 14)
  for k = #self.parts, 1, -1 do
    local q = self.parts[k]
    q.l = q.l - dt
    q.x, q.y, q.vy = q.x + q.vx * dt, q.y + q.vy * dt, q.vy + 320 * dt
    if q.l <= 0 then self.parts[k] = self.parts[#self.parts]; self.parts[#self.parts] = nil end
  end
end

function M:draw()
  local g = love.graphics
  local s = Scene.session
  local w = s and s:view()
  if not w or not self.cx then
    U.background(self.t)
    return S.text(L "Carregando...", 0, 210, "l", 640, "center")
  end
  local map, tiles = w.map, w.map.tiles
  local ox = floor(self.cx + (love.math.random() - .5) * self.shake + .5)
  local oy = floor(self.cy + (love.math.random() - .5) * self.shake + .5)
  g.push()
  g.translate(-ox, TOP - oy)
  local x0, x1 = math.max(0, floor(ox / T)), math.min(map.w - 1, floor((ox + VW) / T))
  local y0, y1 = math.max(0, floor(oy / T)), math.min(map.h - 1, floor((oy + VH) / T))
  local blink = floor(self.t * 6)
  -- The ground is one batch, rebuilt only when the view crosses a tile border
  -- or a tile changes.
  local b = self.batch
  if not b then b = g.newSpriteBatch(S.image, 21 * 16, "dynamic"); self.batch = b end
  if self.mapDirty or self.bx ~= x0 or self.by ~= y0 or self.bmap ~= map then
    self.mapDirty, self.bx, self.by, self.bmap = false, x0, y0, map
    b:clear()
    for y = y0, math.min(map.h - 1, y0 + 15) do
      for x = x0, math.min(map.w - 1, x0 + 20) do
        local t = tiles[y * map.w + x + 1]
        b:add(S.quads[t == 1 and "wall" or t == 2 and "crate" or (x + y) % 2 == 0 and "floor1" or "floor2"],
          x * T, y * T, 0, 2, 2)
      end
    end
  end
  g.draw(b)
  for i, it in pairs(w.items) do
    local x, y = map:xy(i)
    if x >= x0 and x <= x1 and y >= y0 and y <= y1 then
      S.draw("item" .. it, x * T, y * T + (blink % 4 == 0 and 1 or 0))
    end
  end
  for _, b in pairs(w.bombs) do
    S.draw("shadow", b.x - 16, b.y - 16)
    local fast = b.fuse < 40 and 14 or 6
    S.draw("bomb" .. ({ 1, 2, 3, 2 })[floor(self.t * fast) % 4 + 1], b.x - 16, b.y - 18)
  end
  for i, f in pairs(w.flames) do
    local x, y = map:xy(i)
    if x >= x0 and x <= x1 and y >= y0 and y <= y1 then
      S.draw("flame" .. f.kind .. (f.ttl > 18 and 1 or f.ttl > 8 and 2 or 3), x * T, y * T)
    end
  end
  local order = {}
  for _, p in pairs(w.players) do if p.alive then order[#order + 1] = p end end
  table.sort(order, function(a, b) return a.y == b.y and a.id < b.id or a.y < b.y end)
  for _, p in ipairs(order) do
    if p.shield <= 0 or blink % 2 == 0 then
      local x, y = floor(p.x + .5), floor(p.y + .5)
      S.draw("shadow", x - 16, y - 16)
      S.robot(p.id, p.dir, p.moving, x - 20, y - 28, 2.5, self.t)
    end
  end
  for _, q in ipairs(self.parts) do
    g.setColor(q.c[1], q.c[2], q.c[3], math.min(1, q.l * 3))
    S.draw("white", q.x - 2, q.y - 2, .25)
  end
  g.setColor(1, 1, 1)
  for _, p in ipairs(order) do
    if p.id ~= s.me then S.text(self:name(p.id), floor(p.x) - 60, floor(p.y) - 46, "s", 120, "center") end
  end
  g.pop()
  Hud.draw(self, w, s)
  if self.menu then
    U.panel(180, 180, 280, 110)
    self.menu:draw(192, 202, 256)
  end
end
return M
