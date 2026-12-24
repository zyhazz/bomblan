-- Joins a room. Keeps a copy of the match, predicts the local player and
-- shows everyone else ~100 ms in the past, between two snapshots.
local enet = require "enet"
local P = require "src.net.protocol"
local Map = require "src.sim.map"
local Move = require "src.sim.move"
local FLAME = require("src.sim.world").FLAME

local Client = {}
Client.__index = Client
local TICK, DELAY = 1 / 60, 6

function Client.new(ip, port, name)
  local ok, host = pcall(enet.host_create, nil, 1, 2)
  if not ok or not host then return nil, "Não foi possível abrir a rede" end
  local ok2, peer = pcall(host.connect, host, ip .. ":" .. port, 2)
  if not ok2 or not peer then host:destroy(); return nil, "Endereço inválido" end
  return setmetatable({ host = host, peer = peer, name = name, acc = 0, seq = 0, pending = {},
    events = {}, waited = 0, input = 0, isHost = false, corrections = 0 }, Client)
end

function Client:fail(msg) self.error = self.error or msg end

-- match copy -----------------------------------------------------------------
function Client:begin(s)
  local map = Map.new(s.w, s.h)
  map.tiles = s.tiles
  self.world = { map = map, mode = s.mode, tick = s.tick, players = {}, bombs = {}, bombGrid = {},
    flames = {}, items = s.items }
  self.snaps, self.pending, self.self, self.clock = {}, {}, nil, nil
  for _, b in ipairs(s.bombs) do self:apply(b) end
  self.events = { { t = "start" } }
end

function Client:apply(e)
  local w = self.world
  if e.t == "tile" then w.map.tiles[e.i] = e.v
  elseif e.t == "item" then w.items[e.i] = e.v > 0 and e.v or nil
  elseif e.t == "bomb" then
    local x, y = w.map:center(e.i)
    local b = { id = e.id, i = e.i, x = x, y = y, fuse = e.fuse, range = e.range, owner = e.owner }
    w.bombs[e.id], w.bombGrid[e.i] = b, b
  elseif e.t == "boom" or e.t == "unbomb" then
    local b = w.bombs[e.id]
    if b then
      if w.bombGrid[b.i] == b then w.bombGrid[b.i] = nil end
      w.bombs[e.id] = nil
    end
    if e.cells then
      for c = 1, #e.cells, 2 do
        w.flames[e.cells[c]] = { ttl = FLAME, kind = e.cells[c + 1], owner = e.owner }
      end
    end
  elseif e.t == "spawn" and e.id == self.me then
    self.pending = {}
  end
end

