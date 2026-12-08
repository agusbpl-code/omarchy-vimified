-- Safe JSON data for key overrides. Supports only string maps; never evaluates Lua.
local M = {}

local function quote(s)
  local out = {'"'}
  for i = 1, #tostring(s) do
    local c = tostring(s):sub(i, i)
    local b = c:byte()
    if c == '"' then out[#out + 1] = '\\"'
    elseif c == '\\' then out[#out + 1] = '\\\\'
    elseif b == 10 then out[#out + 1] = '\\n'
    elseif b == 13 then out[#out + 1] = '\\r'
    elseif b == 9 then out[#out + 1] = '\\t'
    elseif b < 32 then out[#out + 1] = string.format('\\u%04x', b)
    else out[#out + 1] = c end
  end
  out[#out + 1] = '"'
  return table.concat(out)
end
M.quote = quote

function M.encode(data)
  local keys, parts = {}, {}
  for k in pairs(data) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do parts[#parts + 1] = quote(k) .. ':' .. quote(data[k]) end
  return '{' .. table.concat(parts, ',') .. '}\n'
end

function M.decode(text)
  local i, n, result = 1, #text, {}
  local function ws() while i <= n and text:sub(i, i):match('%s') do i = i + 1 end end
  local function string_value()
    if text:sub(i, i) ~= '"' then return nil end
    i = i + 1; local out = {}
    while i <= n do
      local c = text:sub(i, i); i = i + 1
      if c == '"' then return table.concat(out) end
      if c == '\\' then
        local e = text:sub(i, i); i = i + 1
        local map = { ['"']='"', ['\\']='\\', ['/']='/', b='\b', f='\f', n='\n', r='\r', t='\t' }
        if map[e] then out[#out + 1] = map[e]
        elseif e == 'u' then
          local hex = text:sub(i, i + 3)
          if not hex:match('^%x%x%x%x$') then return nil end
          local code = tonumber(hex, 16); i = i + 4
          if code < 128 then out[#out + 1] = string.char(code)
          else return nil end
        else return nil end
      elseif c:byte() < 32 then return nil
      else out[#out + 1] = c end
    end
    return nil
  end
  ws(); if text:sub(i, i) ~= '{' then return nil, 'invalid overrides JSON' end; i = i + 1; ws()
  if text:sub(i, i) == '}' then i = i + 1; ws(); return i > n and result or nil, 'invalid overrides JSON' end
  while i <= n do
    local key = string_value(); if not key then return nil, 'invalid overrides JSON' end
    ws(); if text:sub(i, i) ~= ':' then return nil, 'invalid overrides JSON' end; i = i + 1; ws()
    local value = string_value(); if not value then return nil, 'invalid overrides JSON' end
    result[key] = value; ws()
    local c = text:sub(i, i); i = i + 1
    if c == '}' then ws(); return i > n and result or nil, 'invalid overrides JSON' end
    if c ~= ',' then return nil, 'invalid overrides JSON' end
    ws()
  end
  return nil, 'invalid overrides JSON'
end

function M.encode_actions(actions)
  local rows = {}
  for _, a in ipairs(actions) do
    rows[#rows + 1] = string.format('{"submap":%s,"id":%s,"key":%s,"description":%s,"kind":%s}',
      quote(a.submap), quote(a.id), quote(a.key), quote(a.description), quote(a.kind or "command"))
  end
  return '{"actions":[' .. table.concat(rows, ',') .. ']}\n'
end

function M.read(path)
  local f = io.open(path, "r")
  if not f then return {} end
  local content = f:read("*a"); f:close()
  return M.decode(content)
end

function M.write_text_atomic(path, content)
  local dir = path:match("^(.*)/[^/]+$")
  if dir then
    local quoted_dir = "'" .. dir:gsub("'", "'\\''") .. "'"
    local ok = os.execute("mkdir -p " .. quoted_dir)
    if ok ~= true and ok ~= 0 then return nil, "could not create override directory" end
  end
  local tmp = path .. ".tmp." .. tostring(os.time())
  local f, err = io.open(tmp, "w")
  if not f then return nil, err end
  local ok, write_err = f:write(content); f:flush(); f:close()
  if not ok then os.remove(tmp); return nil, write_err end
  local renamed, rename_err = os.rename(tmp, path)
  if not renamed then os.remove(tmp); return nil, rename_err end
  return true
end

function M.write_atomic(path, data) return M.write_text_atomic(path, M.encode(data)) end

return M
