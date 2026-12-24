-- Tile grid. Tiles live in a flat array; index = y * w + x + 1 (x, y from 0).
local Map = {}
Map.__index = Map

Map.T = 32
Map.FLOOR, Map.WALL, Map.CRATE = 0, 1, 2
Map.SIZES = {
  { name = "Médio", w = 41, h = 31 },
  { name = "Grande", w = 61, h = 41 },
}

function Map.new(w, h)
  local m = setmetatable({ w = w, h = h, tiles = {} }, Map)
  for i = 1, w * h do m.tiles[i] = Map.FLOOR end
  return m
end

function Map:idx(x, y) return y * self.w + x + 1 end
function Map:xy(i) return (i - 1) % self.w, math.floor((i - 1) / self.w) end
function Map:at(px, py)
  return math.floor(py / Map.T) * self.w + math.floor(px / Map.T) + 1
end
function Map:center(i)
  local x, y = self:xy(i)
  return (x + 0.5) * Map.T, (y + 0.5) * Map.T
end

local function odd(n) return n % 2 == 1 and n or n - 1 end

-- Eight starting points: corners first, then the middle of each side.
function Map:spawns()
  local r, b = self.w - 2, self.h - 2
  local mx, my = odd(math.floor(self.w / 2)), odd(math.floor(self.h / 2))
  local pts = { { 1, 1 }, { r, b }, { r, 1 }, { 1, b }, { mx, 1 }, { mx, b }, { 1, my }, { r, my } }
  local out = {}
  for i, p in ipairs(pts) do out[i] = self:idx(p[1], p[2]) end
  return out
end

-- Tiles around a start point that must be free, so nobody starts trapped.
function Map:clearing(i)
  local x, y = self:xy(i)
  local out = {}
  for _, d in ipairs { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } } do
    local cx, cy = x + d[1], y + d[2]
    if cx > 0 and cy > 0 and cx < self.w - 1 and cy < self.h - 1 then
      out[#out + 1] = self:idx(cx, cy)
    end
  end
  return out
end

function Map.generate(w, h, rng, density)
  local m = Map.new(w, h)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local t = Map.FLOOR
      if x == 0 or y == 0 or x == w - 1 or y == h - 1 or (x % 2 == 0 and y % 2 == 0) then
        t = Map.WALL
      elseif rng:float() < (density or 0.55) then
        t = Map.CRATE
      end
      m.tiles[m:idx(x, y)] = t
    end
  end
  -- open plazas break up the maze and make room for fights
  for _ = 1, math.floor(w * h / 280) do
    local cx, cy = rng:int(4, w - 5), rng:int(4, h - 5)
    for y = cy - 2, cy + 2 do
      for x = cx - 2, cx + 2 do
        local i = m:idx(x, y)
        if m.tiles[i] == Map.CRATE then m.tiles[i] = Map.FLOOR end
      end
    end
  end
  for _, s in ipairs(m:spawns()) do
    for _, i in ipairs(m:clearing(s)) do
      if m.tiles[i] == Map.CRATE then m.tiles[i] = Map.FLOOR end
    end
  end
  return m
end

-- Closing order: ring by ring from the edge, clockwise. Returns the tile list
-- and, for each position, the ring size (used to keep a steady pace per ring).
function Map:spiral()
  local order, ring = {}, {}
  local k = 1
  while k <= self.w - 1 - k and k <= self.h - 1 - k do
    local x0, y0, x1, y1 = k, k, self.w - 1 - k, self.h - 1 - k
    local first = #order + 1
    for x = x0, x1 do order[#order + 1] = self:idx(x, y0) end
    for y = y0 + 1, y1 do order[#order + 1] = self:idx(x1, y) end
    if y1 > y0 then for x = x1 - 1, x0, -1 do order[#order + 1] = self:idx(x, y1) end end
    if x1 > x0 then for y = y1 - 1, y0 + 1, -1 do order[#order + 1] = self:idx(x0, y) end end
    local n = #order - first + 1
    for i = first, #order do ring[i] = n end
    k = k + 1
  end
  return order, ring
end

return Map
