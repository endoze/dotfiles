rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

rex.bind("ctrl+a>ctrl+h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>ctrl+j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>ctrl+k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>ctrl+l", "pane.focus", { direction = "right" })

rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+a>\\", "pane.split", { direction = "right" })
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })

rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("ctrl+a>r", "client.mode.enter", { name = "resize" })
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })

rex.bind("ctrl+a>k", "session.previous")
rex.bind("ctrl+a>j", "session.next")
rex.bind("ctrl+a>c", "session.new")
rex.bind("ctrl+a>u", "client.tab.next")

rex.bind("ctrl+a>shift+=", "pane.zoom")
rex.bind("ctrl+a>[", "pane.copy_mode.enter")

rex.bind("ctrl+k", "session.switch")
rex.bind("cmd+enter", "client.window.fullscreen.toggle")

--- Switches to the session labelled "factory" from anywhere, focusing its
--- "factory-tui" pane when one exists. Errors when no factory session exists.
rex.action{
  name  = "goto_factory",
  title = "Go to Factory",
  run   = function(ctx, args)
    local list, err = rex.call("session.list")
    if err ~= nil then error(err, 0) end
    for _, s in ipairs(list.sessions) do
      if s.label == "factory" then
        local blocks = rex.call("session.list_blocks", { session_id = s.session_id })
        for _, b in ipairs((blocks or {}).blocks or {}) do
          if b.label == "factory-tui" then
            rex.call("session.focus_block", { session_id = s.session_id, block_id = b.block_id })
          end
        end
        rex.client.queue("session.select", { session_id = s.session_id })
        return
      end
    end
    error("no session labelled factory", 0)
  end,
}

rex.bind("ctrl+a>f", "goto_factory")
