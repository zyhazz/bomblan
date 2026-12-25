-- love tests/net <protocol|clean|lossy|lobby|edit|config>. Real ENet sockets on localhost.
package.path = love.filesystem.getSource() .. "/../../?.lua;" .. package.path
local P = require "src.net.protocol"
local Server = require "src.net.server"
local Client = require "src.net.client"
local World = require "src.sim.world"
local Rng = require "src.sim.rng"
local Move = require "src.sim.move"

local function pump(all, secs, each)
  local dt = 1 / 60
  for k = 1, secs * 60 do
    if each then each(k) end
    for _, o in ipairs(all) do o:update(dt) end
    love.timer.sleep(0.0005)
  end
end

-- Drops and delays unreliable packets on both directions.
local function lossy(c, rng, loss, minD, maxD)
  local q, now = {}, 0
  local recv, upd, peer = c.receive, c.update, c.peer
  c.peer = setmetatable({ send = function(_, d, ch, flag)
    if ch == 0 then return peer:send(d, ch, flag) end
    if rng:float() > loss then q[#q + 1] = { now + rng:int(minD, maxD), function() peer:send(d, ch, flag) end } end
  end, disconnect_now = function() peer:disconnect_now() end }, {})
  c.receive = function(self, d)
    if d:byte(1) == P.SNAP then
      if rng:float() > loss then q[#q + 1] = { now + rng:int(minD, maxD), function() recv(self, d) end } end
    else recv(self, d) end
  end
  c.update = function(self, dt)
    now = now + 1
    local keep = {}
    for _, e in ipairs(q) do if e[1] <= now then e[2]() else keep[#keep + 1] = e end end
    q = keep
    upd(self, dt)
  end
end

local T = {}
function T.protocol()
  local w = World.new { w = 61, h = 41, seed = 4, players = { 1, 2, 8 }, countdown = 0, mode = "dm" }
  w:setItem(70, 3); w:placeBomb(w.players[2]); w.players[1].kills = -2
  local s = P.readStart(P.reader(P.start(w)))
  for i = 1, 61 * 41 do assert(s.tiles[i] == w.map.tiles[i]) end
  assert(s.items[70] == 3 and #s.bombs == 1 and s.bombs[1].fuse == 150)
  for _ = 1, 155 do w:step {} end
  local ev = P.readEvents(P.reader(P.events(w.events)))
  assert(#ev == #w.events)
  for i, e in ipairs(ev) do
    for k, v in pairs(w.events[i]) do
      if type(v) == "table" then for q = 1, #v do assert(e[k][q] == v[q]) end else assert(e[k] == v, k) end
    end
  end
  local sn = P.readSnap(P.reader(P.snap(P.snapBody(w), 77)))
  assert(sn.ack == 77 and sn.tick == w.tick and sn.players[1].kills == -2)
  for id, p in pairs(w.players) do
    local q = sn.players[id]
    assert(q.alive == p.alive and q.dir == p.dir and math.abs(q.x - p.x) < 0.1 and q.bombs == p.bombs)
  end
  -- random and truncated data must never raise out of P.read
  local r = Rng.new(9)
  for _ = 1, 20000 do
    local b = {}
    for i = 1, r:int(1, 40) do b[i] = string.char(r:int(0, 255)) end
    local d = table.concat(b)
    for _, f in ipairs { P.readState, P.readStart, P.readEvents, P.readSnap, P.readInput } do P.read(f, P.reader(d)) end
  end
  assert(P.clip("João|\n", 3) == "Jo" and P.clip("João", 9) == "João" and P.clip("a\255\195", 9) == "a??")
  print("ok  round trip, garbage input. snapshot bytes: " .. #P.snapBody(w) .. ", start bytes: " .. #P.start(w))
end

local function match(loss, minD, maxD)
  local s = assert(Server.new { name = "Host", seed = 5, bots = 4, mode = "dm" })
  local cs, r = {}, Rng.new(3)
  for i = 1, 3 do
    cs[i] = assert(Client.new("127.0.0.1", s.port, "C" .. i))
    if loss > 0 then lossy(cs[i], Rng.new(i), loss, minD, maxD) end
  end
  local all = { s, cs[1], cs[2], cs[3] }
  pump(all, 1)
  for _, c in ipairs(cs) do assert(c.state and #c.state.slots == 8 and c.me, "joined") end
  s:startMatch()
  local bytes, worst = { 0, 0, 0 }, 0
  pump(all, 45, function(k)
    for i, c in ipairs(cs) do
      if k % 20 == i then bytes[i] = Move.pack(r:int(0, 4), r:int(0, 4)) end
      c:press(bytes[i] + (r:float() < 0.01 and 64 or 0))
    end
  end)
  for _, c in ipairs(cs) do for _ = 1, 1 do c.input = 0 end end
  pump(all, 1.5, function() for _, c in ipairs(cs) do c:press(0) end end)
  for i, c in ipairs(cs) do
    local v, bad = c:view(), 0
    for t = 1, #v.map.tiles do if v.map.tiles[t] ~= s.world.map.tiles[t] then bad = bad + 1 end end
    assert(bad == 0, "tiles differ: " .. bad)
    for t, it in pairs(s.world.items) do assert(v.items[t] == it, "items") end
    local me, real = v.players[c.me], s.world.players[c.me]
    local err = real.alive and me.alive and math.abs(me.x - real.x) + math.abs(me.y - real.y) or 0
    worst = math.max(worst, err)
    print(("    client %d: final error %.2f px, corrections %d, queue %d"):format(i, err, c.corrections, #s.conns[i].queue))
  end
  assert(worst < 1, "position differs")
  s:close(); for _, c in ipairs(cs) do c:close() end
  print("ok  8 player match stays in sync")
end
function T.clean() match(0) end
function T.lossy() match(0.15, 1, 8) end

function T.lobby()
  local s = assert(Server.new { name = "Host", seed = 5, bots = 0 })
  local a = Client.new("127.0.0.1", s.port, "Ana|x")
  local b = Client.new("127.0.0.1", s.port, "Beto")
  pump({ s, a, b }, 1)
  assert(#s.state.slots == 3 and s:canStart())
  s:set("bots", 8); assert(#s.state.slots == 8 and s.state.bots == 5, "bots limited to free places")
  local c = Client.new("127.0.0.1", s.port, "Caio")
  pump({ s, a, b, c }, 1)
  assert(#s.state.slots == 8 and c.me and s:humans() == 4, "human replaces a bot")
  assert(s.state.bots == 4 and s:maxBots() == 4)
  s:set("bots", 0)
  -- leaving
  c:close(); pump({ s, a, b }, 0.5); assert(#s.state.slots == 3)
  s:startMatch(); pump({ s, a, b }, 4)
  -- late joiner watches, with the same map
  local d = Client.new("127.0.0.1", s.port, "Dora")
  pump({ s, a, b, d }, 1)
  assert(d.world and not s:slot(d.me).playing and not s.world.players[d.me])
  -- two players leave: the host wins the round, next round includes Dora
  a:close(); b:close(); pump({ s, d }, 1)
  assert(s.state.phase == "round" and s.state.winner == 1 and s:slot(1).wins == 1)
  pump({ s, d }, 6)
  assert(s.state.phase == "play" and s.state.round == 2 and s.world.players[d.me].alive)
  -- wrong version is refused with a message
  local real = P.VERSION
  local e = Client.new("127.0.0.1", s.port, "Velho")
  P.VERSION = 99; e:update(0); love.timer.sleep(.05); s:service(); s.host:flush(); love.timer.sleep(.05); e:update(0)
  P.VERSION = real
  pump({ s, d, e }, 1)
  assert(e.error and e.error:match("Versão"), tostring(e.error))
  -- host closes: client is told
  s:close(); pump({ d }, 1)
  assert(d.error == "A sala foi encerrada", tostring(d.error))
  -- nobody there
  local f = Client.new("127.0.0.1", 47999, "Só")
  pump({ f }, 7); assert(f.error)
  print("ok  lobby, bots, late join, leave, version, host exit")
end

-- name entry: deleting letters through the real button path
function T.edit()
  local Input, Edit = require "src.ui.input", require "src.scenes.edit"
  local got
  local function case(value, cursor, dels, want, at)
    local e = Edit.new("Seu nome", value, "name", function(v) got = v end)
    e.i = cursor
    for _ = 1, dels do
      Input.pad("x", true); Input.update(); e:update(0)
      Input.pad("x", false); Input.update(); e:update(0)
    end
    local name = table.concat(e.ch)
    assert(#e.ch == 10 and name:match("^(.-) *$") == want and e.i == at, ("%s: '%s' cursor %d"):format(value, name, e.i))
    return e
  end
  case("DIEGO", 2, 1, "DEGO", 2)
  case("DIEGO", 5, 2, "DIE", 4)
  case("DIEGO", 10, 1, "DIEG", 5)
  case("ANA BIA", 4, 1, "ANABIA", 4)
  case("ABCDEFGHIJ", 10, 1, "ABCDEFGHI", 10)
  local e = case("DIEGO", 1, 7, "", 1)
  Input.hit = { a = true }; e:update(0)
  assert(e.msg and not got, "empty name refused")
  -- an address has fixed places: nothing to delete
  local ip = Edit.new("IP", "192.168.001.010", "ip", function() end)
  Input.hit = { del = true }; ip:update(0)
  assert(table.concat(ip.ch) == "192.168.001.010")
  -- holding the button repeats
  local n = 0
  Input.pad("y", true)
  for _ = 1, 60 do Input.update(); if Input.hit.del then n = n + 1 end; love.timer.sleep(.01) end
  Input.pad("y", false); Input.update()
  assert(n >= 3, "repeat " .. n)
  print("ok  name entry")
end

function T.config()
  local file
  love.filesystem.read = function() return file end
  love.filesystem.write = function(_, s) file = s end
  local function fresh() package.loaded["src.config"] = nil; package.loaded["src.lang"] = nil; return require "src.config" end
  local C = fresh(); C.load()
  assert(C.name:match("^JOGADOR%d%d$") and C.lang == nil)
  local n = C.name:sub(-2)
  C.save(); assert(not file:match("lang="), "not chosen yet")
  C.setLang("en"); C.save()
  C = fresh(); C.load()
  assert(C.lang == "en" and C.name == "PLAYER" .. n and require("src.lang").current == "en")
  C.name = "ANA"; C.setLang("es"); C.save()
  C = fresh(); C.load()
  assert(C.name == "ANA" and C.lang == "es")
  file = "name=ANA\nlang=xx"; C = fresh(); C.load()
  assert(require("src.lang").current == "pt", "unknown language ignored")
  print("ok  preferences")
end

function love.load(args)
  local ok, err = xpcall(T[args[1]], debug.traceback)
  if not ok then print("FAIL " .. args[1] .. "\n" .. err) end
  io.stdout:flush()
  os.exit(ok and 0 or 1, true)
end
