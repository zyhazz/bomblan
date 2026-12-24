-- All art is drawn here, pixel by pixel, into a single 256x256 texture of
-- 16x16 cells. One texture means the whole map goes out in one draw call.
local S = { quads = {} }
local C = 16

S.colors = {
  { 0.93, 0.27, 0.27 }, { 0.25, 0.52, 0.96 }, { 0.30, 0.78, 0.36 }, { 0.98, 0.80, 0.18 },
  { 0.72, 0.38, 0.90 }, { 0.98, 0.55, 0.16 }, { 0.20, 0.80, 0.80 }, { 0.96, 0.50, 0.72 },
}

-- little robot: c = team colour, d = darker, l = lighter, k = outline,
-- v = visor, e = eyes, g/G = metal
local FRONT = {
  "......kk........",
  ".....kllk.......",
  "......kk........",
  "...kkkkkkkkkk...",
  "..klccccccccdk..",
  "..kckkkkkkkkdk..",
  "..kckvevvevkdk..",
  "..kckvevvevkdk..",
  "..kckkkkkkkkdk..",
  "..kccccccccddk..",
  "...kkkkkkkkkk...",
  "..kgkclccddkgk..",
  "..kgkcccdddkgk..",
}
local BACK = {
  "......kk........",
  ".....kllk.......",
  "......kk........",
  "...kkkkkkkkkk...",
  "..klccccccccdk..",
  "..kccccccccddk..",
  "..kcckkkkkcddk..",
  "..kcckgGgkcddk..",
  "..kcckkkkkcddk..",
  "..kccccccccddk..",
  "...kkkkkkkkkk...",
  "..kgkclccddkgk..",
  "..kgkcccdddkgk..",
}
local SIDE = {
  ".....kk.........",
  "....kllk........",
  ".....kk.........",
  "...kkkkkkkkkk...",
  "..klccccccccck..",
  "..kccckkkkkkkk..",
  "..kccckvvevvek..",
  "..kccckvvevvek..",
  "..kccckkkkkkkk..",
  "..kdccccccccdk..",
  "...kkkkkkkkkk...",
  "....kclkgkdk....",
  "....kcckgkdk....",
}
local LEGS = {
  { "...kkkkkkkkkk...", "...kGGk..kGGk...", "...kkkk..kkkk..." },
  { "...kkkkkkkkkk...", "...kGGk..kkkk...", "...kkkk........." },
  { "...kkkkkkkkkk...", "...kkkk..kGGk...", ".........kkkk..." },
}