function Client:snapshot(s)
  local w = self.world
  if #self.snaps > 0 and s.tick <= self.snaps[#self.snaps].tick then return end
  self.snaps[#self.snaps + 1] = s
  if #self.snaps > 12 then table.remove(self.snaps, 1) end
  w.tick = s.tick
  if not self.clock then self.clock = s.tick - DELAY end
  for id, b in pairs(s.bombs) do
    local mine = w.bombs[id]
    if mine then
      mine.tx, mine.ty = b.x, b.y
      local i = w.map:at(b.x, b.y)
      if i ~= mine.i then
        if w.bombGrid[mine.i] == mine then w.bombGrid[mine.i] = nil end
        mine.i, w.bombGrid[i] = i, mine
      end
    end
  end
  -- replay the inputs the host has not used yet on top of its position
  local me = s.players[self.me]
  if me then
    while self.pending[1] and self.pending[1][1] <= s.ack do table.remove(self.pending, 1) end
    local p = { x = me.x, y = me.y, dir = me.dir, speed = me.speed, alive = me.alive }
    if me.alive and s.tick >= 0 then
      for _, q in ipairs(self.pending) do Move.apply(w, p, q[2]) end
    end
    local old = self.self
    p.ox, p.oy = 0, 0
    if old and old.alive and p.alive then
      local dx, dy = old.x + old.ox - p.x, old.y + old.oy - p.y
      if math.abs(dx) + math.abs(dy) < 64 then p.ox, p.oy = dx, dy end
      if math.abs(old.x - p.x) + math.abs(old.y - p.y) > 1 then self.corrections = self.corrections + 1 end
      p.moving, p.dir = old.moving, old.dir
    end
    self.self = p
  end
end

-- fills world.players with what should be on screen now
function Client:compose()
  local w, snaps = self.world, self.snaps
  local n = #snaps
  if n == 0 then return end
  local a, b = snaps[1], snaps[1]
  for k = 1, n do
    if snaps[k].tick <= self.clock then a, b = snaps[k], snaps[k + 1] or snaps[k] end
  end
  local f = b.tick > a.tick and math.max(0, math.min(1, (self.clock - a.tick) / (b.tick - a.tick))) or 0
  local last = snaps[n]
  for id, now in pairs(last.players) do
    local p = w.players[id] or { id = id }
    w.players[id] = p
    local pa, pb = a.players[id] or now, b.players[id] or now
    for _, k in ipairs { "kills", "deaths", "respawn", "gone", "bombs", "range", "speed", "kick" } do p[k] = now[k] end
    if id == self.me and self.self then
      local s = self.self
      p.x, p.y, p.dir, p.moving = s.x + s.ox, s.y + s.oy, s.dir, s.moving
      p.alive, p.shield = now.alive, now.shield
    else
      p.alive, p.shield, p.dir, p.moving = pa.alive, pa.shield, pa.dir, pa.moving
      -- a respawn jumps far away: do not slide across the map
      if math.abs(pb.x - pa.x) + math.abs(pb.y - pa.y) > 64 then
        p.x, p.y = pa.x, pa.y
      else
        p.x, p.y = pa.x + (pb.x - pa.x) * f, pa.y + (pb.y - pa.y) * f
      end
    end
  end
end

function Client:tick()
  local w = self.world
  self.seq = self.seq + 1
  local byte = self.input
  if self.input >= 64 then self.input = self.input - 64 end
  self.pending[#self.pending + 1] = { self.seq, byte }
  if #self.pending > 60 then table.remove(self.pending, 1) end
  local s = self.self
  if s and s.alive and w.tick >= 0 and self.state.phase == "play" then
    Move.apply(w, s, byte)
    s.ox, s.oy = s.ox * 0.85, s.oy * 0.85
  end
  if self.seq % 2 == 0 then
    local out = {}
    for k = math.max(1, #self.pending - 11), #self.pending do out[#out + 1] = self.pending[k][2] end
    self.peer:send(P.input(self.seq, out), 1, "unsequenced")
  end
  for i, f in pairs(w.flames) do
    f.ttl = f.ttl - 1
    if f.ttl <= 0 then w.flames[i] = nil end
  end
  for _, b in pairs(w.bombs) do
    b.fuse = math.max(1, b.fuse - 1)
    if b.tx then b.x, b.y = b.x + (b.tx - b.x) * 0.3, b.y + (b.ty - b.y) * 0.3 end
  end
  if self.clock then
    self.clock = self.clock + 1
    local diff = self.snaps[#self.snaps].tick - DELAY - self.clock
    self.clock = self.clock + (math.abs(diff) > 30 and diff or diff * 0.05)
  end
end

function Client:press(byte)
  if self.input >= 64 and byte < 64 then byte = byte + 64 end
  self.input = byte
end

function Client:receive(data)
  local r = P.reader(data)
  if r.kind == P.WELCOME then self.me = P.read(r.u8, r)
  elseif r.kind == P.REJECT then self:fail(P.clip(P.read(r.str, r) or "Entrada recusada", 80))
  elseif r.kind == P.STATE then
    local s = P.read(P.readState, r)
    if s then
      self.state = s
      if s.phase == "lobby" then self.world = nil end
    end
  elseif r.kind == P.START then
    local s = P.read(P.readStart, r)
    if s then self:begin(s) end
  elseif r.kind == P.EVENTS and self.world then
    for _, e in ipairs(P.read(P.readEvents, r) or {}) do
      self:apply(e)
      self.events[#self.events + 1] = e
    end
  elseif r.kind == P.SNAP and self.world then
    local s = P.read(P.readSnap, r)
    if s then self:snapshot(s) end
  end
end

function Client:update(dt)
  if self.error then return end
  for _ = 1, 200 do
    local ok, e = pcall(self.host.service, self.host, 0)
    if not ok or not e then break end
    if e.type == "connect" then
      self.connected = true
      e.peer:timeout(16, 2000, 6000)
      e.peer:send(P.writer(P.HELLO):u8(P.VERSION):str(self.name):done(), 0, "reliable")
    elseif e.type == "disconnect" then
      self:fail(self.connected and "A sala foi encerrada" or "Não foi possível conectar")
      return
    elseif e.type == "receive" then
      self:receive(e.data)
      if self.error then return end
    end
  end
  if not self.state then
    self.waited = self.waited + dt
    if self.waited > 6 then return self:fail("A sala não respondeu") end
  end
  if self.world then
    self.acc = math.min(self.acc + dt, 0.25)
    while self.acc >= TICK - 1e-6 do
      self.acc = self.acc - TICK
      self:tick()
    end
    self:compose()
  end
  self.host:flush()
end

function Client:view()
  if self.world and self.snaps and #self.snaps > 0 then return self.world end
end

function Client:close()
  pcall(function()
    self.peer:disconnect_now()
    self.host:flush()
    self.host:destroy()
  end)
end

return Client
