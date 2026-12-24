-- Room owner: runs the simulation, the bots and the connections.
local enet = require "enet"
local P = require "src.net.protocol"
local Map = require "src.sim.map"
local World = require "src.sim.world"
local Bot = require "src.sim.bot"
local Rng = require "src.sim.rng"

local Server = {}
Server.__index = Server
local TICK = 1 / 60
local ROUND_PAUSE, MATCH_PAUSE = 5, 12
local BOT_NAMES = { "Faísca", "Pavio", "Tição", "Brasa", "Trovão", "Estopim", "Cinza", "Rojão" }

-- opts: name (host player), seed, bots, mode, size, rounds
function Server.new(opts)
  local host, port
  for p = P.PORT, P.PORT + 9 do
    local ok, h = pcall(enet.host_create, "0.0.0.0:" .. p, 16, 2)
    if ok and h then host, port = h, p; break end
  end
  if not host then return nil, "Não foi possível abrir a rede" end
  local s = setmetatable({
    host = host, port = port, me = 1, isHost = true, conns = {}, bots = {},
    acc = 0, seed = opts.seed or os.time(), timer = 0, dirty = true, events = {}, input = 0,
    state = { name = P.clip("Sala de " .. opts.name, 24), phase = "lobby", mode = opts.mode or "last",
      size = opts.size or 2, rounds = opts.rounds or 3, bots = opts.bots or 0, round = 0, winner = 0,
      slots = { { id = 1, name = opts.name, wins = 0 } } },
  }, Server)
  s:fillBots()
  return s
end

function Server:slot(id)
  for k, p in ipairs(self.state.slots) do if p.id == id then return p, k end end
end
function Server:freeId()
  for id = 1, P.MAX do if not self:slot(id) then return id end end
end
function Server:humans()
  local n = 0
  for _, p in ipairs(self.state.slots) do if not p.bot then n = n + 1 end end
  return n
end

function Server:maxBots() return P.MAX - self:humans() end

