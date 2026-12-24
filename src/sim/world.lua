-- Host-side simulation. Pure Lua, fixed 60 Hz. Every visible change is also
-- pushed to self.events, which feeds the network and the sound effects.
local Map = require "src.sim.map"
local Rng = require "src.sim.rng"
local Move = require "src.sim.move"
local T = Map.T

local World = {}
World.__index = World

World.FUSE = 150
World.FLAME = 30
World.COUNTDOWN = 180
World.SHRINK_AT = 120 * 60
World.RING_TICKS = 6 * 60
World.DM_TICKS = 5 * 60 * 60
World.RESPAWN = 180
World.SHIELD = 120
World.ITEM_BOMB, World.ITEM_RANGE, World.ITEM_SPEED, World.ITEM_KICK = 1, 2, 3, 4
World.MAX_BOMBS, World.MAX_RANGE, World.MAX_SPEED = 8, 10, 6

-- opts: w, h, seed, mode ("last" | "dm"), players = { ids... }, density
function World.new(opts)
  local rng = Rng.new(opts.seed)
  local map = opts.map or Map.generate(opts.w, opts.h, rng, opts.density)
  local w = setmetatable({
    rng = rng, map = map, mode = opts.mode or "last",
    tick = -(opts.countdown or World.COUNTDOWN),
    players = {}, bombs = {}, bombGrid = {}, flames = {}, items = {},
    events = {}, nextBomb = 1, over = false, winner = 0,
    shrinkPos = 0, shrinkAcc = 0,
  }, World)
  w.order, w.ring = map:spiral()
  local spawns = map:spawns()
  -- shuffle so the same slot does not always get the same corner
  if not opts.fixedSpawns then
    for i = #spawns, 2, -1 do
      local j = rng:int(1, i)
      spawns[i], spawns[j] = spawns[j], spawns[i]
    end
  end
  w.starters = #opts.players
  for n, id in ipairs(opts.players) do
    local x, y = map:center(spawns[n])
    w.players[id] = {
      id = id, x = x, y = y, dir = Move.DOWN, moving = false, alive = true,
      bombs = 1, range = 2, speed = 0, kick = false, active = 0,
      shield = 0, respawn = 0, kills = 0, deaths = 0,
    }
  end
  return w
end

