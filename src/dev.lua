-- Unattended runs for tests (Mac containers and handhelds). Only loaded when BL_AUTO is set.
-- BL_AUTO=host|join|<scene>  BL_NAME BL_MODE BL_BOTS BL_PLAYERS BL_SHOT="3,8" BL_QUIT=20
local Input = require "src.ui.input"
local Scene = require "src.scene"
local D = { t = 0, n = 0, frames = 0, worst = 0 }
local E = os.getenv
local mode, players = E "BL_AUTO", tonumber(E "BL_PLAYERS" or 2)
local shots = {}
for v in (E "BL_SHOT" or ""):gmatch("[%d%.]+") do shots[#shots + 1] = tonumber(v) end

function D.config(c)
  c.name = E "BL_NAME" or "DEV"
  c.save = function() end
  c.setLang(require("src.lang").detect(E "BL_LANG"))
end
-- BL_PROF=1: time per frame spent in each part, and how evenly things move
function D.profile()
  local now, cur, all = love.timer.getTime, {}, {}
  local function wrap(tbl, key, name)
    local f = tbl[key]
    tbl[key] = function(...)
      local t = now()
      local a, b = f(...)
      cur[name] = (cur[name] or 0) + now() - t
      return a, b
    end
  end
  local World, Game = require "src.sim.world", require "src.scenes.game"
  wrap(World, "step", "step"); wrap(World, "danger", "danger"); wrap(require "src.sim.bot", "input", "bots")
  wrap(Game, "effects", "effects"); wrap(Game, "draw", "gamedraw"); wrap(require "src.ui.hud", "draw", "hud")
  wrap(require "src.net.server", "tick", "ticks"); wrap(require "src.net.client", "tick", "ticks")
  wrap(love.graphics, "present", "present"); wrap(require "src.ui.audio", "play", "audio")
  local jumps, lastTick = { [0] = 0, 0, 0, 0 }, nil
  local S = require "src.net.server"; local C = require "src.net.client"
  local count = 0
  for _, m in ipairs { S, C } do local f = m.tick; m.tick = function(...) count = count + 1; return f(...) end end
  -- distance walked per frame by the local robot, compared with its speed
  local lx, ly, ldir, even, uneven, big = nil, nil, nil, 0, 0, 0
  D.walk = function()
    local s = require("src.scene").session
    local v = s and s:view()
    local p = v and v.players[s.me]
    if not (p and p.alive and p.speed) then lx = nil; return end
    if lx and p.moving and p.dir == ldir then
      local d, want = math.abs(p.x - lx) + math.abs(p.y - ly), (112 + 17 * p.speed) / 60
      if d > .01 then
        if math.abs(d - want) < want * .35 then even = even + 1 else uneven = uneven + 1 end
        if d > want * 2.5 then big = big + 1 end
      end
    end
    lx, ly, ldir = p.x, p.y, p.moving and p.dir or nil
  end
  D.sample = function(dt)
    D.walk()
    cur.dt = dt
    if D.playing then
      for k, v in pairs(cur) do all[k] = all[k] or {}; table.insert(all[k], v * 1000) end
      jumps[math.min(3, count)] = jumps[math.min(3, count)] + 1
    end
    for k in pairs(cur) do cur[k] = 0 end
    count = 0
  end
  D.report = function()
    for k, l in pairs(all) do
      table.sort(l)
      local sum = 0
      for _, v in ipairs(l) do sum = sum + v end
      print(("  %-9s avg %5.1f  p95 %5.1f  p99 %5.1f  max %5.1f ms"):format(k, sum / #l, l[math.ceil(#l * .95)], l[math.ceil(#l * .99)], l[#l]))
    end
    print(("  walking: even frames %d, uneven %d, jumps %d"):format(even, uneven, big))
    print(("  ticks per frame: 0 = %d, 1 = %d, 2 = %d, 3+ = %d"):format(jumps[0], jumps[1], jumps[2], jumps[3]))
  end
end

function D.start()
  if E "BL_FAST" then -- short "last alive" rounds
    local W = require "src.sim.world"
    W.SHRINK_AT, W.RING_TICKS = 240, 40
  end
  if E "BL_SHRINK" then require("src.sim.world").SHRINK_AT = tonumber(E "BL_SHRINK") end
  if E "BL_PROF" then D.profile() end
  love.audio.setVolume(tonumber(E "BL_VOL" or 1))
  -- time spent in our own code, without waiting for the screen refresh
  D.cost, D.high, D.slow = 0, 0, 0
  local up, dr = love.update, love.draw
  local a
  love.update = function(dt)
    if D.playing and dt > 1 / 40 then D.slow = D.slow + 1 end
    a = love.timer.getTime(); up(dt); a = love.timer.getTime() - a
  end
  love.draw = function()
    local b = love.timer.getTime(); dr(); b = love.timer.getTime() - b
    if D.playing then D.up, D.dr = (D.up or 0) + a, (D.dr or 0) + b; D.calls = love.graphics.getStats().drawcalls; D.cost = D.cost + a + b; D.high = math.max(D.high, a + b); D.pf = (D.pf or 0) + 1 end
  end
  if mode == "host" then
    require("src.scenes.menu").host { mode = E "BL_MODE", bots = tonumber(E "BL_BOTS" or 0), seed = tonumber(E "BL_SEED" or 11),
      size = tonumber(E "BL_SIZE" or 2), rounds = tonumber(E "BL_ROUNDS" or 3) }
  elseif mode == "join" then Scene.go("rooms")
  elseif mode == "edit" then Scene.go("edit", require "src.lang" "Seu nome", "DIEGO", "name", function() end)
  elseif mode ~= "menu" then Scene.go(mode) end
end
function D.update(dt)
  D.t, D.n = D.t + dt, D.n + 1
  if D.sample then D.sample(dt) end
  local s = Scene.session
  if mode == "join" and Scene.current.finder then
    local r = Scene.current.finder:list()[1]
    if r and D.t > tonumber(E "BL_WAIT" or 0) then require("src.scenes.rooms").join(r.ip, r.port) end
  end
  if s and s.isHost and D.t > 2 and not D.began and #s.state.slots >= players then D.began = true; s:startMatch() end
  if s and s.world then
    D.playing = s:view() and s:view().tick > 0
    if D.playing then D.frames, D.time = D.frames + 1, (D.time or 0) + dt end
    if E "BL_SPEED" and s.isHost then
      for id, p in pairs(s.world.players) do if not s.bots[id] then p.speed, p.shield = tonumber(E "BL_SPEED"), 99 end end
    end
    -- wander and plant now and then
    if D.n % 25 == 0 then
      for _, d in ipairs { "left", "right", "up", "down" } do Input.held["d" .. d] = nil end
      local d = ({ "left", "right", "up", "down" })[love.math.random(4)]
      Input.held["d" .. d] = d
    end
    if E "BL_BOMBS" and love.math.random() < .01 then Input.hit.a = true end
  end
  -- report phase changes, with a picture of each results screen
  local ph = s and s.state and s.state.phase
  if E "BL_EVENTS" and ph ~= D.ph then
    D.ph = ph
    print(("%s %.1fs phase %s winner %s"):format(E "BL_NAME", D.t, tostring(ph), s and s.state and s.state.winner or "-"))
    if ph == "match" then table.insert(shots, 1, D.t + .5) end
  end
  while shots[1] and D.t >= shots[1] do
    local name = (E "BL_NAME" or "dev") .. "-" .. (D.ph == "match" and "match" or shots[1]) .. ".png"
    table.remove(shots, 1)
    love.graphics.captureScreenshot(function(img)
      local f = assert(io.open((E "BL_OUT" or ".") .. "/" .. name, "wb"))
      f:write(img:encode("png"):getString()); f:close()
    end)
  end
  if D.t > tonumber(E "BL_QUIT" or 1e9) then
    local st = s and s.state
    print(("%s: scene ok, phase %s, players %d, corrections %s, fps %d, error %s"):format(E "BL_NAME" or "dev",
      st and st.phase or "-", st and #st.slots or 0, tostring(s and s.corrections), love.timer.getFPS(), tostring(Scene.current.msg)))
    if D.report then D.report() end
    if D.time then
      print(("  update %.1f ms, draw %.1f ms, draw calls %d, cpu %s"):format(D.up / D.pf * 1000, D.dr / D.pf * 1000, D.calls,
        ((io.open("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq") or { read = function() return "-" end }):read("*a"):gsub("%s", ""))))
      print(("  avg fps %.1f, frames over 25 ms: %d of %d, code per frame avg %.1f ms, max %.1f ms, rtt %s ms, pad %s"):format(
        D.frames / D.time, D.slow, D.frames, D.cost / D.pf * 1000, D.high * 1000,
        s and s.peer and s.peer:round_trip_time() or "-", tostring((love.joystick.getJoysticks()[1] or { isGamepad = function() return false end }):isGamepad())))
    end
    io.stdout:flush()
    love.event.quit()
  end
end
return D
