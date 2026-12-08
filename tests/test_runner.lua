-- tests/test_runner.lua
-- Unit test suite for omarchy-vimified with mock Hyprland and Omarchy environments

local passed = 0
local failed = 0

local function assert_eq(actual, expected, test_name)
  if actual == expected then
    passed = passed + 1
    print(string.format("  \27[32m✔\27[0m %s", test_name))
  else
    failed = failed + 1
    print(string.format("  \27[31m✘\27[0m %s: expected %q, got %q", test_name, tostring(expected), tostring(actual)))
  end
end

local function assert_true(condition, test_name)
  if condition then
    passed = passed + 1
    print(string.format("  \27[32m✔\27[0m %s", test_name))
  else
    failed = failed + 1
    print(string.format("  \27[31m✘\27[0m %s", test_name))
  end
end

-- Mock Hyprland (hl) and Omarchy (o) APIs
local mock_unbinds = {}
local mock_binds = {}
local mock_rebinds = {}
local mock_submaps = {}
local mock_submap_binds = {}
local mock_exec_cmds = {}
local mock_dispatches = {}
local current_submap = nil

local hl = {
  unbind = function(key)
    table.insert(mock_unbinds, key)
  end,
  bind = function(key, action, opts)
    table.insert(mock_binds, { key = key, action = action, opts = opts })
    if current_submap then
      mock_submap_binds[current_submap] = mock_submap_binds[current_submap] or {}
      table.insert(mock_submap_binds[current_submap], { key = key, action = action, opts = opts })
    end
  end,
  exec_cmd = function(cmd)
    table.insert(mock_exec_cmds, cmd)
  end,
  get_config = function(path)
    if path ~= "cursor.zoom_factor" then error("unexpected config key: " .. tostring(path)) end
    return 1
  end,
  config = function(config)
    table.insert(mock_exec_cmds, config)
  end,
  dispatch = function(dsp_call)
    table.insert(mock_dispatches, dsp_call)
  end,
  define_submap = function(name, callback)
    mock_submaps[name] = callback
    current_submap = name
    -- Execute callback to populate internal submap bindings
    callback()
    current_submap = nil
  end,
  dsp = {
    submap = function(name)
      return { type = "submap", name = name }
    end,
    focus = function(opts)
      return { type = "focus", opts = opts }
    end,
    window = {
      swap = function(opts)
        return { type = "window.swap", opts = opts }
      end,
      resize = function(opts)
        return { type = "window.resize", opts = opts }
      end,
      move = function(opts)
        return { type = "window.move", opts = opts }
      end,
    },
    workspace = {
      toggle_special = function(name)
        return { type = "workspace.toggle_special", name = name }
      end,
    },
    layout = function(name)
      return { type = "layout", name = name }
    end,
  },
}

local o = {
  workspaces = {
    move_window_to_monitor = function(direction)
      return function() table.insert(mock_exec_cmds, "move_window_to_monitor:" .. direction) end
    end,
  },
  bind = function(keys, description, dispatcher, opts)
    table.insert(mock_binds, {
      key = keys,
      description = description,
      dispatcher = dispatcher,
      opts = opts,
    })
  end,
  rebind = function(keys, description, dispatcher, opts)
    table.insert(mock_rebinds, { key = keys, description = description, dispatcher = dispatcher, opts = opts })
  end,
}

_G.hl = hl
_G.o = o

print("\n--- Running omarchy-vimified Test Suite ---")

-- Test 1: Load init.lua
print("\n[1] Loading init.lua...")
local init_path = debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../lua/init.lua"
local vim = dofile(init_path)

assert_true(vim ~= nil, "init.lua loaded successfully")
assert_true(vim.core ~= nil, "core module exported")
assert_true(vim.submaps ~= nil, "submaps module exported")
assert_eq(_G.omarchy_vimified, vim.core, "_G.omarchy_vimified global exposed")

