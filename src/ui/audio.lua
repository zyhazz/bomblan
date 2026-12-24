-- Every sound is synthesised at start-up; there are no audio files.
local Config = require "src.config"
local A = { fx = {} }
local RATE = 22050
local sin, floor, exp, pi = math.sin, math.floor, math.exp, math.pi

local function make(secs, fn)
  local n = floor(secs * RATE)
  local d = love.sound.newSoundData(n, RATE, 16, 1)
  for i = 0, n - 1 do
    local v = fn(i / RATE, i / n)
    d:setSample(i, v > 1 and 1 or v < -1 and -1 or v)
  end
  return d
end
local function square(t, f) return (t * f) % 1 < 0.5 and 1 or -1 end
local function tri(t, f) return 4 * math.abs((t * f) % 1 - 0.5) - 1 end
local function notes(list, each, vol)
  return function(t, u)
    local f = list[math.min(#list, floor(t / each) + 1)]
    return square(t, f) * vol * (1 - u)
  end
end

local function music()
  local beat = 60 / 132 / 2
  local bass = { 45, 45, 41, 41, 48, 48, 43, 43 }
  local lead = {
    69, 0, 72, 0, 76, 0, 72, 74, 69, 0, 72, 0, 77, 76, 72, 0,
    67, 0, 72, 0, 76, 0, 79, 76, 74, 0, 71, 0, 67, 0, 71, 74,
  }
  local function hz(m) return 440 * 2 ^ ((m - 69) / 12) end
  local r = love.math.newRandomGenerator(3)
  return make(beat * 64, function(t)
    local s = floor(t / beat)
    local p = t / beat - s
    local note = lead[s % 32 + 1]
    if s >= 32 and s % 4 == 3 and note > 0 then note = note + 12 end
    local v = note > 0 and square(t, hz(note)) * 0.10 * (1 - p) or 0
    local b = bass[floor(s / 4) % 8 + 1] + (s % 2 == 1 and 12 or 0)
    v = v + tri(t, hz(b)) * 0.22 * (1 - p * .6)
    if s % 4 == 0 then v = v + sin(2 * pi * 60 * p * beat * (1 - p)) * .3 * (1 - p) end
    if s % 2 == 1 then v = v + (r:random() - .5) * .10 * exp(-p * 9) end
    return v
  end)
end

function A.load()
  if not love.audio then return end
  local r = love.math.newRandomGenerator(1)
  local low = 0
  local defs = {
    place = make(.12, function(t, u) return sin(2 * pi * (220 - 500 * t) * t) * .6 * (1 - u) end),
    boom = make(.65, function(t, u)
      low = low + ((r:random() * 2 - 1) - low) * (.35 * (1 - u) + .04)
      return low * 1.7 * (1 - u) ^ 1.6 + sin(2 * pi * 55 * t) * .35 * exp(-t * 7)
    end),
    pick = make(.22, notes({ 660, 880, 1320 }, .06, .3)),
    die = make(.5, function(t, u) return square(t, 500 - 700 * t) * .3 * (1 - u) end),
    spawn = make(.3, notes({ 330, 440, 660 }, .09, .25)),
    kick = make(.1, function(t, u) return square(t, 160 + 600 * t) * .3 * (1 - u) end),
    move = make(.05, function(t, u) return square(t, 520) * .15 * (1 - u) end),
    ok = make(.12, notes({ 520, 780 }, .05, .22)),
    beep = make(.15, function(t, u) return square(t, 440) * .25 * (1 - u) end),
    go = make(.4, function(t, u) return square(t, 880) * .25 * (1 - u) end),
    hurry = make(.9, function(t) return square(t, floor(t * 8) % 2 == 0 and 700 or 520) * .25 end),
    win = make(.9, notes({ 523, 659, 784, 1047, 784, 1047 }, .13, .28)),
  }
  for k, d in pairs(defs) do
    A.fx[k] = {}
    for i = 1, k == "boom" and 5 or 2 do A.fx[k][i] = love.audio.newSource(d) end
  end
  A.song = love.audio.newSource(music())
  A.song:setLooping(true)
  A.song:setVolume(.55)
end

function A.play(name, vol)
  local set = A.fx[name]
  if not set or not Config.sound or (vol and vol <= 0.02) then return end
  local s = set[1]
  for _, c in ipairs(set) do if not c:isPlaying() then s = c; break end end
  s:stop()
  s:setVolume(vol or 1)
  s:play()
end

function A.update()
  if not A.song then return end
  local want = Config.music
  if want and not A.song:isPlaying() then A.song:play() elseif not want and A.song:isPlaying() then A.song:stop() end
end

return A
