-- Small deterministic generator (Park-Miller), same result on every device.
local Rng = {}
Rng.__index = Rng

function Rng.new(seed)
  return setmetatable({ s = (math.floor(seed) % 2147483646) + 1 }, Rng)
end

function Rng:float()
  self.s = (self.s * 16807) % 2147483647
  return (self.s - 1) / 2147483646
end

-- integer in [a, b]
function Rng:int(a, b)
  return math.min(b, a + math.floor(self:float() * (b - a + 1)))
end

return Rng
