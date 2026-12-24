function love.conf(t)
  t.identity = "bomblan"
  t.version = "11.5"
  t.window.title = "BombLAN"
  t.window.width, t.window.height = 640, 480
  t.window.resizable = os.getenv("BL_FULLSCREEN") == nil
  t.window.fullscreen = os.getenv("BL_FULLSCREEN") ~= nil
  t.window.vsync = 1
  t.modules.physics, t.modules.video, t.modules.touch = false, false, false
end
