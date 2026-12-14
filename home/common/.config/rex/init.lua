-- Migrated from ~/.tmux.conf (prefix ctrl+b), plus tmux's own default bindings

-- The first action defined here to run after this file loads sends my settings first (see
-- "My settings" near the end). settings_once is set there; if Rex won't let rex.action be
-- wrapped, the actions are defined as they are and only that is lost
-- tree_restore, set with the tree mode (C-b w), puts the tab layout back as it was before the
-- tree opened, and runs first in every action here that isn't the tree's own. Neither runs
-- in another host's session, where the app doesn't carry out what they ask.
local settings_once, tree_restore

-- Sets $rex to the rex CLI on this server
local find_rex = [[
rex=${REX_BIN_DIR:+$REX_BIN_DIR/rex}
[ -x "$rex" ] || rex=$(command -v rex 2>/dev/null) || rex=
[ -x "$rex" ] || rex="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
]]

-- Appends MSG to ~/.cache/rex/tree.log, for when an action here can't do what it was asked
local function note(msg)
  local f = io.open(os.getenv("HOME") .. "/.cache/rex/tree.log", "a")
  if f then
    f:write(os.date("%Y-%m-%d %H:%M:%S ") .. msg .. "\n")
    f:close()
  end
end

-- This server's host_id, from its state directory, or nil if it can't be found
local own_host_id
do
  local home = os.getenv("HOME") or ""
  for _, dir in ipairs({ home .. "/Library/Application Support/rex", (os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")) .. "/rex",
                         (os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")) .. "/rex" }) do
    local f = io.open(dir .. "/host-id", "r")
    if f then
      own_host_id = f:read("*a"):match("([%w%-]+)")
      f:close()
      break
    end
  end
end

-- Sessions known to be another host's (true) or this server's (false)
local session_away = {}

-- Whether CTX is in another host's session: whether the server the session's calls reach
-- reports a host_id other than this server's, as Rex's API says to tell. Asked once per session
local function in_other_host(ctx)
  if not (ctx and ctx.server and ctx.server ~= "" and ctx.session_id and own_host_id) then
    return false
  end
  if session_away[ctx.session_id] == nil then
    local ok, status = pcall(rex.call, "server.status")
    local id = ok and type(status) == "table" and status.host_id
    session_away[ctx.session_id] = id ~= nil and id ~= own_host_id
    if id == nil then
      note("server.status gave no host_id in " .. tostring(ctx.server) .. ": " .. tostring(ok and "no host_id" or status))
    end
  end
  return session_away[ctx.session_id]
end

do
  local define = rex.action
  pcall(function()
    rex.action = function(t)
      local run = t.run
      if type(run) == "function" and t.name ~= "apply_my_settings" and t.name ~= "tmux_reload_config" then
        local own = t.name:sub(1, 5) == "tree_"
        t.run = function(ctx, args)
          if not in_other_host(ctx) then
            if settings_once then
              pcall(settings_once, ctx)
            end
            if tree_restore and not own then
              pcall(tree_restore, ctx)
            end
          end
          return run(ctx, args)
        end
      end
      return define(t)
    end
  end)
end

-- Let programs that use the prefix themselves still receive it
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- Repeat mode stands in for tmux's bind -r: a repeatable binding enters it, and its keys
-- then work without the prefix until enter or escape (Rex has no repeat-time timeout)
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+b>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

rex.action{
  name = "tmux_resize_repeat",
  title = "Resize Pane and Repeat",
  args = { direction = "string", amount = "number" },
  run = function(ctx, args)
    rex.client.queue("pane.resize", { direction = args.direction, amount = args.amount })
    rex.client.queue("client.mode.enter", { name = "repeat" })
  end,
}

rex.action{
  name = "tmux_focus_repeat",
  title = "Focus Pane and Repeat",
  args = { direction = "string" },
  run = function(ctx, args)
    rex.client.queue("pane.focus", { direction = args.direction })
    rex.client.queue("client.mode.enter", { name = "repeat" })
  end,
}

rex.action{
  name = "tmux_copy_mode_page_up",
  title = "Copy Mode, Page Up",
  run = function(ctx, args)
    rex.client.queue("pane.copy_mode.enter", {})
    rex.client.queue("pane.copy_mode.move", { to = "page_up" })
  end,
}

-- Enters copy mode and starts a search of the scrollback, towards DIRECTION: "backward" (up)
-- or "forward" (down)
rex.action{
  name = "tmux_search",
  title = "Search Scrollback",
  args = { direction = "string" },
  run = function(ctx, args)
    rex.client.queue("pane.copy_mode.enter", {})
    rex.client.queue("pane.copy_mode.search", { direction = args.direction })
  end,
}
rex.bind("ctrl+b>/", "tmux_search", { direction = "backward" })
rex.bind("ctrl+b>shift+/", "tmux_search", { direction = "forward" })

-- Pane focus (~/.tmux.conf:23-26)
rex.bind("ctrl+b>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+b>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+b>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+b>l", "pane.focus", { direction = "right" })

-- Pane resize (~/.tmux.conf:29-32, bind -r)
rex.bind("ctrl+b>ctrl+h", "tmux_resize_repeat", { amount = 2, direction = "left" })
rex.bind("ctrl+b>ctrl+j", "tmux_resize_repeat", { amount = 2, direction = "down" })
rex.bind("ctrl+b>ctrl+k", "tmux_resize_repeat", { amount = 2, direction = "up" })
rex.bind("ctrl+b>ctrl+l", "tmux_resize_repeat", { amount = 2, direction = "right" })
rex.bind("repeat/ctrl+h", "pane.resize", { amount = 2, direction = "left" })
rex.bind("repeat/ctrl+j", "pane.resize", { amount = 2, direction = "down" })
rex.bind("repeat/ctrl+k", "pane.resize", { amount = 2, direction = "up" })
rex.bind("repeat/ctrl+l", "pane.resize", { amount = 2, direction = "right" })

-- Tabs (~/.tmux.conf:35-36)
rex.bind("ctrl+b>ctrl+p", "client.tab.previous")
rex.bind("ctrl+b>ctrl+n", "client.tab.next")

-- Splits (~/.tmux.conf:41-42)
rex.bind("ctrl+b>v", "pane.split", { direction = "right" })
rex.bind("ctrl+b>x", "pane.split", { direction = "down" })

-- Swap pane with its neighbour (~/.tmux.conf:48-51)
rex.bind("ctrl+b>shift+h", "pane.move", { direction = "left" })
rex.bind("ctrl+b>shift+j", "pane.move", { direction = "down" })
rex.bind("ctrl+b>shift+k", "pane.move", { direction = "up" })
rex.bind("ctrl+b>shift+l", "pane.move", { direction = "right" })

-- New tab (~/.tmux.conf:63); Rex opens it in the current pane's directory
rex.bind("ctrl+b>c", "client.tab.new")

-- SSH into a new tab named after the host (~/.tmux.conf:66)
rex.action{
  name = "tmux_ssh",
  title = "ssh",
  run = function(ctx, args)
    local host = rex.ui.input{ title = "ssh:", placeholder = "host", confirm = "Connect" }
    if host == nil or host == "" then
      return
    end
    rex.session.new_window{
      window_label = host,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = host,
        options = { command = { "ssh", host } },
      },
    }
  end,
}
rex.bind("ctrl+b>shift+s", "tmux_ssh")

-- Move the tab left or right, repeatable (~/.tmux.conf:54-55)
rex.action{
  name = "tmux_tab_move_repeat",
  title = "Move Tab and Repeat",
  args = { direction = "string" },
  run = function(ctx, args)
    rex.client.queue("client.tab.move", { direction = args.direction })
    rex.client.queue("client.mode.enter", { name = "repeat" })
  end,
}
rex.bind("ctrl+b>shift+,", "tmux_tab_move_repeat", { direction = "backward" })
rex.bind("ctrl+b>shift+.", "tmux_tab_move_repeat", { direction = "forward" })
rex.bind("repeat/shift+,", "client.tab.move", { direction = "backward" })
rex.bind("repeat/shift+.", "client.tab.move", { direction = "forward" })

-- Join pane (~/.tmux.conf:60): Rex moves this pane into a tab you pick, so after C-b !
-- go to the broken-out tab and press C-b @ to send it back
rex.bind("ctrl+b>shift+2", "pane.move_to_tab")

-- Reload config (~/.tmux.conf:69): tmux_reload_config, near the end, which also puts my
-- settings back

-- tmux defaults: sessions
rex.bind("ctrl+b>s", "session.switch")

-- find-window (C-b f) lists this server's sessions with their tabs in Rex's picker, to filter
-- by typing. choose-tree (C-b w) is the sidebar tree further down.

-- A tab's name: its label, or for an unnamed tab its program and folder
local function tab_name(session_id, window, index)
  if window.label and not window.label:match("^Window %x+$") then
    return window.label
  end
  local ok, proc = pcall(rex.block.call, "com.superlogical.terminal", "process",
    { session_id = session_id, block_id = window.focused_block_id })
  local fg = ok and proc and proc.foreground
  if not fg then
    return "tab " .. index
  end
  local dir = (fg.cwd or ""):match("([^/]+)/?$") or "~"
  if fg.cwd == os.getenv("HOME") then
    dir = "~"
  end
  return fg.name .. " · " .. dir
end

-- This server's sessions: { id, label, current, active, tabs = { { id, name } } }.
-- session.view reads a session without attaching to it.
local function session_tree(ctx)
  local tree = {}
  local list = rex.call("session.list")
  for _, s in ipairs(list and list.sessions or {}) do
    local ok, view = pcall(rex.call, "session.view", { session_id = s.session_id })
    if ok and view and view.windows then
      local entry = {
        id = s.session_id,
        label = s.label,
        current = s.session_id == ctx.session_id,
        active = view.active_window_id or "",
        tabs = {},
      }
      for i, w in ipairs(view.windows) do
        entry.tabs[i] = { id = w.window_id, name = tab_name(s.session_id, w, i) }
      end
      tree[#tree + 1] = entry
    end
  end
  return tree
end

-- choose-tree (C-b w): the vertical-tabs sidebar is the tree, and the tree mode gives it vim
-- keys. Moving goes there at once, and the sidebar follows.
--   j/k next/previous tab, on into the next/previous session at the ends, h/l fold/unfold
--   the session, o fold the others, </> move the tab, r/R rename tab/session (staying in the
--   tree), x then y close the session and X then y the tab (any other key cancels),
--   ctrl+c leave as things are: Rex's own actions, which work in every host's sessions.
--   enter/escape/q leave and put the tab layout back, and C-b w opens it: actions of this
--   file that ask nothing of another host, so they run in every host's sessions, though there
--   the app may not carry them out.
--   J/K swap the session down/up, 1-9 go to that session and leave, O unfold all, n new
--   session, N new session on a host, H switch host (these three leave the tree and put the
--   tab layout back first): actions of this file that do nothing in another host's session.
-- While the tree is open this host's first nine sessions are labelled "N · name", N being
-- what jumps to them. The sidebar exists only with vertical tabs, so C-b w switches to them
-- if they aren't showing. Leaving puts back the labels and whichever layout was showing when
-- the tree opened; if that can't happen (ctrl+c, or another host's session) the next action
-- of this file in this host's sessions does it first.
rex.mode("tree", { exclusive = true })

-- Where the tab layout the app had when the tree opened is kept until it's put back. A file,
-- so a config reload in between doesn't lose it
local tree_layout_file = os.getenv("HOME") .. "/.cache/rex/tree-layout"

-- The layout kept when the tree opened, "horizontal" or "vertical", or nil if none is kept
local function tree_before()
  local f = io.open(tree_layout_file, "r")
  if not f then
    return nil
  end
  local v = f:read("*a"):match("(%a+)")
  f:close()
  return v
end

-- Keeps LAYOUT as the one to put back, or forgets it when LAYOUT is nil
local function set_tree_before(layout)
  if not layout then
    os.remove(tree_layout_file)
    return
  end
  local f = io.open(tree_layout_file, "w")
  if not f then
    pcall(rex.exec, { "/bin/mkdir", "-p", os.getenv("HOME") .. "/.cache/rex" })
    f = io.open(tree_layout_file, "w")
  end
  if f then
    f:write(layout)
    f:close()
  end
end

-- The app's tab layout as its preferences hold it, "horizontal" or "vertical", or nil where
-- they can't be read (a server that isn't on the app's Mac)
local function tab_layout()
  local ok, out = pcall(rex.exec, { "/usr/bin/defaults", "read", "com.superlogical.rex", "Workspace.tabStyle" })
  if type(out) == "table" then
    out = out.stdout
  end
  return ok and tostring(out or ""):match("(%a+)") or nil
end

-- A session label without the "N · " the tree puts in front of it
local function unnumbered(label)
  return (tostring(label or ""):gsub("^%d · ", ""))
end

-- Sets this server's session labels to "N · label" for the first nine (WITH true), or takes
-- the numbers off again (WITH false), so the sidebar shows what 1-9 jump to
local function number_sessions(with)
  local ok, list = pcall(rex.call, "session.list")
  for i, s in ipairs(ok and type(list) == "table" and list.sessions or {}) do
    local want = unnumbered(s.label)
    if with and i <= 9 then
      want = i .. " · " .. want
    end
    if want ~= s.label then
      local done, err = pcall(rex.call, "session.set_label", { session_id = s.session_id, label = want })
      if not done then
        note("number_sessions: set_label failed: " .. tostring(err))
      end
    end
  end
end

-- Puts the tab layout back as it was when the tree opened, if the tree changed it, and takes
-- the numbers off this server's session labels. In another host's session, where the app may
-- not carry it out, the kept layout stays kept and the labels stay numbered, so the next
-- action of this file in this host's sessions does both
tree_restore = function(ctx)
  if not in_other_host(ctx) then
    number_sessions(false)
  end
  local before = tree_before()
  if not before then
    return
  end
  if not in_other_host(ctx) then
    set_tree_before(nil)
  end
  local now = tab_layout()
  if (now and now ~= before) or (not now and before ~= "vertical") then
    rex.client.queue("client.tab_style.toggle", {})
  end
end

-- Runs the rex CLI with ARGS: ok, its output, and its error text
local function tree_rex(...)
  local ok, out, err, code = pcall(rex.exec, { "/bin/sh", "-c", find_rex .. 'exec "$rex" "$@"', "sh", ... })
  if not ok then
    return false, "", tostring(out)
  end
  if type(out) == "table" then
    out, err, code = out.stdout, out.stderr, out.exit_code or out.code
  end
  local done = code == nil or code == 0
  return done, tostring(out or ""), tostring(err or "")
end

-- Defines a tree action like rex.action, that does nothing in another host's session, where
-- the app doesn't carry out what the action asks of it
local function tree_action(t)
  local run = t.run
  t.run = function(ctx, args)
    if in_other_host(ctx) then
      note(t.name .. ": skipped, in " .. tostring(ctx.server) .. "'s session")
      return
    end
    return run(ctx, args)
  end
  rex.action(t)
end

-- Shows the sidebar and enters the tree mode. Like tree_leave it runs in every host's
-- session: it asks nothing of another host, so it can't hang there
rex.action{
  name = "tree_enter",
  title = "choose-tree (sidebar)",
  run = function(ctx, args)
    if not in_other_host(ctx) then
      number_sessions(true)
    end
    local now = tab_layout() or "horizontal"
    if not tree_before() then
      set_tree_before(now)
    end
    if now ~= "vertical" then
      rex.client.queue("client.tab_style.toggle", {})
    end
    rex.client.queue("client.mode.enter", { name = "tree" })
  end,
}
rex.bind("ctrl+b>w", "tree_enter")

-- Leaves the tree mode and puts the tab layout back as it was when the tree opened
rex.action{
  name = "tree_leave",
  title = "Leave Tree Mode",
  run = function(ctx, args)
    rex.client.queue("client.mode.exit", {})
    tree_restore(ctx)
  end,
}

-- Leaves the tree mode, puts the tab layout back, then performs ACTION
tree_action{
  name = "tree_leave_then",
  title = "Leave Tree Mode and Run",
  args = { action = "string" },
  run = function(ctx, args)
    rex.client.queue("client.mode.exit", {})
    tree_restore(ctx)
    rex.client.queue(args.action, {})
  end,
}

-- Goes to this server's INDEXth session, the one the tree numbered INDEX, and leaves the tree
tree_action{
  name = "tree_session_index",
  title = "Go to Session by Number",
  args = { index = "number" },
  run = function(ctx, args)
    local ok, list = pcall(rex.call, "session.list")
    local s = ok and type(list) == "table" and list.sessions and list.sessions[args.index]
    if not s then
      return
    end
    rex.client.queue("session.select", { session_id = s.session_id })
    rex.client.queue("client.mode.exit", {})
    tree_restore(ctx)
  end,
}

-- Swaps the current session with the one below (STEP 1) or above (STEP -1) on this server
tree_action{
  name = "tree_session_move",
  title = "Swap Session",
  args = { step = "number" },
  run = function(ctx, args)
    local list = rex.call("session.list")
    local sessions = list and list.sessions or {}
    for i, s in ipairs(sessions) do
      local other = s.session_id == ctx.session_id and sessions[i + args.step]
      if other then
        tree_rex("session", "move", s.session_id, args.step > 0 and "--after" or "--before", other.session_id)
        number_sessions(true)
        return
      end
    end
  end,
}

-- Unfolds every session of this server in the sidebar, by ID, staying where it is
tree_action{
  name = "tree_expand_all",
  title = "Unfold All Sessions",
  run = function(ctx, args)
    local ok, list = pcall(rex.call, "session.list")
    for _, s in ipairs(ok and type(list) == "table" and list.sessions or {}) do
      rex.client.queue("session.expand", { session_id = s.session_id })
    end
  end,
}

rex.bind("tree/j", "client.tab.next")
rex.bind("tree/k", "client.tab.previous")
rex.bind("tree/h", "session.collapse")
rex.bind("tree/l", "session.expand")
rex.bind("tree/o", "session.collapse_others")
rex.bind("tree/shift+o", "tree_expand_all")
rex.bind("tree/shift+j", "tree_session_move", { step = 1 })
rex.bind("tree/shift+k", "tree_session_move", { step = -1 })
rex.bind("tree/shift+,", "client.tab.move", { direction = "backward" })
rex.bind("tree/shift+.", "client.tab.move", { direction = "forward" })
for i = 1, 9 do
  rex.bind("tree/" .. i, "tree_session_index", { index = i })
end
rex.bind("tree/r", "client.tab.rename")
rex.bind("tree/shift+r", "session.rename")
rex.bind("tree/x>y", "session.close")
rex.bind("tree/shift+x>y", "client.tab.close")
rex.bind("tree/n", "tree_leave_then", { action = "session.new" })
rex.bind("tree/shift+n", "tree_leave_then", { action = "session.new.on_host" })
rex.bind("tree/shift+h", "tree_leave_then", { action = "client.host.switch" })
rex.bind("tree/enter", "tree_leave")
rex.bind("tree/escape", "tree_leave")
rex.bind("tree/q", "tree_leave")
rex.bind("tree/ctrl+c", "client.mode.exit")
-- Switch host without going through the menu: Rex's own dialog, on the client that pressed it
rex.bind("ctrl+b>shift+w", "client.host.switch")

rex.action{
  name = "tmux_find_window",
  title = "find-window",
  run = function(ctx, args)
    local items = {}
    for _, s in ipairs(session_tree(ctx)) do
      -- a session's row goes to its active tab; s and t keep its id apart from that tab's
      items[#items + 1] = { id = "s|" .. s.id .. "|" .. s.active, title = s.label, icon = s.current and "star" or "folder" }
      for i, tab in ipairs(s.tabs) do
        items[#items + 1] = {
          id = "t|" .. s.id .. "|" .. tab.id,
          title = "  " .. i .. " " .. tab.name .. (tab.id == s.active and " *" or ""),
        }
      end
    end
    local choice = rex.ui.pick{ title = "find-window", placeholder = "Filter sessions and tabs", items = items }
    if not choice then
      return
    end
    local session_id, window_id = choice:match("^[st]|([^|]*)|([^|]*)$")
    if session_id then
      local opts = { session_id = session_id }
      if window_id ~= "" then
        opts.window_id = window_id
      end
      rex.client.queue("session.select", opts)
    end
  end,
}
rex.bind("ctrl+b>f", "tmux_find_window")
rex.bind("ctrl+b>shift+4", "session.rename")
rex.bind("ctrl+b>shift+9", "session.previous")
rex.bind("ctrl+b>shift+0", "session.next")

-- Sessions mode (C-b C-s): j/k go down and up the sessions, h/l through the session's
-- tabs, r renames the session, enter or escape leaves
rex.action{
  name = "sessions_rename",
  title = "Rename Session and Leave Sessions Mode",
  run = function(ctx, args)
    rex.client.queue("client.mode.exit", {})
    rex.client.queue("session.rename", {})
  end,
}
rex.mode("sessions", { exclusive = true })
rex.bind("ctrl+b>ctrl+s", "client.mode.enter", { name = "sessions" })
rex.bind("sessions/j", "session.next")
rex.bind("sessions/k", "session.previous")
rex.bind("sessions/h", "client.tab.previous")
rex.bind("sessions/l", "client.tab.next")
rex.bind("sessions/r", "sessions_rename")
rex.bind("sessions/enter", "client.mode.exit")
rex.bind("sessions/escape", "client.mode.exit")

-- tmux defaults: windows (Rex tabs); base-index is 1
rex.bind("ctrl+b>n", "client.tab.next")
rex.bind("ctrl+b>p", "client.tab.previous")
rex.bind("ctrl+b>,", "client.tab.rename")
rex.bind("ctrl+b>shift+7", "client.tab.close")
for i = 1, 9 do
  rex.bind("ctrl+b>" .. i, "client.tab.goto", { index = i })
end

-- tmux defaults: panes
rex.bind("ctrl+b>o", "pane.focus_next")
-- Last pane (tmux's C-b ;): the pane of this tab that had focus before this one, from the
-- server's focus history, which records every focus move. Pressed again, it goes back, as
-- tmux's does. (Rex's own pane.focus_back.in_tab went in build 2116.)
rex.action{
  name = "tmux_last_pane",
  title = "last-pane",
  run = function(ctx, args)
    local ok, view = pcall(rex.call, "session.view", { session_id = ctx.session_id })
    local window = ok and type(view) == "table" and view.active_window_id
    if window then
      pcall(rex.call, "focus_history.reverse", { window_id = window })
    end
  end,
}
rex.bind("ctrl+b>;", "tmux_last_pane")
rex.bind("ctrl+b>z", "pane.zoom")
rex.bind("ctrl+b>shift+1", "pane.move_to_new_tab")
rex.bind("ctrl+b>shift+e", "pane.balance")

-- tmux defaults: repeatable focus and resize (bind -r)
for _, d in ipairs({ "left", "right", "up", "down" }) do
  rex.bind("ctrl+b>" .. d, "tmux_focus_repeat", { direction = d })
  rex.bind("repeat/" .. d, "pane.focus", { direction = d })
  rex.bind("ctrl+b>ctrl+" .. d, "tmux_resize_repeat", { amount = 1, direction = d })
  rex.bind("repeat/ctrl+" .. d, "pane.resize", { amount = 1, direction = d })
  rex.bind("ctrl+b>alt+" .. d, "tmux_resize_repeat", { amount = 5, direction = d })
  rex.bind("repeat/alt+" .. d, "pane.resize", { amount = 5, direction = d })
end

-- tmux defaults: copy mode and paste
rex.bind("ctrl+b>[", "pane.copy_mode.enter")
rex.bind("ctrl+b>pageup", "tmux_copy_mode_page_up")
rex.bind("ctrl+b>]", "pane.paste")

-- tmux's command prompt (C-b :): the closest Rex has is the command palette
rex.bind("ctrl+b>shift+;", "client.palette.toggle")

-- tmux command names for the palette: tmux's windows are Rex tabs, so new-window opens a
-- tab, not a macOS window (Rex's "New Window")
rex.action{
  name = "tmux_new_window",
  title = "new-window",
  run = function(ctx, args)
    rex.client.queue("client.tab.new", {})
  end,
}

rex.action{
  name = "tmux_new_session",
  title = "new-session",
  run = function(ctx, args)
    rex.client.queue("session.new", {})
  end,
}

-- tmux's short name for new-session, so "new" in the palette matches it exactly and it
-- comes above Rex's New Window and New Tab
rex.action{
  name = "tmux_new",
  title = "new",
  run = function(ctx, args)
    rex.client.queue("session.new", {})
  end,
}

rex.action{
  name = "tmux_kill_session",
  title = "kill-session",
  run = function(ctx, args)
    rex.client.queue("session.close", {})
  end,
}
rex.bind("ctrl+b>shift+x", "tmux_kill_session")

rex.action{
  name = "tmux_kill_window",
  title = "kill-window",
  run = function(ctx, args)
    rex.client.queue("client.tab.close", {})
  end,
}

-- Per-OS settings from ~/.config/rex/local.lua, which the dotfiles keep in an OS layer
-- (common@macos sets Homebrew's fish). Without one, nothing OS-specific is set.
local machine = {}
do
  local path = os.getenv("HOME") .. "/.config/rex/local.lua"
  local f = io.open(path, "r")
  if f then
    f:close()
    machine = dofile(path) or {}
  end
end

-- My settings. Rex can't hold app settings in init.lua or run anything when it loads, only an
-- action can send settings to the app, and reloading the config puts some of them, such as
-- the font size, back to Rex's defaults. So they're sent again by C-b r itself, right after
-- the reload, and by the first of my actions after any load of this file (C-b w, C-b f,
-- C-b ; ...), which also covers a new machine and a reload made some other way. The theme is
-- imported only when this device hasn't had this theme file yet (kept in
-- ~/.cache/rex/theme-DEVICE). "apply-my-settings" (C-b :) sends everything, theme included.
-- The theme file and shell are paths on this server's machine, which only the Mac app can
-- use when the server is the Mac itself; a Linux server starts the account's login shell,
-- so set that with chsh there.
local function on_macos()
  local f = io.open("/System/Library/CoreServices/SystemVersion.plist", "r")
  if f then
    f:close()
    return true
  end
  return false
end

local my_settings = {}
local function setting(action, args)
  my_settings[#my_settings + 1] = { action, args }
end
if on_macos() and machine.fish then
  setting("client.setting.terminal.shell.command", { value = machine.fish })
end
setting("client.setting.interface.toolbar.auto_hide_toolbar", { value = "always_show" })
setting("client.setting.developer.experimental.new_quick_switcher", { value = true })
setting("client.setting.terminal.typography.size", { value = 10.5 })
-- Text pinned to the bottom of each pane, so nvim's statusline sits on the edge, with the
-- leftover strip in the program's background colour
setting("client.setting.developer.experimental.terminal_anchor", { value = "bottom" })
setting("client.setting.interface.pane_padding.color", { value = "always" })
-- A pink border on the focused pane instead of dimming the others, as tmux's
-- pane-active-border-style fg=#f5bde6 (magenta is Catppuccin pink in the theme)
setting("client.setting.interface.active_panes.active_border", { value = true })
setting("client.setting.interface.active_panes.active_border_color", { value = "magenta" })
setting("client.setting.interface.active_panes.active_border_opacity", { value = 100 }) -- a percentage
setting("client.setting.interface.active_panes.active_border_animation", { value = "off" })
setting("client.setting.interface.active_panes.fade", { value = "off" })
setting("client.setting.interface.active_panes.inactive_window", { value = false })

local theme_path = os.getenv("HOME") .. "/.config/rex/themes/Catppuccin Mocha"
local theme_text
do
  local f = on_macos() and io.open(theme_path, "r")
  if f then
    theme_text = f:read("*a")
    f:close()
  end
end

-- Where a device's last imported theme is kept: by the app's label, so each device has its own
local function theme_file(ctx)
  local device = "app"
  local ok, list = pcall(rex.call, "client.list")
  if ok and type(list) == "table" then
    for _, c in ipairs(list.clients or {}) do
      if c.client_id == ctx.client_id and c.info and c.info.label then
        device = c.info.label
      end
    end
  end
  return os.getenv("HOME") .. "/.cache/rex/theme-" .. device:gsub("[^%w%-]", "_")
end

-- client.theme.import reads a path on the app's machine, so only an app on this server's own
-- machine (connected over the local Unix socket, as a Mac app) can import the theme file. An
-- app reaching this server from elsewhere (the phone, another Mac over ssh://) would fail it,
-- and one failed queued action stops the ones after it, so it isn't sent to those; pick
-- Catppuccin Mocha once in that app's own Settings > Themes instead
local function app_is_local(ctx)
  local ok, list = pcall(rex.call, "client.list")
  if ok and type(list) == "table" then
    for _, c in ipairs(list.clients or {}) do
      if c.client_id == ctx.client_id then
        local p, info = c.principal or {}, c.info or {}
        return p.transport == "unix" and info.platform == "macos"
      end
    end
  end
  return false
end

local function send_settings(ctx, with_theme)
  -- The settings go first, so the theme import, the action most likely to fail, can't stop them
  for _, s in ipairs(my_settings) do
    rex.client.queue(s[1], s[2])
  end
  if theme_text and app_is_local(ctx) then
    local path = theme_file(ctx)
    local f = io.open(path, "r")
    local last = f and f:read("*a")
    if f then
      f:close()
    end
    if with_theme or last ~= theme_text then
      rex.client.queue("client.theme.import", { path = theme_path })
      f = io.open(path, "w")
      if not f then
        pcall(rex.exec, { "/bin/mkdir", "-p", os.getenv("HOME") .. "/.cache/rex" })
        f = io.open(path, "w")
      end
      if f then
        f:write(theme_text)
        f:close()
      end
    end
  end
end

-- Called by every action of mine (see the top of this file): the first one for each client
-- after this file loads sends the settings
local settings_sent = {}
settings_once = function(ctx)
  if not (ctx and ctx.client_id) or settings_sent[ctx.client_id] then
    return
  end
  settings_sent[ctx.client_id] = true
  send_settings(ctx, false)
end

rex.action{
  name = "apply_my_settings",
  title = "apply-my-settings",
  run = function(ctx, args)
    send_settings(ctx, true)
  end,
}

-- Reload the config (tmux's C-b r, ~/.tmux.conf:69), then put the settings back, as the
-- reload resets some of them. The app does the queued actions in order
rex.action{
  name = "tmux_reload_config",
  title = "reload-config",
  run = function(ctx, args)
    if tree_restore and not in_other_host(ctx) then
      pcall(tree_restore, ctx)
    end
    rex.client.queue("client.config.reload", {})
    send_settings(ctx, false)
  end,
}
rex.bind("ctrl+b>r", "tmux_reload_config")