-- Test 2: Verify Collision and Absorbed Omarchy Defaults Unbinds
print("\n[2] Verifying Omarchy Collision and Absorbed Defaults Unbinds...")
local expected_unbinds = {
  -- Core HJKL collisions
  "SUPER + J",
  "SUPER + K",
  "SUPER + L",
  -- Window management absorbed into Frames
  "SUPER + F",
  "SUPER + CTRL + F",
  "SUPER + ALT + F",
  "SUPER + T",
  "SUPER + P",
  "SUPER + O",
  "SUPER + G",
  "SUPER + ALT + G",
  -- App launchers absorbed into contextual submaps
  "SUPER + SHIFT + RETURN",
  "SUPER + SHIFT + B",
  "SUPER + SHIFT + F",
  "SUPER + SHIFT + N",
  "SUPER + SHIFT + M",
  "SUPER + SHIFT + D",
  "SUPER + SHIFT + G",
  "SUPER + SHIFT + O",
  "SUPER + SHIFT + W",
  "SUPER + SHIFT + A",
  "SUPER + SHIFT + C",
  "SUPER + SHIFT + E",
  "SUPER + SHIFT + Y",
  "SUPER + SHIFT + P",
  "SUPER + SHIFT + S",
  "SUPER + SHIFT + X",
  -- Utility panels absorbed into System/Menus
  "SUPER + CTRL + E",
  "SUPER + CTRL + C",
  "SUPER + CTRL + O",
  "SUPER + CTRL + H",
  "SUPER + CTRL + A",
  "SUPER + CTRL + B",
  "SUPER + CTRL + D",
  "SUPER + CTRL + W",
  "SUPER + CTRL + P",
  "SUPER + CTRL + I",
}

for _, key in ipairs(expected_unbinds) do
  local found = false
  for _, unbind in ipairs(mock_unbinds) do
    if unbind == key then
      found = true
      break
    end
  end
  assert_true(found, "Unbound: " .. key)
end

-- Test 3: Verify HJKL Navigation Binds
print("\n[3] Verifying HJKL Navigation and Rebindings...")
local function find_bind(key)
  for _, b in ipairs(mock_binds) do
    if b.key == key then
      return b
    end
  end
  return nil
end

assert_true(find_bind("SUPER + H") ~= nil, "Bound SUPER + H (Focus Left)")
assert_true(find_bind("SUPER + J") ~= nil, "Bound SUPER + J (Focus Down)")
assert_true(find_bind("SUPER + K") ~= nil, "Bound SUPER + K (Focus Up)")
assert_true(find_bind("SUPER + L") ~= nil, "Bound SUPER + L (Focus Right)")

assert_true(find_bind("SUPER + SHIFT + H") ~= nil, "Bound SUPER + SHIFT + H (Swap Left)")
assert_true(find_bind("SUPER + SHIFT + J") ~= nil, "Bound SUPER + SHIFT + J (Swap Down)")
assert_true(find_bind("SUPER + SHIFT + K") ~= nil, "Bound SUPER + SHIFT + K (Swap Up)")
assert_true(find_bind("SUPER + SHIFT + L") ~= nil, "Bound SUPER + SHIFT + L (Swap Right)")

assert_true(find_bind("SUPER + CTRL + J") ~= nil, "Remapped SUPER + CTRL + J (Togglesplit)")
assert_eq(mock_rebinds[1].key, "SUPER + CTRL + K", "Rebound SUPER + CTRL + K (Keybindings Menu)")
assert_eq(mock_rebinds[1].dispatcher, "omarchy-menu-keybindings", "Uses compatible keybindings command")
assert_true(find_bind("SUPER + CTRL + L") == nil, "Preserves SUPER + CTRL + L default lock")
assert_true(find_bind("SUPER + CTRL + Z") == nil, "Preserves SUPER + CTRL + Z incremental zoom")
assert_true(find_bind("SUPER + CTRL + S") == nil, "Preserves SUPER + CTRL + S Share")

