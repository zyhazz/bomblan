-- Finds rooms on the local network with UDP broadcast.
local socket = require "socket"
local P = require "src.net.protocol"
local D = {}
local TAG = "BOMBLAN"

local function udp4() return assert((socket.udp4 or socket.udp)()) end

-- Address used for outgoing traffic. No packet is sent by setpeername on UDP.
function D.localIp()
  local s = udp4()
  s:setpeername("192.0.2.1", 9)
  local ip = s:getsockname()
  s:close()
  if ip and ip ~= "0.0.0.0" and not ip:match("^127%.") then return ip end
end

local Announcer = {}
Announcer.__index = Announcer
function D.announcer()
  local s = udp4()
  s:settimeout(0)
  s:setoption("broadcast", true)
  return setmetatable({ s = s, t = 0 }, Announcer)
end
-- info: name, port, players, mode, phase
function Announcer:update(dt, info)
  self.t = self.t - dt
  if self.t > 0 then return end
  self.t = 1
  local msg = table.concat({ TAG, P.VERSION, info.port, info.players, P.MAX, info.mode, info.phase, info.name }, "|")
  self.s:sendto(msg, "255.255.255.255", P.DISCOVERY)
  local ip = D.localIp()
  if ip then self.s:sendto(msg, (ip:gsub("%d+$", "255")), P.DISCOVERY) end
end
function Announcer:close() self.s:close() end

local Finder = {}
Finder.__index = Finder
function D.finder()
  local s = udp4()
  s:settimeout(0)
  s:setoption("reuseaddr", true)
  pcall(s.setoption, s, "reuseport", true)
  local ok, err = s:setsockname("0.0.0.0", P.DISCOVERY)
  return setmetatable({ s = s, rooms = {}, err = not ok and err or nil }, Finder)
end
function Finder:update(dt)
  for _, r in pairs(self.rooms) do r.age = r.age + dt end
  for _ = 1, 50 do
    local msg, ip = self.s:receivefrom()
    if not msg then break end
    local tag, ver, port, n, max, mode, phase, name =
      msg:match("^(%u+)|(%d+)|(%d+)|(%d+)|(%d+)|(%l+)|(%l+)|(.*)$")
    if tag == TAG and #name <= 40 then
      self.rooms[ip .. ":" .. port] = { ip = ip, port = tonumber(port), version = tonumber(ver),
        players = tonumber(n), max = tonumber(max), mode = mode, phase = phase, name = P.clip(name, 24), age = 0 }
    end
  end
  for k, r in pairs(self.rooms) do if r.age > 3 then self.rooms[k] = nil end end
end
function Finder:list()
  local out = {}
  for k, r in pairs(self.rooms) do r.key = k; out[#out + 1] = r end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end
function Finder:close() self.s:close() end

return D
