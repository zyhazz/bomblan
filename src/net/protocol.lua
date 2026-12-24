-- Binary messages. The first byte is the type. Pure Lua, little-endian.
local floor, byte, char = math.floor, string.byte, string.char
local P = {}
P.VERSION = 1
P.PORT = 47778        -- game (tries the next few if taken)
P.DISCOVERY = 47777   -- room announcements
P.MAX = 8
P.HELLO, P.WELCOME, P.REJECT, P.STATE, P.START, P.EVENTS, P.SNAP, P.INPUT = 1, 2, 3, 4, 5, 6, 7, 8

-- writer -------------------------------------------------------------------
local W = {}
W.__index = W
function P.writer(kind)
  return setmetatable({ n = 1, char(kind) }, W)
end
function W:raw(s) self.n = self.n + 1; self[self.n] = s; return self end
function W:u8(v) return self:raw(char(v % 256)) end
function W:u16(v) return self:raw(char(v % 256, floor(v / 256) % 256)) end
function W:u32(v)
  return self:raw(char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256))
end
function W:str(s) s = s:sub(1, 255); return self:u8(#s):raw(s) end
function W:done() return table.concat(self, "", 1, self.n) end

-- reader: errors on truncated data; callers use P.read to catch that -------
local R = {}
R.__index = R
function P.reader(s) return setmetatable({ s = s, p = 2, kind = byte(s, 1) or 0 }, R) end
function R:u8()
  local a = byte(self.s, self.p)
  if not a then error("short packet") end
  self.p = self.p + 1
  return a
end
function R:u16() local a = self:u8(); return a + self:u8() * 256 end
function R:u32() local a = self:u16(); return a + self:u16() * 65536 end
function R:raw(n)
  local s = self.s:sub(self.p, self.p + n - 1)
  if #s < n then error("short packet") end
  self.p = self.p + n
  return s
end
function R:str() return self:raw(self:u8()) end

-- Signed values travel with an offset.
local TICK0, KILL0 = 100000, 128

-- room state: settings, slots, phase ----------------------------------------
P.PHASES = { "lobby", "play", "round", "match" }
local PHASE = { lobby = 1, play = 2, round = 3, match = 4 }

function P.state(s)
  local w = P.writer(P.STATE)
  w:str(s.name):u8(PHASE[s.phase]):u8(s.mode == "dm" and 1 or 0):u8(s.size):u8(s.rounds):u8(s.bots)
  w:u8(s.round):u8(s.winner):u8(#s.slots)
  for _, p in ipairs(s.slots) do
    w:u8(p.id):str(p.name):u8((p.bot and 1 or 0) + (p.playing and 2 or 0)):u8(p.wins)
  end
  return w:done()
end
function P.readState(r)
  local s = { name = P.clip(r:str(), 40), phase = P.PHASES[r:u8()], mode = r:u8() == 1 and "dm" or "last",
    size = r:u8(), rounds = r:u8(), bots = r:u8(), round = r:u8(), winner = r:u8(), slots = {} }
  for i = 1, r:u8() do
    local id, name, f, wins = r:u8(), P.clip(r:str(), 24), r:u8(), r:u8()
    s.slots[i] = { id = id, name = name, bot = f % 2 == 1, playing = f >= 2, wins = wins }
  end
  return s
end

-- full copy of the match, for round start and late joiners -------------------
function P.start(world)
  local m = world.map
  local w = P.writer(P.START)
  w:u8(world.mode == "dm" and 1 or 0):u32(world.tick + TICK0):u8(m.w):u8(m.h)
  for i = 1, m.w * m.h, 4 do
    local t = m.tiles
    w:u8(t[i] + (t[i + 1] or 0) * 4 + (t[i + 2] or 0) * 16 + (t[i + 3] or 0) * 64)
  end
  local items, bombs = {}, {}
  for i, v in pairs(world.items) do items[#items + 1] = { i, v } end
  for _, b in pairs(world.bombs) do bombs[#bombs + 1] = b end
  w:u16(#items)
  for _, e in ipairs(items) do w:u16(e[1]):u8(e[2]) end
  w:u16(#bombs)
  for _, b in ipairs(bombs) do w:u16(b.id):u16(b.i):u8(b.range):u8(b.owner):u8(b.fuse) end
  return w:done()
end
function P.readStart(r)
  local s = { mode = r:u8() == 1 and "dm" or "last", tick = r:u32() - TICK0, w = r:u8(), h = r:u8(),
    tiles = {}, items = {}, bombs = {} }
  local n = s.w * s.h
  for i = 1, n, 4 do
    local v = r:u8()
    for k = 0, 3 do
      if i + k <= n then s.tiles[i + k] = v % 4 end
      v = floor(v / 4)
    end
  end
  for _ = 1, r:u16() do local i = r:u16(); s.items[i] = r:u8() end
  for k = 1, r:u16() do
    s.bombs[k] = { t = "bomb", id = r:u16(), i = r:u16(), range = r:u8(), owner = r:u8(), fuse = r:u8() }
  end
  return s
end

-- events ---------------------------------------------------------------------
-- u = u8, h = u16; "cells" is a list of (tile u16, kind u8)
local SPEC = {
  { "tile", "i", "h", "v", "u" }, { "item", "i", "h", "v", "u" },
  { "bomb", "id", "h", "i", "h", "range", "u", "owner", "u", "fuse", "u" },
  { "unbomb", "id", "h" }, { "boom", "id", "h", "owner", "u", "i", "h", "cells", "c" },
  { "kick", "id", "h" }, { "die", "id", "u", "killer", "u" }, { "spawn", "id", "u", "i", "h" },
  { "pick", "id", "u", "v", "u" }, { "hurry" }, { "over", "id", "u" },
}
local CODE = {}
for i, s in ipairs(SPEC) do CODE[s[1]] = i end

function P.events(list)
  local w = P.writer(P.EVENTS):u16(#list)
  for _, e in ipairs(list) do
    local spec = SPEC[CODE[e.t]]
    w:u8(CODE[e.t])
    for k = 2, #spec, 2 do
      local v, f = e[spec[k]], spec[k + 1]
      if f == "u" then w:u8(v) elseif f == "h" then w:u16(v)
      else
        w:u8(#v / 2)
        for c = 1, #v, 2 do w:u16(v[c]):u8(v[c + 1]) end
      end
    end
  end
  return w:done()
end
function P.readEvents(r)
  local out = {}
  for n = 1, r:u16() do
    local spec = SPEC[r:u8()] or error("bad event")
    local e = { t = spec[1] }
    for k = 2, #spec, 2 do
      local f = spec[k + 1]
      if f == "u" then e[spec[k]] = r:u8() elseif f == "h" then e[spec[k]] = r:u16()
      else
        local c = {}
        for q = 1, r:u8() * 2, 2 do c[q], c[q + 1] = r:u16(), r:u8() end
        e[spec[k]] = c
      end
    end
    out[n] = e
  end
  return out
end

-- snapshot: `ack` (last input used) differs per client -------------------------
function P.snapBody(world)
  local w = P.writer(0)
  w:u32(world.tick + TICK0)
  local ps, bs = {}, {}
  for _, p in pairs(world.players) do ps[#ps + 1] = p end
  for _, b in pairs(world.bombs) do if b.dir ~= 0 or b.slid then bs[#bs + 1] = b end end
  w:u8(#ps)
  for _, p in ipairs(ps) do
    w:u8(p.id):u8((p.alive and 1 or 0) + (p.shield > 0 and 2 or 0) + (p.moving and 4 or 0)
      + (p.kick and 8 or 0) + (p.gone and 16 or 0) + (p.dir - 1) * 32)
    w:u16(p.x * 16):u16(p.y * 16):u8(p.speed * 16 + p.bombs):u8(p.range)
    w:u8(math.max(0, math.min(255, p.kills + KILL0))):u8(math.min(255, p.deaths))
    w:u8(math.ceil(math.max(0, p.respawn) / 60))
  end
  w:u8(#bs)
  for _, b in ipairs(bs) do w:u16(b.id):u16(b.x):u16(b.y) end
  return w:done():sub(2)
end
function P.snap(body, ack) return P.writer(P.SNAP):u32(ack):raw(body):done() end
function P.readSnap(r)
  local s = { ack = r:u32(), tick = r:u32() - TICK0, players = {}, bombs = {} }
  for _ = 1, r:u8() do
    local id, f = r:u8(), r:u8()
    local p = { id = id, alive = f % 2 == 1, shield = floor(f / 2) % 2, moving = floor(f / 4) % 2 == 1,
      kick = floor(f / 8) % 2 == 1, gone = floor(f / 16) % 2 == 1, dir = floor(f / 32) % 4 + 1 }
    p.x, p.y = r:u16() / 16, r:u16() / 16
    local sb = r:u8()
    p.speed, p.bombs, p.range = floor(sb / 16), sb % 16, r:u8()
    p.kills, p.deaths, p.respawn = r:u8() - KILL0, r:u8(), r:u8() * 60
    s.players[id] = p
  end
  for _ = 1, r:u8() do
    local id = r:u16()
    s.bombs[id] = { x = r:u16(), y = r:u16() }
  end
  return s
end

-- inputs: newest sequence number plus the last few bytes, so that a lost
-- packet is covered by the next one
function P.input(seq, bytes)
  local w = P.writer(P.INPUT):u32(seq):u8(#bytes)
  for _, b in ipairs(bytes) do w:u8(b) end
  return w:done()
end
function P.readInput(r)
  local seq, n = r:u32(), r:u8()
  local b = {}
  for i = 1, n do b[i] = r:u8() end
  return seq, b
end

-- Runs a parser on untrusted data; nil if the packet is malformed.
function P.read(fn, r)
  local ok, a, b = pcall(fn, r)
  if ok then return a, b end
end

-- cuts to n bytes without splitting a UTF-8 character
function P.clip(s, n)
  s = s:gsub("[%c|]", "")
  -- the text renderer raises an error on invalid UTF-8
  if s:gsub("[%z\1-\127]", ""):gsub("[\194-\223][\128-\191]", "") ~= "" then s = s:gsub("[\128-\255]", "?") end
  if #s <= n then return s end
  while n > 0 and byte(s, n + 1) >= 128 and byte(s, n + 1) < 192 do n = n - 1 end
  return s:sub(1, n)
end

return P
