-- One active screen at a time, plus the room connection they share.
local Scene = { current = nil, session = nil }

function Scene.go(name, ...)
  if Scene.current and Scene.current.leave then Scene.current:leave() end
  Scene.current = require("src.scenes." .. name).new(...)
end
-- Leaves the room, if any.
function Scene.leave()
  if Scene.session then Scene.session:close(); Scene.session = nil end
  if Scene.announcer then Scene.announcer:close(); Scene.announcer = nil end
end
return Scene
