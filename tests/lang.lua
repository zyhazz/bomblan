-- luajit tests/lang.lua. Every text used by the game has both translations.
package.path = "./?.lua;" .. package.path
local L = require "src.lang"
local bad, used = 0, 0
local function check(ok, msg) if not ok then bad = bad + 1; print("FAIL " .. msg) end end
local function marks(s) local t = {}; for m in s:gmatch("%%%a") do t[#t + 1] = m end; return table.concat(t) end

for pt, t in pairs(L.text) do
  check(#t == 2 and t[1] ~= "" and t[2] ~= "", "missing translation: " .. pt)
  for _, s in ipairs(t) do
    check(marks(s) == marks(pt), "placeholders differ: " .. pt .. " / " .. s)
    check(select(2, s:gsub("\n", "")) == select(2, pt:gsub("\n", "")), "lines differ: " .. pt)
  end
end
local function need(s, where) used = used + 1; s = s:gsub("\\n", "\n"); check(L.text[s], where .. ": no translation for '" .. s .. "'") end
for path in io.popen("find src -name '*.lua'"):lines() do
  if path ~= "src/lang.lua" then
    local src = io.open(path):read("*a")
    for s in src:gmatch('%f[%w]L ?%(?"([^"]*)"') do need(s, path) end
    -- messages kept in Portuguese and translated where they are drawn
    for _, p in ipairs { 'return nil, "([^"]*)"', 'reject%("([^"]*)"', 'fail%("([^"]*)"', 'self%.msg = "([^"]*)"' } do
      for s in src:gmatch(p) do need(s, path) end
    end
    -- accented text outside L is a forgotten string
    for line in src:gmatch("[^\n]+") do
      local rest = line:gsub('L ?%(?"[^"]*"', "")
      for s in rest:gmatch('"([^"]*[\195][^"]*)"') do need(s, path) end
    end
  end
end
check(used > 80, "only " .. used .. " texts found")
for _, m in ipairs(require("src.sim.map").SIZES) do need(m.name, "map") end

for s, want in pairs { ["Portuguese (BR)"] = "pt", ["Brazilian Portuguese"] = "pt", pt_BR = "pt", [""] = "pt", English = "en",
  ["en_US.UTF-8"] = "en", Spanish = "es", ["es_ES.UTF-8"] = "es", French = "en" } do
  check(L.detect(s) == want, "detect " .. s)
end
L.set("en"); check(L "Sair" == "Quit" and L "xyz" == "xyz" and L.room("Sala de ANA") == "ANA's room", "english")
check(L.who { bot = true, name = "Brasa" } == "Ember" and L.who { name = "Brasa" } == "Brasa", "only bots are translated")
L.set("es"); check(L.room("Sala de ANA") == "Sala de ANA" and L.step(1) == "pt" and L.step(-1) == "en", "spanish")
if bad > 0 then os.exit(1) end
print(("ok  %d texts used, all in 3 languages"):format(used))