local function find_submap_command(map_name, key, expected)
  -- Actions registered by submap_cmd wrap reset + exec; inspect through a mock command execution.
  local saved_binds = mock_binds
  mock_binds = {}
  mock_exec_cmds = {}
  mock_submaps[map_name]()
  local found = false
  for _, b in ipairs(mock_binds) do
    if b.key == key and type(b.action) == "function" then
      b.action()
      found = mock_exec_cmds[#mock_exec_cmds] == expected
      break
    end
  end
  mock_binds = saved_binds
  return found
end
local function find_submap_key(map_name, key)
  local saved_binds = mock_binds
  mock_binds = {}
  mock_submaps[map_name]()
  local found = find_bind(key) ~= nil
  mock_binds = saved_binds
  return found
end
assert_true(find_submap_command("System", "f", "xdg-open '" .. (os.getenv("HOME") or "") .. "'"), "System F opens quoted HOME via xdg-open")
assert_true(find_submap_command("System", "d", "omarchy-shell shell toggle omarchy.monitor"), "System D toggles omarchy.monitor")
assert_true(find_submap_command("System", "g", "omarchy-shell shell summon omarchy.image-picker '{\"source\":\"backgrounds\"}'"), "System G summons native background picker")
mock_exec_cmds = {}
mock_dispatches = {}
mock_submaps["System"]()
for _, b in ipairs(mock_binds) do
  if b.key == "z" and type(b.action) == "function" then b.action() end
end
assert_eq(mock_exec_cmds[2].cursor.zoom_factor, 2, "System Z keeps fixed cursor zoom through hl.config")
assert_true(find_submap_key("Frames", "y"), "Frames Y selects workspace layout")

local function find_submap_action(map_name, key)
  local saved_binds = mock_binds
  mock_binds = {}
  mock_submaps[map_name]()
  local action
  for _, b in ipairs(mock_binds) do
    if b.key == key then action = b.action break end
  end
  mock_binds = saved_binds
  return action
end
assert_true(find_submap_command("Frames", "n", "omarchy-hyprland-window-minimize"), "Frames N minimizes window to dock")
mock_dispatches = {}
find_submap_action("Frames", "a")()
assert_eq(mock_dispatches[#mock_dispatches].type, "workspace.toggle_special", "Frames A toggles special workspace")
assert_eq(mock_dispatches[#mock_dispatches].name, "scratchpad", "Frames A targets scratchpad")
mock_dispatches = {}
find_submap_action("Frames", "c")()
assert_eq(mock_dispatches[#mock_dispatches].type, "window.move", "Frames C moves window through stock dispatcher")
assert_eq(mock_dispatches[#mock_dispatches].opts.workspace, "special:scratchpad", "Frames C targets scratchpad")
assert_eq(mock_dispatches[#mock_dispatches].opts.follow, false, "Frames C does not follow moved window")

-- Test 4: Verify Omarchy Shell HUD Helpers and Breadcrumb
print("\n[4] Verifying Omarchy Shell HUD IPC Helpers...")
mock_exec_cmds = {}
mock_dispatches = {}

vim.core.show_submap_cheatsheet("System")
assert_eq(
  mock_exec_cmds[1],
  "omarchy-shell shell summon omarchy-vimified '{\"submap\":\"System\"}'",
  "show_submap_cheatsheet summons HUD with correct JSON payload"
)

mock_exec_cmds = {}
mock_dispatches = {}
vim.core.enter_child_submap("System", "Volume")
assert_eq(
  mock_exec_cmds[1],
  "omarchy-shell shell summon omarchy-vimified '{\"submap\":\"Volume\",\"breadcrumb\":\"System > Volume\"}'",
  "enter_child_submap summons HUD with breadcrumb payload"
)
assert_eq(mock_dispatches[1].name, "Volume", "enter_child_submap dispatches child submap")

mock_exec_cmds = {}
vim.core.dismiss_cheatsheet()
assert_eq(
  mock_exec_cmds[1],
  "omarchy-shell shell hide omarchy-vimified",
  "dismiss_cheatsheet hides HUD"
)

mock_exec_cmds = {}
mock_dispatches = {}
vim.core.reset_submap()
assert_eq(mock_dispatches[1].name, "reset", "reset_submap resets Hyprland submap")
assert_eq(mock_exec_cmds[1], "omarchy-shell shell hide omarchy-vimified", "reset_submap hides HUD")

-- Test 5: Verify Standard Submaps Registration
print("\n[5] Verifying Standard Submaps Registration...")
local expected_submaps = {
  "Hub",
  "System",
  "Learning",
  "Programming",
  "Office",
  "IA",
  "NAV",
  "Frames",
  "Workspaces",
  "Resize",
  "Media",
  "Reminders",
  "TTS",
  "Monitors",
  "Volume",
  "Brightness",
}

for _, sm in ipairs(expected_submaps) do
  assert_true(mock_submaps[sm] ~= nil, "Defined submap: " .. sm)
end

-- Test 6: Verify Hub and Submap Triggers
print("\n[6] Verifying Triggers (ALT + key)...")
assert_true(find_bind("ALT + RETURN") ~= nil, "Hub trigger: ALT + RETURN")
assert_true(find_bind("ALT + s") ~= nil, "System trigger: ALT + s")
assert_true(find_bind("ALT + l") ~= nil, "Learning trigger: ALT + l")
assert_true(find_bind("ALT + p") ~= nil, "Programming trigger: ALT + p")
assert_true(find_bind("ALT + o") ~= nil, "Office trigger: ALT + o")
assert_true(find_bind("ALT + i") ~= nil, "IA trigger: ALT + i")
assert_true(find_bind("ALT + n") ~= nil, "NAV trigger: ALT + n")
assert_true(find_bind("ALT + f") ~= nil, "Frames trigger: ALT + f")
assert_true(find_bind("ALT + e") ~= nil, "Workspaces trigger: ALT + e")
assert_true(find_bind("ALT + v") ~= nil, "Monitors trigger: ALT + v")
assert_true(find_bind("bracketleft") ~= nil, "Workspaces previous monitor workspace uses XKB bracketleft")
assert_true(find_bind("bracketright") ~= nil, "Workspaces next monitor workspace uses XKB bracketright")
assert_true(find_bind("ALT + d") ~= nil, "Resize trigger: ALT + d")
assert_true(find_bind("ALT + m") ~= nil, "Media trigger: ALT + m")
assert_true(find_bind("ALT + r") ~= nil, "Reminders trigger: ALT + r")
assert_true(find_bind("ALT + t") ~= nil, "TTS trigger: ALT + t")
assert_true(find_bind("SUPER + ALT + H") == nil, "Does not replace tablet binding: SUPER + ALT + H")

local monitor_binds = {}
for _, bind in ipairs(mock_submap_binds.Monitors or {}) do
  if bind.key == "h" or bind.key == "H" or bind.key == "SHIFT + H" then
    monitor_binds[bind.key] = bind
  end
end
assert_true(monitor_binds.h ~= nil and monitor_binds.H ~= nil and monitor_binds["SHIFT + H"] ~= nil, "Monitors submap binds focus and move keys")
if monitor_binds.h then
  mock_dispatches = {}
  monitor_binds.h.action()
  assert_eq(mock_dispatches[#mock_dispatches].opts.monitor, "l", "Monitors H focuses left monitor")
end
if monitor_binds["SHIFT + H"] then
  mock_exec_cmds = {}
  monitor_binds["SHIFT + H"].action()
  assert_eq(mock_exec_cmds[#mock_exec_cmds], "move_window_to_monitor:l", "Shift+H uses monitor workspace helper")
end

-- Test 7: Verify Hub Extensibility
print("\n[7] Verifying Hub Extensibility via register_hub_target...")
local initial_count = #vim.core.hub_targets
vim.core.register_hub_target({ "u", "U" }, "UNLP")
assert_eq(#vim.core.hub_targets, initial_count + 1, "Added custom target to Hub")
assert_eq(vim.core.hub_targets[#vim.core.hub_targets].name, "UNLP", "Custom target name matches")

-- Test 8: Verify config_loader serialization
print("\n[8] Verifying config_loader serialization...")
local config_loader_path = debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../lua/config_loader.lua"
local cfg_loader = dofile(config_loader_path)
assert_true(cfg_loader ~= nil, "config_loader loaded successfully")
assert_true(type(cfg_loader.serialize_submaps_to_json) == "function", "serialize_submaps_to_json exported")

local test_json = cfg_loader.serialize_submaps_to_json({
  TestMap = {
    icon = "⚡",
    title = "Test Map",
    tag = "SUBMAP [ALT + X]",
    entries = { { "a", "Action A" } },
  },
})
assert_true(test_json:find('"TestMap"', 1, true) ~= nil, "Serialized JSON contains submap name")
assert_true(test_json:find('"Action A"', 1, true) ~= nil, "Serialized JSON contains entry label")

-- Summary
print("\n===========================================")
print(string.format("Tests Completed: %d Passed, %d Failed", passed, failed))
print("===========================================\n")

if failed > 0 then
  os.exit(1)
else
  os.exit(0)
end