-- Keeps the number of bot slots equal to what the host asked for, within the
-- room left by humans. Only between matches.
function Server:fillBots()
  local st = self.state
  if st.phase ~= "lobby" then return end
  st.bots = math.min(st.bots, self:maxBots())
  local want = st.bots
  local have = {}
  for k, p in ipairs(st.slots) do if p.bot then have[#have + 1] = k end end
  while #have > want do table.remove(st.slots, table.remove(have)) end
  for _ = #have + 1, want do
    local id = self:freeId()
    st.slots[#st.slots + 1] = { id = id, name = BOT_NAMES[id], bot = true, wins = 0 }
  end
  table.sort(st.slots, function(a, b) return a.id < b.id end)
  self.dirty = true
end

function Server:set(key, value)
  if self.state.phase ~= "lobby" then return end
  self.state[key] = value
  self:fillBots()
end

function Server:canStart() return self.state.phase == "lobby" and #self.state.slots >= 2 end

function Server:startMatch()
  if not self:canStart() then return end
  self.state.round = 0
  for _, p in ipairs(self.state.slots) do p.wins = 0 end
  self:startRound()
end

function Server:startRound()
  local st, ids = self.state, {}
  st.phase, st.round, st.winner = "play", st.round + 1, 0
  for _, p in ipairs(st.slots) do p.playing = true; ids[#ids + 1] = p.id end
  self.seed = self.seed + 7919
  local size = Map.SIZES[st.size]
  self.world = World.new { w = size.w, h = size.h, seed = self.seed, mode = st.mode, players = ids }
  self.bots = {}
  local rng = Rng.new(self.seed + 1)
  for _, p in ipairs(st.slots) do if p.bot then self.bots[p.id] = Bot.new(p.id, rng) end end
  for _, c in pairs(self.conns) do c.queue = {} end
  self:sendState()
  self:broadcast(P.start(self.world), 0, "reliable")
  self.events = { { t = "start" } }
end

function Server:toLobby()
  local st = self.state
  st.phase, st.round, st.winner, self.world = "lobby", 0, 0, nil
  for _, p in ipairs(st.slots) do p.playing = false end
  self:fillBots()
end

function Server:roundOver()
  local st = self.state
  st.winner = self.world.winner
  local w = st.winner > 0 and self:slot(st.winner)
  if w then w.wins = w.wins + 1 end
  -- best of N: the match ends when someone has the majority of the rounds
  local done = st.mode == "dm" or (w and w.wins > st.rounds / 2)
  st.phase = done and "match" or "round"
  self.timer = done and MATCH_PAUSE or ROUND_PAUSE
  self.dirty = true
end

-- Host pressed the button on the results screen.
function Server:advance()
  if self.state.phase == "match" and self.timer < MATCH_PAUSE - 1.5 then self.timer = 0 end
end

function Server:broadcast(data, ch, flag)
  for _, c in pairs(self.conns) do if c.id then c.peer:send(data, ch, flag) end end
end
function Server:sendState()
  self.dirty = false
  self:broadcast(P.state(self.state), 0, "reliable")
end

function Server:drop(c)
  self.conns[c.key] = nil
  if not c.id then return end
  local _, k = self:slot(c.id)
  if k then table.remove(self.state.slots, k) end
  if self.world then self.world:remove(c.id) end
  self.dirty = true
  self:fillBots()
end

function Server:hello(c, r)
  local ver, name = r:u8(), r:str()
  if c.id then return end
  local function reject(why)
    c.peer:send(P.writer(P.REJECT):str(why):done(), 0, "reliable")
    c.peer:disconnect_later()
  end
  if ver ~= P.VERSION then return reject("Versão diferente do jogo. Atualize os aparelhos.") end
  if self:humans() >= P.MAX then return reject("Sala cheia") end
  if not self:freeId() then
    if self.state.phase ~= "lobby" then return reject("Partida cheia. Tente quando ela acabar.") end
    -- a human takes the place of a bot
    for k = #self.state.slots, 1, -1 do
      if self.state.slots[k].bot then table.remove(self.state.slots, k); break end
    end
  end
  local id = self:freeId()
  c.id = id
  name = P.clip(name, 12)
  table.insert(self.state.slots, { id = id, name = name ~= "" and name or "Jogador", wins = 0, playing = false })
  self:fillBots()
  c.peer:send(P.writer(P.WELCOME):u8(id):done(), 0, "reliable")
  self:sendState()
  if self.world then
    self:flushEvents() -- what already happened is part of the full copy
    c.peer:send(P.start(self.world), 0, "reliable")
  end
end

function Server:onInput(c, r)
  local seq, bytes = P.readInput(r)
  if #bytes > 32 then return end
  for i, b in ipairs(bytes) do
    local s = seq - #bytes + i
    if s > c.seq then
      c.seq = s
      c.queue[#c.queue + 1] = { s, b }
    end
  end
  while #c.queue > 60 do table.remove(c.queue, 1) end
end

function Server:service()
  for _ = 1, 200 do
    local ok, e = pcall(self.host.service, self.host, 0)
    if not ok or not e then break end
    local key = e.peer:index()
    if e.type == "connect" then
      e.peer:timeout(16, 2000, 6000)
      self.conns[key] = { key = key, peer = e.peer, queue = {}, seq = 0, ack = 0 }
    elseif e.type == "disconnect" then
      if self.conns[key] then self:drop(self.conns[key]) end
    elseif e.type == "receive" and self.conns[key] then
      local c, r = self.conns[key], P.reader(e.data)
      if r.kind == P.HELLO then P.read(function() self:hello(c, r) end, r)
      elseif r.kind == P.INPUT and c.id then P.read(function() self:onInput(c, r) end, r) end
    end
  end
end

function Server:flushEvents()
  local ev = self.world and self.world.events or {}
  if #ev == 0 then return end
  self:broadcast(P.events(ev), 0, "reliable")
  for _, e in ipairs(ev) do self.events[#self.events + 1] = e end
  self.world.events = {}
end

function Server:tick()
  local w, inputs = self.world, {}
  -- the bomb press must reach exactly one tick
  inputs[self.me] = { self.input }
  if self.input >= 64 then self.input = self.input - 64 end
  for _, c in pairs(self.conns) do
    if c.id then
      -- one input per tick; two when the queue is long, to catch up. An empty
      -- queue means standing still, which keeps the client prediction exact.
      local list = {}
      for _ = 1, #c.queue > 5 and 2 or 1 do
        local q = table.remove(c.queue, 1)
        if q then list[#list + 1] = q[2]; c.ack = q[1] end
      end
      inputs[c.id] = list
    end
  end
  local cache
  local function danger() cache = cache or w:danger(); return cache end
  if self.state.phase == "play" then
    for id, b in pairs(self.bots) do inputs[id] = { b:input(w, danger) } end
  end
  w:step(inputs)
  if w.over and self.state.phase == "play" then self:roundOver() end
  self:flushEvents()
  if w.tick % 3 == 0 then
    local body = P.snapBody(w)
    for _, c in pairs(self.conns) do
      if c.id then c.peer:send(P.snap(body, c.ack), 1, "unsequenced") end
    end
  end
end

function Server:press(byte)
  -- keep a pending bomb press if no tick ran since the last frame
  if self.input >= 64 and byte < 64 then byte = byte + 64 end
  self.input = byte
end

function Server:update(dt)
  self:service()
  if self.world then
    self.acc = math.min(self.acc + dt, 0.25)
    while self.acc >= TICK - 1e-6 do
      self.acc = self.acc - TICK
      self:tick()
    end
  end
  local ph = self.state.phase
  if ph == "round" or ph == "match" then
    self.timer = self.timer - dt
    if self.timer <= 0 then
      if ph == "match" or #self.state.slots < 2 then self:toLobby() else self:startRound() end
    end
  end
  if self.dirty then self:sendState() end
  self.host:flush()
end

function Server:view() return self.world end
function Server:info()
  return { name = self.state.name, port = self.port, players = #self.state.slots,
    mode = self.state.mode, phase = self.state.phase }
end

function Server:close()
  for _, c in pairs(self.conns) do c.peer:disconnect_now() end
  self.host:flush()
  self.host:destroy()
end

return Server
