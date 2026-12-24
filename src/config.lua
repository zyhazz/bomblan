-- Player preferences, saved between runs.
local Config = { name = nil, swap = false, sound = true, music = true, ip = "192.168.000.000" }
local FILE = "config.txt"

function Config.load()
  for line in (love.filesystem.read(FILE) or ""):gmatch("[^\n]+") do
    local k, v = line:match("^(%w+)=(.*)$")
    if k == "name" and v ~= "" then Config.name = v
    elseif k == "ip" and v:match("^%d%d%d%.%d%d%d%.%d%d%d%.%d%d%d$") then Config.ip = v
    elseif k == "swap" or k == "sound" or k == "music" then Config[k] = v == "true" end
  end
  Config.name = Config.name or ("JOGADOR" .. love.math.random(10, 99))
end
function Config.save()
  local out = {}
  for _, k in ipairs { "name", "ip", "swap", "sound", "music" } do out[#out + 1] = k .. "=" .. tostring(Config[k]) end
  love.filesystem.write(FILE, table.concat(out, "\n"))
end
return Config
