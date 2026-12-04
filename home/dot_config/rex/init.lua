-- https://www.superlogical.com/rex/docs/customize/configuration-file
--
-- The ctrl+s prefix keeps the tmux and zellij muscle memory. The ctrl+alt
-- chords reach the same action without the prefix.

rex.bind("ctrl+s>h", "pane.focus.left")
rex.bind("ctrl+alt+h", "pane.focus.left")
rex.bind("ctrl+s>j", "pane.focus.down")
rex.bind("ctrl+alt+j", "pane.focus.down")
rex.bind("ctrl+s>k", "pane.focus.up")
rex.bind("ctrl+alt+k", "pane.focus.up")
rex.bind("ctrl+s>l", "pane.focus.right")
rex.bind("ctrl+alt+l", "pane.focus.right")

rex.bind("ctrl+s>p", "client.tab.previous")
rex.bind("ctrl+alt+[", "client.tab.previous")
rex.bind("ctrl+s>n", "client.tab.next")
rex.bind("ctrl+alt+]", "client.tab.next")
rex.bind("ctrl+s>c", "client.tab.new")
rex.bind("ctrl+alt+c", "client.tab.new")

rex.bind("ctrl+s>v", "pane.split.right")
rex.bind("ctrl+alt+d", "pane.split.right")
rex.bind("ctrl+s>-", "pane.split.down")
rex.bind("ctrl+alt+shift+d", "pane.split.down")

rex.bind("ctrl+s>z", "pane.zoom")
rex.bind("ctrl+alt+z", "pane.zoom")

rex.bind("ctrl+s>s", "session.switch")

for i = 1, 9 do
  rex.bind("ctrl+s>" .. i, "client.tab.goto", { index = i })
end

-- Herdr ran lazygit in a 90% popup. Rex builds the same thing from a floating
-- layer. The pwd block method answers only when the shell reports its
-- directory, thus lazygit starts in the home directory without it.
rex.action({
  name = "lazygit_popup",
  title = "Lazygit",
  description = "Run lazygit in a floating pane",
  run = function(ctx)
    local pwd = rex.block.call(ctx.block_id, "com.superlogical.terminal.pwd")
    rex.session.new_layer({
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = "lazygit",
        options = { command = { "lazygit" }, cwd = pwd and pwd.path or nil },
      }),
    })
  end,
})
rex.bind("ctrl+s>alt+g", "lazygit_popup")