function S.load()
  local img = love.image.newImageData(256, 256)
  local n = 0
  local rnd = love.math.newRandomGenerator(42)
  local function cell(name, fn)
    local ox, oy = (n % 16) * C, math.floor(n / 16) * C
    n = n + 1
    fn(function(x, y, r, g, b, a)
      if x >= 0 and y >= 0 and x < C and y < C then img:setPixel(ox + x, oy + y, r, g, b, a or 1) end
    end)
    S.quads[name] = { ox, oy }
  end
  local function each(fn) for y = 0, C - 1 do for x = 0, C - 1 do fn(x, y) end end end

  -- ground: two tones for a soft chequer, with a few pebbles
  for v = 1, 2 do
    cell("floor" .. v, function(px)
      local k = v == 1 and 0 or 0.018
      each(function(x, y)
        local j = rnd:random() < 0.06 and 0.035 or 0
        px(x, y, 0.27 + k + j, 0.40 + k + j, 0.33 + k + j)
      end)
    end)
  end
  local function block(px, base, hi, lo)
    each(function(x, y)
      local c = base
      if x == 0 or y == 0 then c = hi elseif x == 15 or y >= 14 then c = lo end
      px(x, y, c[1], c[2], c[3])
    end)
  end
  cell("wall", function(px)
    block(px, { .47, .50, .60 }, { .68, .71, .80 }, { .27, .29, .38 })
    for y = 4, 10 do for x = 4, 11 do px(x, y, .40, .43, .53) end end
    for x = 4, 11 do px(x, 4, .30, .32, .42); px(x, 10, .60, .63, .72) end
    for _, p in ipairs { { 2, 2 }, { 13, 2 }, { 2, 12 }, { 13, 12 } } do px(p[1], p[2], .30, .32, .42) end
  end)
  cell("crate", function(px)
    block(px, { .72, .49, .26 }, { .89, .68, .40 }, { .42, .26, .13 })
    for x = 1, 14 do px(x, 5, .50, .32, .16); px(x, 9, .50, .32, .16) end
    for k = 2, 12 do px(k + 1, k, .84, .62, .35); px(k + 2, k, .50, .32, .16) end
    for _, p in ipairs { { 2, 2 }, { 13, 2 }, { 2, 12 }, { 13, 12 } } do px(p[1], p[2], .95, .88, .65) end
  end)
  cell("shadow", function(px)
    each(function(x, y)
      local d = ((x - 7.5) / 6) ^ 2 + ((y - 13.5) / 2) ^ 2
      if d < 1 then px(x, y, 0, 0, 0, .35) end
    end)
  end)
  for f = 1, 3 do
    cell("bomb" .. f, function(px)
      local r = 4.7 + f * 0.6
      each(function(x, y)
        local d = math.sqrt((x - 7.5) ^ 2 + (y - 9) ^ 2)
        if d < r then
          if d > r - 1.1 then px(x, y, .05, .05, .09)
          elseif (x - 5.5) ^ 2 + (y - 6.8) ^ 2 < 2.2 then px(x, y, .85, .88, 1)
          else px(x, y, .17, .18, .27) end
        end
      end)
      px(8, 3, .75, .62, .42); px(9, 2, .75, .62, .42); px(8, 4, .4, .4, .5); px(7, 4, .4, .4, .5)
      px(10, 1, 1, .85, .3); px(10 + f % 2, f % 2, 1, .45, .15); px(9, 1, 1, .6, .2)
    end)
  end
  -- blast: 1 centre, 2 horizontal, 3 vertical, 4..7 tips; three heat levels
  for f = 1, 3 do
    local half = ({ 6.6, 5.2, 3 })[f]
    for kind = 1, 7 do
      cell("flame" .. kind .. f, function(px)
        each(function(x, y)
          local dx, dy = x - 7.5, y - 7.5
          local d
          if kind == 1 then d = math.min(math.abs(dx), math.abs(dy))
          elseif kind == 2 then d = math.abs(dy)
          elseif kind == 3 then d = math.abs(dx)
          else
            local along = kind == 4 and -dx or kind == 5 and dx or kind == 6 and -dy or dy
            local across = kind <= 5 and dy or dx
            d = along > 0 and math.sqrt(along ^ 2 + across ^ 2) or math.abs(across)
          end
          d = d + ((x * 7 + y * 5 + f * 3) % 4) * 0.25
          if d < half * .4 then px(x, y, 1, .98, .82)
          elseif d < half * .7 then px(x, y, 1, .82, .25)
          elseif d < half then px(x, y, .97, .42, .12) end
        end)
      end)
    end
  end
  local ICON = {
    { "................", "........w.......", ".......w........", ".....kkkk.......", "....kwkkkk......",
      "....kkkkkk......", "....kkkkkk......", ".....kkkk......." },
    { "................", ".......y........", "......yy........", ".....yyoy.......", ".....yooyy......",
      "....yoorooy.....", "....yorrroy.....", ".....yrrry......" },
    { "................", "......yyyy......", ".....yyyy.......", "....yyyyyy......", "......yyy.......",
      ".....yyy........", ".....yy.........", ".....y.........." },
    { "................", ".....rrr........", ".....rrr........", ".....rrr........", ".....rrrrrr.....",
      ".....rrrrrrr....", ".....wwwwwww....", "................" },
  }
  local IC = { w = { 1, 1, 1 }, k = { .1, .1, .16 }, y = { 1, .86, .25 }, o = { 1, .55, .15 }, r = { .9, .22, .2 } }
  local BG = { { .36, .62, .95 }, { .95, .68, .55 }, { .35, .72, .48 }, { .74, .60, .92 } }
  for k = 1, 4 do
    cell("item" .. k, function(px)
      local b = BG[k]
      each(function(x, y)
        if x > 0 and x < 15 and y > 0 and y < 15 then
          local edge = x == 1 or y == 1 or x == 14 or y == 14
          px(x, y, edge and 1 or b[1], edge and 1 or b[2], edge and 1 or b[3])
        end
      end)
      for y, row in ipairs(ICON[k]) do
        for x = 1, 16 do
          local c = IC[row:sub(x, x)]
          if c then px(x, y + 2, c[1], c[2], c[3]) end
        end
      end
    end)
  end
  cell("white", function(px) each(function(x, y) px(x, y, 1, 1, 1) end) end)

  local views = { down = FRONT, up = BACK, side = SIDE }
  for t, c in ipairs(S.colors) do
    local pal = { c = c, d = { c[1] * .68, c[2] * .68, c[3] * .68 },
      l = { c[1] * .5 + .5, c[2] * .5 + .5, c[3] * .5 + .5 }, k = { .07, .07, .12 }, v = { .10, .16, .24 },
      e = { .55, 1, .95 }, g = { .72, .75, .82 }, G = { .45, .48, .56 } }
    for view, body in pairs(views) do
      for f = 1, 3 do
        cell("p" .. t .. view .. f, function(px)
          for y = 1, 16 do
            local row = y <= 13 and body[y] or LEGS[f][y - 13]
            for x = 1, 16 do
              local q = pal[row:sub(x, x)]
              if q then px(x - 1, y - 1, q[1], q[2], q[3]) end
            end
          end
        end)
      end
    end
  end

  S.image = love.graphics.newImage(img)
  S.image:setFilter("nearest", "nearest")
  for k, q in pairs(S.quads) do S.quads[k] = love.graphics.newQuad(q[1], q[2], C, C, 256, 256) end
  S.fonts = { s = love.graphics.newFont(14), m = love.graphics.newFont(20), l = love.graphics.newFont(30), xl = love.graphics.newFont(56) }
end

function S.draw(name, x, y, k, flip)
  k = k or 2
  love.graphics.draw(S.image, S.quads[name], flip and x + C * k or x, y, 0, flip and -k or k, k)
end

local DIR = { "side", "side", "up", "down" }
function S.robot(id, dir, moving, x, y, k, time)
  local f = moving and ({ 2, 1, 3, 1 })[math.floor(time * 10) % 4 + 1] or 1
  S.draw("p" .. ((id - 1) % 8 + 1) .. DIR[dir] .. f, x, y, k, dir == 1)
end

function S.text(str, x, y, font, w, align, color)
  local g = love.graphics
  g.setFont(S.fonts[font or "m"])
  g.setColor(0, 0, 0, .7)
  g.printf(str, x + 1, y + 2, w or 640, align or "left")
  g.setColor(color or { 1, 1, 1 })
  g.printf(str, x, y, w or 640, align or "left")
  g.setColor(1, 1, 1)
end

return S
