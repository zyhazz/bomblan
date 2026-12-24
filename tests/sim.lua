-- luajit tests/sim.lua unit | luajit tests/sim.lua bots <seed>
-- scripts/test.sh runs every part in parallel.
package.path = "./?.lua;" .. package.path
local Map = require "src.sim.map"
local World = require "src.sim.world"
local Move = require "src.sim.move"
local Bot = require "src.sim.bot"
local Rng = require "src.sim.rng"
local part, onlySeed = arg[1] or "unit", tonumber(arg[2])
local n = 0
local function test(name, fn)
  if (name:sub(1, 5) == "bots:") ~= (part == "bots") then return end
  fn(); n = n + 1; print("ok  " .. name)
end
local function arena(players, mode, w, h)
  return World.new { map = Map.generate(w or 15, h or 13, Rng.new(1), 0), seed = 1, players = players,
    mode = mode, countdown = 0, fixedSpawns = true }
end
local function run(w, ticks, inputs)
  for _ = 1, ticks do w:step(inputs or {}) end
end
local BOMB = Move.pack(0, 0, true)

test("map: same seed, same map; spawns are open", function()
  for _, s in ipairs(Map.SIZES) do
    local a, b = Map.generate(s.w, s.h, Rng.new(7)), Map.generate(s.w, s.h, Rng.new(7))
    for i = 1, s.w * s.h do assert(a.tiles[i] == b.tiles[i]) end
    for _, p in ipairs(a:spawns()) do
      for _, c in ipairs(a:clearing(p)) do assert(a.tiles[c] ~= Map.CRATE) end
      assert(a.tiles[p] == 0)
    end
  end
end)

test("map: spiral covers every inner tile exactly once", function()
  for _, s in ipairs { { 41, 31 }, { 61, 41 }, { 15, 13 } } do
    local m = Map.new(s[1], s[2])
    local seen, c = {}, 0
    for _, i in ipairs((m:spiral())) do assert(not seen[i]); seen[i] = true; c = c + 1 end
    assert(c == (s[1] - 2) * (s[2] - 2), c)
  end
end)

test("move: never enters solid tiles under random input", function()
  local w = World.new { w = 41, h = 31, seed = 3, players = { 1 }, countdown = 0, mode = "dm" }
  local p, r = w.players[1], Rng.new(5)
  p.speed = 6
  for _ = 1, 60000 do
    Move.apply(w, p, Move.pack(r:int(0, 4), r:int(0, 4)))
    assert(w.map.tiles[w:tileOf(p)] == 0)
  end
end)

test("move: turn pressed early is taken at the corner", function()
  local w = arena({ 1, 2 })
  local p = w.players[1]
  p.x, p.y = w.map:center(w.map:idx(2, 1)) -- pillar below
  for _ = 1, 60 do Move.apply(w, p, Move.pack(Move.DOWN, Move.RIGHT)) end
  assert(p.y > 2.5 * 32 and math.floor(p.x / 32) == 3, p.x .. "," .. p.y)
end)

test("bomb: explodes after 2.5 s, kills owner, scores -1", function()
  local w = arena({ 1, 2, 3 })
  w:step { [1] = { BOMB } }
  run(w, World.FUSE - 2)
  assert(w.players[1].alive)
  run(w, 2)
  assert(not w.players[1].alive and w.players[1].kills == -1)
  assert(w.players[1].active == 0 and not next(w.bombs) and not next(w.bombGrid))
end)

test("bomb: chain reaction fires in the same tick", function()
  local w = arena({ 1, 2, 3 })
  local p = w.players[1]
  p.bombs = 2
  w:step { [1] = { BOMB } }
  run(w, 60)
  p.x, p.y = w.map:center(w.map:idx(3, 1))
  w:step { [1] = { BOMB } }
  p.x, p.y = w.map:center(w.map:idx(7, 7))
  run(w, World.FUSE - 60)
  assert(not next(w.bombs))
end)

