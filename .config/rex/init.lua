-- Rex config migrated from ~/.tmux.conf (prefix ctrl+b).

-- Pass ctrl+b through to programs that use it themselves.
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- Splits (~/.tmux.conf:37-38)
rex.bind("ctrl+b>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+b>-", "pane.split", { direction = "down" })

-- Pane focus without prefix (~/.tmux.conf:43-46)
rex.bind("ctrl+left", "pane.focus", { direction = "left" })
rex.bind("ctrl+right", "pane.focus", { direction = "right" })
rex.bind("ctrl+up", "pane.focus", { direction = "up" })
rex.bind("ctrl+down", "pane.focus", { direction = "down" })

-- Pane resize without prefix (~/.tmux.conf:49-52)
rex.bind("shift+left", "pane.resize", { amount = 2, direction = "left" })
rex.bind("shift+right", "pane.resize", { amount = 2, direction = "right" })
rex.bind("shift+up", "pane.resize", { amount = 2, direction = "up" })
rex.bind("shift+down", "pane.resize", { amount = 2, direction = "down" })