function World:emit(e) self.events[#self.events + 1] = e end

function World:setTile(i, v)
  if self.map.tiles[i] ~= v then
    self.map.tiles[i] = v
    self:emit { t = "tile", i = i, v = v }
  end
end

function World:setItem(i, v)
  if (self.items[i] or 0) ~= v then
    self.items[i] = v > 0 and v or nil
    self:emit { t = "item", i = i, v = v }
  end
end

function World:tileOf(p) return self.map:at(p.x, p.y) end

function World:placeBomb(p)
  local i = self:tileOf(p)
  if p.active >= p.bombs or self.bombGrid[i] or self.map.tiles[i] ~= 0 then return false end
  local id = self.nextBomb
  self.nextBomb = id % 60000 + 1
  local x, y = self.map:center(i)
  local b = { id = id, x = x, y = y, i = i, dir = 0, fuse = World.FUSE, range = p.range, owner = p.id }
  self.bombs[id] = b
  self.bombGrid[i] = b
  p.active = p.active + 1
  self:emit { t = "bomb", id = id, i = i, range = b.range, owner = p.id, fuse = b.fuse }
  return true
end

function World:removeBomb(b)
  self.bombs[b.id] = nil
  if self.bombGrid[b.i] == b then self.bombGrid[b.i] = nil end
  local o = self.players[b.owner]
  if o then o.active = math.max(0, o.active - 1) end
end

function World:playerOn(i)
  for _, p in pairs(self.players) do
    if p.alive and self:tileOf(p) == i then return p end
  end
end

function World:slide(b)
  local cx, cy = self.map:center(b.i)
  if b.x == cx and b.y == cy then
    local n = b.i + Move.DX[b.dir] + Move.DY[b.dir] * self.map.w
    if self.map.tiles[n] ~= 0 or self.bombGrid[n] or self:playerOn(n) then
      b.dir = 0
      return
    end
  end
  b.slid = true
  b.x = b.x + Move.DX[b.dir] * 4
  b.y = b.y + Move.DY[b.dir] * 4
  local n = self.map:at(b.x, b.y)
  if n ~= b.i then
    if self.map.tiles[n] ~= 0 or self.bombGrid[n] then
      b.x, b.y, b.dir = cx, cy, 0
    else
      self.bombGrid[b.i] = nil
      b.i = n
      self.bombGrid[n] = b
    end
  end
end

-- Visits every tile a blast from `i` reaches. fn(index, kind, tileType)
-- kind: 1 centre, 2 horizontal, 3 vertical, 4..7 tips (left right up down)
function World:blast(i, range, fn)
  local tiles, w = self.map.tiles, self.map.w
  fn(i, 1, 0)
  for d = 1, 4 do
    local step = Move.DX[d] + Move.DY[d] * w
    local c = i
    for r = 1, range do
      c = c + step
      local t = tiles[c]
      if t == Map.WALL then break end
      local tip = r == range or t == Map.CRATE or tiles[c + step] == Map.WALL
      fn(c, tip and d + 3 or (d <= 2 and 2 or 3), t)
      if t == Map.CRATE or self.items[c] or self.bombGrid[c] then break end
    end
  end
end

function World:explode(first)
  local queue, queued, crates, removed = { first }, { [first.id] = true }, {}, {}
  local n = 1
  while queue[n] do
    local b = queue[n]
    n = n + 1
    local cells = {}
    self:blast(b.i, b.range, function(c, kind, tile)
      cells[#cells + 1] = c
      cells[#cells + 1] = kind
      self.flames[c] = { ttl = World.FLAME, kind = kind, owner = b.owner }
      if tile == Map.CRATE then crates[c] = true end
      if self.items[c] then removed[c] = true end
      local o = self.bombGrid[c]
      if o and not queued[o.id] then
        queued[o.id] = true
        queue[#queue + 1] = o
      end
    end)
    self:emit { t = "boom", id = b.id, owner = b.owner, i = b.i, cells = cells }
  end
  for _, b in ipairs(queue) do self:removeBomb(b) end
  for c in pairs(removed) do self:setItem(c, 0) end
  for c in pairs(crates) do
    self:setTile(c, Map.FLOOR)
    local r = self.rng:float()
    if r < 0.34 then
      local k = self.rng:float()
      self:setItem(c, k < 0.36 and 1 or k < 0.70 and 2 or k < 0.92 and 3 or 4)
    end
  end
end

function World:kill(p, killer)
  p.alive, p.moving = false, false
  p.deaths = p.deaths + 1
  p.respawn = World.RESPAWN
  local k = self.players[killer]
  if killer == p.id then
    p.kills = p.kills - 1
  elseif k then
    k.kills = k.kills + 1
  end
  self:emit { t = "die", id = p.id, killer = killer }
end

function World:pickup(p, i)
  local v = self.items[i]
  if v == 1 then p.bombs = math.min(World.MAX_BOMBS, p.bombs + 1)
  elseif v == 2 then p.range = math.min(World.MAX_RANGE, p.range + 1)
  elseif v == 3 then p.speed = math.min(World.MAX_SPEED, p.speed + 1)
  elseif v == 4 then p.kick = true end
  self:setItem(i, 0)
  self:emit { t = "pick", id = p.id, v = v }
end

function World:respawn(p)
  local danger = self:danger()
  local best, bestScore
  for _ = 1, 40 do
    local x = self.rng:int(0, (self.map.w - 3) / 2) * 2 + 1
    local y = self.rng:int(0, (self.map.h - 3) / 2) * 2 + 1
    local i = self.map:idx(x, y)
    if self.map.tiles[i] ~= Map.WALL and not danger[i] and not self.bombGrid[i] then
      local near = 14
      for _, o in pairs(self.players) do
        if o.alive then
          near = math.min(near, (math.abs(o.x - (x + .5) * T) + math.abs(o.y - (y + .5) * T)) / T)
        end
      end
      if not best or near > bestScore then best, bestScore = i, near end
    end
  end
  if not best then return end -- try again next tick
  for _, c in ipairs(self.map:clearing(best)) do
    if self.map.tiles[c] == Map.CRATE then self:setTile(c, Map.FLOOR) end
  end
  p.x, p.y = self.map:center(best)
  p.alive, p.shield = true, World.SHIELD
  p.bombs = math.max(1, math.ceil(p.bombs / 2))
  p.range = math.max(2, math.ceil(p.range / 2))
  p.speed = math.floor(p.speed / 2)
  p.kick = false
  self:emit { t = "spawn", id = p.id, i = best }
end

-- Player left the match for good.
function World:remove(id)
  local p = self.players[id]
  if not p or p.gone then return end
  if p.alive then self:kill(p, 0) end
  p.gone = true
end

function World:shrink()
  if self.mode ~= "last" or self.tick < World.SHRINK_AT then return end
  if self.tick == World.SHRINK_AT then self:emit { t = "hurry" } end
  local n = self.ring[self.shrinkPos + 1]
  if not n then return end
  self.shrinkAcc = self.shrinkAcc + n / World.RING_TICKS
  while self.shrinkAcc >= 1 and self.order[self.shrinkPos + 1] do
    self.shrinkAcc = self.shrinkAcc - 1
    self.shrinkPos = self.shrinkPos + 1
    local i = self.order[self.shrinkPos]
    if self.bombGrid[i] then
      local b = self.bombGrid[i]
      self:removeBomb(b)
      self:emit { t = "unbomb", id = b.id }
    end
    self:setItem(i, 0)
    self:setTile(i, Map.WALL)
    for _, p in pairs(self.players) do
      if p.alive and self:tileOf(p) == i then self:kill(p, 0) end
    end
  end
end

-- inputs[id] = list of input bytes to run this tick (usually one)
function World:step(inputs)
  self.tick = self.tick + 1
  if self.tick <= 0 or self.over then return end

  for i, f in pairs(self.flames) do
    f.ttl = f.ttl - 1
    if f.ttl <= 0 then self.flames[i] = nil end
  end

  for id, p in pairs(self.players) do
    if p.alive then
      if p.shield > 0 then p.shield = p.shield - 1 end
      p.moving = false
      for _, byte in ipairs(inputs[id] or {}) do
        local block = Move.apply(self, p, byte)
        local b = block and self.bombGrid[block]
        if b and p.kick and b.dir == 0 then
          b.dir = p.dir
          self:slide(b)
          if b.dir ~= 0 then self:emit { t = "kick", id = b.id } end
        end
        local _, _, bomb = Move.unpack(byte)
        if bomb then self:placeBomb(p) end
      end
      local i = self:tileOf(p)
      if self.items[i] then self:pickup(p, i) end
    elseif self.mode == "dm" and not p.gone then
      p.respawn = p.respawn - 1
      if p.respawn <= 0 then self:respawn(p) end
    end
  end

  local due = {}
  for _, b in pairs(self.bombs) do
    if b.dir ~= 0 then self:slide(b) end
    b.fuse = b.fuse - 1
    if b.fuse <= 0 or self.flames[b.i] then due[#due + 1] = b end
  end
  table.sort(due, function(a, b) return a.id < b.id end)
  for _, b in ipairs(due) do
    if self.bombs[b.id] then self:explode(b) end
  end

  self:shrink()

  for _, p in pairs(self.players) do
    if p.alive and p.shield <= 0 then
      local f = self.flames[self:tileOf(p)]
      if f then self:kill(p, f.owner) end
    end
  end
  self:checkOver()
end

function World:checkOver()
  if self.mode == "last" then
    local alive, last = 0, 0
    for id, p in pairs(self.players) do
      if p.alive then alive = alive + 1; last = id end
    end
    if alive == 0 or (alive == 1 and self.starters > 1) then
      self.over, self.winner = true, last
    end
  else
    local present = 0
    for _, p in pairs(self.players) do if not p.gone then present = present + 1 end end
    if self.tick >= World.DM_TICKS or (present <= 1 and self.starters > 1) then
      local best, tie
      for _, p in pairs(self.players) do
        if not p.gone then
          if not best or p.kills > best.kills then best, tie = p, false
          elseif p.kills == best.kills then tie = true end
        end
      end
      self.over, self.winner = true, (best and not tie) and best.id or 0
    end
  end
  if self.over then self:emit { t = "over", id = self.winner } end
end

-- Ticks until each tile burns (nil = safe, 0 = burning now). `extra` is an
-- optional imaginary bomb { i, range, fuse }, used by bots before planting.
function World:danger(extra)
  local out, list = {}, {}
  for _, b in pairs(self.bombs) do
    list[#list + 1] = { i = b.i, range = b.range, fuse = b.fuse }
  end
  if extra then list[#list + 1] = { i = extra.i, range = extra.range, fuse = extra.fuse } end
  while #list > 0 do
    local k = 1
    for n = 2, #list do if list[n].fuse < list[k].fuse then k = n end end
    local b = table.remove(list, k)
    self:blast(b.i, b.range, function(c)
      if not out[c] or out[c] > b.fuse then out[c] = b.fuse end
    end)
    for _, o in ipairs(list) do
      if out[o.i] and out[o.i] < o.fuse then o.fuse = out[o.i] end
    end
  end
  for i in pairs(self.flames) do out[i] = 0 end
  if self.mode == "last" and self.tick > World.SHRINK_AT - 300 then
    local wait = math.max(0, World.SHRINK_AT - self.tick)
    local pos = self.shrinkPos + 1
    while wait < 420 and self.order[pos] do
      wait = wait + World.RING_TICKS / self.ring[pos]
      local i = self.order[pos]
      out[i] = math.min(out[i] or 1e9, wait)
      pos = pos + 1
    end
  end
  return out
end

return World