test("bomb: crate stops the blast, wall blocks it", function()
  local w = arena({ 1, 2, 3 })
  local m = w.map
  m.tiles[m:idx(2, 1)] = Map.CRATE
  m.tiles[m:idx(3, 1)] = Map.CRATE
  w.players[1].range = 5
  w:step { [1] = { BOMB } }
  run(w, World.FUSE)
  assert(m.tiles[m:idx(2, 1)] == 0 and m.tiles[m:idx(3, 1)] == Map.CRATE)
  assert(w.flames[m:idx(1, 6)] and not w.flames[m:idx(0, 1)])
end)

test("kick: bomb slides until an obstacle", function()
  local w = arena({ 1, 2, 3 })
  local p, m = w.players[1], w.map
  p.kick = true
  p.x, p.y = m:center(m:idx(3, 1))
  w:step { [1] = { BOMB } }
  p.x, p.y = m:center(m:idx(2, 1))
  m.tiles[m:idx(9, 1)] = Map.WALL
  w:step { [1] = { Move.pack(Move.RIGHT) } }
  run(w, 80)
  assert(w.bombGrid[m:idx(8, 1)] and not w.bombGrid[m:idx(3, 1)])
end)

test("last: one survivor wins; simultaneous death is a draw", function()
  local w = arena({ 1, 2 })
  w:step { [1] = { BOMB } }
  run(w, 200)
  assert(w.over and w.winner == 2)
  w = arena({ 1, 2 })
  w.players[2].x, w.players[2].y = w.players[1].x, w.players[1].y
  w:step { [1] = { BOMB } }
  run(w, 200)
  assert(w.over and w.winner == 0)
end)

test("last: shrinking always ends the round", function()
  for _, s in ipairs(Map.SIZES) do
    local w = World.new { w = s.w, h = s.h, seed = 2, players = { 1, 2, 3 }, countdown = 0 }
    local limit = World.SHRINK_AT + World.RING_TICKS * 22
    while not w.over and w.tick < limit do w:step {} end
    assert(w.over)
  end
end)

test("dm: respawn with shield, time limit, winner by kills", function()
  local w = arena({ 1, 2 }, "dm")
  w:step { [1] = { BOMB } }
  run(w, World.FUSE + 2)
  assert(not w.players[1].alive)
  run(w, World.RESPAWN + 2)
  assert(w.players[1].alive and w.players[1].shield > 0)
  while not w.over do w:step {} end
  assert(w.tick == World.DM_TICKS and w.winner == 2)
end)

test("leaving the match ends a two-player round", function()
  local w = arena({ 1, 2 })
  w:remove(1); w:step {}
  assert(w.over and w.winner == 2)
end)

test("bots: 8 bots play full matches", function()
  local total, ticks, worst, kills, suicides, opened = 0, 0, 0, 0, 0, 0
  for seed = onlySeed or 1, onlySeed or 6 do
    local ids = { 1, 2, 3, 4, 5, 6, 7, 8 }
    local mode = seed % 2 == 0 and "dm" or "last"
    local w = World.new { w = 61, h = 41, seed = seed, players = ids, mode = mode, countdown = 0 }
    local bots, r = {}, Rng.new(seed)
    for _, id in ipairs(ids) do bots[id] = Bot.new(id, r) end
    while not w.over do
      local t0 = os.clock()
      local cache
      local function danger() cache = cache or w:danger(); return cache end
      local inp = {}
      for id, b in pairs(bots) do inp[id] = { b:input(w, danger) } end
      w:step(inp)
      local dt = os.clock() - t0
      total, ticks, worst = total + dt, ticks + 1, math.max(worst, dt)
      for _, e in ipairs(w.events) do
        if e.t == "die" then
          if e.killer == e.id then suicides = suicides + 1 elseif e.killer > 0 then kills = kills + 1 end
        elseif e.t == "tile" and e.v == 0 then opened = opened + 1 end
      end
      w.events = {}
      for _, p in pairs(w.players) do
        assert(not p.alive or w.map.tiles[w:tileOf(p)] == 0, "player inside a wall")
      end
    end
    print(("    seed %d %s: %.0f s, winner %d"):format(seed, mode, w.tick / 60, w.winner))
  end
  print(("    avg %.3f ms, worst %.2f ms, kills %d, suicides %d, crates %d")
    :format(total / ticks * 1000, worst * 1000, kills, suicides, opened))
  assert(kills >= 3 and opened > 200)
end)
print(n .. " tests passed")
