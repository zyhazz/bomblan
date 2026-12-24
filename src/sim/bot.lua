-- Bot brain, host only. Flood-fills the reachable area, then in order:
-- run from danger, grab items, corner enemies, open crates, hunt.
local Map = require "src.sim.map"
local Move = require "src.sim.move"
local T = Map.T

local Bot = {}
Bot.__index = Bot
local MAX_NODES = 700

function Bot.new(id, rng)
  return setmetatable({ id = id, rng = rng, wait = rng:int(0, 10), path = nil, plant = false }, Bot)
end

local function flood(world, p, from, danger)
  local tiles, w, grid = world.map.tiles, world.map.w, world.bombGrid
  local perTile = T / Move.speed(p)
  local queue, dist, parent = { from }, { [from] = 0 }, {}
  local steps = { -1, 1, -w, w }
  local n = 1
  while queue[n] and #queue < MAX_NODES do
    local c = queue[n]
    n = n + 1
    local d = dist[c] + 1
    for k = 1, 4 do
      local i = c + steps[k]
      if not dist[i] and tiles[i] == 0 and not grid[i] then
        local t = danger[i]
        if not t or (d + 1) * perTile + 8 < t then
          dist[i], parent[i] = d, c
          queue[#queue + 1] = i
        end
      end
    end
  end
  return queue, dist, parent
end

local function firstStep(from, to, parent)
  while parent[to] and parent[to] ~= from do to = parent[to] end
  return to
end

local function lineClear(world, a, b, step, n)
  for k = 1, n - 1 do
    local c = a + step * k
    if world.map.tiles[c] ~= 0 or world.bombGrid[c] then return false end
  end
  return true
end

-- value of planting a bomb on tile i: crates opened, enemies hit
local function bombValue(world, p, i, enemies)
  local tiles, w = world.map.tiles, world.map.w
  local v, hits = 0, false
  local x, y = world.map:xy(i)
  for d = 1, 4 do
    local step, c = Move.DX[d] + Move.DY[d] * w, i
    for _ = 1, p.range do
      c = c + step
      if tiles[c] == Map.CRATE then v = v + 3; break end
      if tiles[c] ~= 0 or world.items[c] or world.bombGrid[c] then break end
    end
  end
  for _, e in ipairs(enemies) do
    local dx, dy = e.tx - x, e.ty - y
    if (dx == 0 or dy == 0) then
      local n = math.abs(dx + dy)
      if n <= p.range then
        local step = dx > 0 and 1 or dx < 0 and -1 or dy > 0 and w or -w
        if n == 0 or lineClear(world, i, e.i, step, n) then
          v = v + 11
          hits = true
        end
      end
    end
  end
  return v, hits
end

local function dirTo(world, a, b)
  local d = b - a
  if d == -1 then return 1 elseif d == 1 then return 2
  elseif d == -world.map.w then return 3 elseif d == world.map.w then return 4 end
  return 0
end

function Bot:think(world, p, from, danger)
  self.plant, self.next = false, nil
  local queue, dist, parent = flood(world, p, from, danger)

  if danger[from] then
    local late, lateT = nil, danger[from]
    for _, i in ipairs(queue) do
      if not danger[i] then self.next = firstStep(from, i, parent); return end
      if danger[i] > lateT then late, lateT = i, danger[i] end
    end
    if late then self.next = firstStep(from, late, parent) end
    return
  end

  local enemies = {}
  for id, e in pairs(world.players) do
    if id ~= self.id and e.alive and e.shield <= 0 then
      local i = world:tileOf(e)
      local x, y = world.map:xy(i)
      enemies[#enemies + 1] = { i = i, tx = x, ty = y }
    end
  end

  local closing = world.mode == "last" and world.tick > world.SHRINK_AT - 1800
  local mx, my = world.map.w / 2, world.map.h / 2
  local canBomb = p.active < p.bombs
  local best, bestScore, bestPlant
  for _, i in ipairs(queue) do
    if not danger[i] then
      local d = dist[i]
      local score, plant = -1e9, false
      local x, y = world.map:xy(i)
      if world.items[i] then score = 14 - d end
      if canBomb and d <= 14 then
        local v = bombValue(world, p, i, enemies)
        if v > 0 and v - d * 0.8 > score then score, plant = v - d * 0.8, true end
      end
      -- fallback: walk towards the closest enemy
      for _, e in ipairs(enemies) do
        local far = math.abs(e.tx - x) + math.abs(e.ty - y)
        if -30 - far > score then score, plant = -30 - far, false end
      end
      if closing then score = score - (math.abs(x - mx) + math.abs(y - my)) * 0.8 end
      if score > (bestScore or -1e8) then best, bestScore, bestPlant = i, score, plant end
    end
  end
  if not best then return end
  if best ~= from then
    self.next = firstStep(from, best, parent)
    return
  end
  if bestPlant then
    local d2 = world:danger { i = from, range = p.range, fuse = world.FUSE }
    local q2 = flood(world, p, from, d2)
    for _, i in ipairs(q2) do
      if not d2[i] then self.plant = true; return end
    end
    -- no way out from here: step to any neighbour instead of standing still
    local k = queue[self.rng:int(1, math.min(#queue, 5))]
    if k ~= from and not danger[k] then self.next = firstStep(from, k, parent) end
  end
end

-- Returns the input byte for this tick. `danger` is a function so the map is
-- only computed on ticks where some bot actually thinks.
function Bot:input(world, danger)
  local p = world.players[self.id]
  if not p or not p.alive or world.tick < 0 then return 0 end
  local from = world:tileOf(p)
  self.wait = self.wait - 1
  local bomb = false
  if self.wait <= 0 or from ~= self.from then
    self.from = from
    self.wait = self.rng:int(7, 12)
    self:think(world, p, from, danger())
    if self.plant then bomb, self.wait = true, 1 end
  end
  local dir = self.next and dirTo(world, from, self.next) or 0
  return Move.pack(dir, 0, bomb)
end

return Bot
