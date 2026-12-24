-- Movement shared by the host simulation and the client prediction.
-- The player is a point that walks along lane centres, which makes corners
-- forgiving: near an opening, pushing against the wall slides you into it.
local Map = require "src.sim.map"
local T = Map.T
local floor, abs, min = math.floor, math.abs, math.min

local Move = {}
Move.LEFT, Move.RIGHT, Move.UP, Move.DOWN = 1, 2, 3, 4
Move.DX = { -1, 1, 0, 0 }
Move.DY = { 0, 0, -1, 1 }

function Move.speed(p) return (112 + 17 * p.speed) / 60 end

-- `view` needs .map and .bombGrid. Returns moved, index of the blocking tile.
function Move.step(view, p, dir, dist)
  local map, grid = view.map, view.bombGrid
  local tiles, w = map.tiles, map.w
  local horiz = dir <= 2
  local s = (dir == 1 or dir == 3) and -1 or 1
  local a, b = p.x, p.y
  if not horiz then a, b = b, a end
  local ta, tb = floor(a / T), floor(b / T)
  local ca, cb = (ta + 0.5) * T, (tb + 0.5) * T

  local function index(da, db)
    if horiz then return (tb + db) * w + ta + da + 1 end
    return (ta + da) * w + tb + db + 1
  end
  local function open(da, db)
    local i = index(da, db)
    return tiles[i] == 0 and not grid[i]
  end

  local moved, block = false, nil
  if open(s, 0) then
    local off = cb - b
    if off ~= 0 then
      local al = min(abs(off), dist)
      b = b + (off > 0 and al or -al)
      dist = dist - al
      if abs(cb - b) < 1e-6 then b = cb end
    end
    a = a + s * dist
    moved = true
  elseif (ca - a) * s > 0 then
    a = a + s * min(dist, abs(ca - a))
    moved = true
  else
    block = index(s, 0)
    local off = b - cb
    if abs(off) >= 5 then
      local d = off > 0 and 1 or -1
      if open(0, d) and open(s, d) then
        b = b + d * dist
        moved = true
      end
    end
  end
  if horiz then p.x, p.y = a, b else p.x, p.y = b, a end
  return moved, block
end

-- One input tick: byte = primary dir + secondary dir * 8 + bomb * 64.
-- The secondary direction lets a turn be pressed before reaching the corner.
function Move.pack(primary, secondary, bomb)
  return (primary or 0) + (secondary or 0) * 8 + (bomb and 64 or 0)
end
function Move.unpack(b)
  return b % 8, floor(b / 8) % 8, floor(b / 64) % 2 == 1
end

function Move.apply(view, p, byte)
  local d1, d2 = Move.unpack(byte)
  if d1 < 1 or d1 > 4 then p.moving = false; return nil end
  local dist = Move.speed(p)
  local moved, block = Move.step(view, p, d1, dist)
  p.dir = d1
  if not moved and d2 >= 1 and d2 <= 4 then
    moved = Move.step(view, p, d2, dist)
    if moved then p.dir = d2; block = nil end
  end
  p.moving = moved
  return block
end

return Move
