-- CSP 按 manifest.ini 中的 FUNCTION_MAIN 调用这个函数。
local clicks = 0

function script.windowMain(dt)
  ui.text('欢迎使用 OpenShelf！')
  if ui.button('点一下') then
    clicks = clicks + 1
  end
  ui.sameLine()
  ui.text('点击次数 ' .. clicks)
end
