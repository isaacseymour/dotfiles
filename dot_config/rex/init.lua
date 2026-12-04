-- Rex config, migrated from tmux (~/.tmux.conf) and kitty (~/.config/kitty/kitty.conf).

-- tmux prefix: ctrl+b starts every prefixed sequence. Send ctrl+b itself with ctrl+b ctrl+b.
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- tmux: splits (~/.tmux.conf:25-27)
rex.bind("ctrl+b>-", "pane.split", { direction = "down" })
rex.bind("ctrl+b>\\", "pane.split", { direction = "right" })
rex.bind("ctrl+b>shift+\\", "pane.split", { direction = "right" })

-- tmux: resize without prefix (~/.tmux.conf:42-45)
rex.bind("shift+left", "pane.resize", { amount = 6, direction = "left" })
rex.bind("shift+right", "pane.resize", { amount = 6, direction = "right" })
rex.bind("shift+down", "pane.resize", { amount = 3, direction = "down" })
rex.bind("shift+up", "pane.resize", { amount = 3, direction = "up" })

-- tmux: reload config (~/.tmux.conf:96)
rex.bind("ctrl+b>r", "client.config.reload")

-- tmux: repeatable resize (~/.tmux.conf:108-111). ctrl+b ctrl+r enters repeat mode; enter or escape leaves.
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+b>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("ctrl+b>ctrl+shift+h", "pane.resize", { direction = "left" })
rex.bind("repeat/ctrl+shift+h", "pane.resize", { direction = "left" })
rex.bind("ctrl+b>ctrl+shift+j", "pane.resize", { direction = "down" })
rex.bind("repeat/ctrl+shift+j", "pane.resize", { direction = "down" })
rex.bind("ctrl+b>ctrl+shift+k", "pane.resize", { direction = "up" })
rex.bind("repeat/ctrl+shift+k", "pane.resize", { direction = "up" })
rex.bind("ctrl+b>ctrl+shift+l", "pane.resize", { direction = "right" })
rex.bind("repeat/ctrl+shift+l", "pane.resize", { direction = "right" })

-- kitty: toggle full screen (~/.config/kitty/kitty.conf:76)
rex.bind("cmd+enter", "client.window.fullscreen.toggle")
