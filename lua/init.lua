-- omarchy-vimified: init.lua
-- Entry point for the omarchy-vimified plugin in Omarchy Hyprland

local M = {}

-- Determine directory path of this file for robust relative loading
local function get_current_dir()
  local info = debug.getinfo(1, "S")
  if info and info.source and info.source:sub(1, 1) == "@" then
    return info.source:sub(2):match("(.*/)") or "./"
  end
  return "./"
end

local dir = get_current_dir()
local inspect_only = _G.OMARCHY_VIMIFIED_INSPECT == true

-- Ensure directory is in package.path
if not package.path:find(dir, 1, true) then
  package.path = dir .. "?.lua;" .. package.path
end

-- 1. Load core module (HJKL window navigation, collision unbinds/rebinds, and Omarchy Shell HUD helpers)
local core = dofile(dir .. "core.lua")
if not inspect_only then core.setup_navigation() end

-- Overrides are inert JSON data; no user Lua is loaded by the editor/CLI.
local overrides = dofile(dir .. "overrides.lua")
local decoded, decode_err = overrides.read(core.overrides_path)
if decoded then core.apply_overrides(decoded)
elseif _G.hl and _G.hl.exec_cmd then
  _G.hl.exec_cmd(string.format("omarchy-notification-send -u critical 'omarchy-vimified' %q", decode_err))
end

-- 2. Load submaps module (standard submaps, user custom config loading, and Master Hub)
local submaps = dofile(dir .. "submaps.lua")
if not inspect_only then core.write_action_catalog() end

M.core = core
M.submaps = submaps
_G.omarchy_vimified = core

return M
