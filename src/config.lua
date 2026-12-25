-- Player preferences, saved between runs.
local Lang = require "src.lang"
local Config = { name = nil, swap = false, sound = true, music = true, ip = "192.168.000.000" }
local FILE = "config.txt"

-- Changes the language; an automatic name (JOGADOR42) follows it.
function Config.setLang(code)
  Lang.set(code)
  Config.lang = Lang.current
  for _, word in pairs(Lang.player) do
    local n = (Config.name or ""):match("^" .. word .. "(%d%d)$")
    if n then Config.name = Lang.player[Lang.current] .. n; break end
  end
end

function Config.load()
  Lang.set(Lang.detect(os.getenv("BL_LANG"))) -- language of the system, from the launcher
  for line in (love.filesystem.read(FILE) or ""):gmatch("[^\n]+") do
    local k, v = line:match("^(%w+)=(.*)$")
    if k == "name" and v ~= "" then Config.name = v
    elseif k == "lang" then Config.setLang(v)
    elseif k == "ip" and v:match("^%d%d%d%.%d%d%d%.%d%d%d%.%d%d%d$") then Config.ip = v
    elseif k == "swap" or k == "sound" or k == "music" then Config[k] = v == "true" end
  end
  Config.name = Config.name or (Lang.player[Lang.current] .. love.math.random(10, 99))
end
function Config.save()
  local out = {}
  -- the language is only kept once chosen; until then it follows the system
  for _, k in ipairs { "name", "lang", "ip", "swap", "sound", "music" } do
    if Config[k] ~= nil then out[#out + 1] = k .. "=" .. tostring(Config[k]) end
  end
  love.filesystem.write(FILE, table.concat(out, "\n"))
end
return Config
