-- nvim-cmp source: type a Verilog/SystemVerilog module's name, accept the
-- completion, get its full instantiation as a snippet.
-- Modules come from the nearest verible.filelist plus the current file's folder.
local M = {}

local cache = {} -- path -> { stamp, modules }

local function strip_comments(s)
  local out, i = {}, 1
  while true do
    local a = s:find("/[/*]", i)
    if not a then out[#out + 1] = s:sub(i) break end
    out[#out + 1] = s:sub(i, a - 1) .. " "
    local _, e
    if s:sub(a + 1, a + 1) == "/" then
      e = (s:find("\n", a, true) or #s + 1) - 1
    else
      _, e = s:find("*/", a + 2, true)
    end
    if not e then break end
    i = e + 1
  end
  return table.concat(out)
end

-- Split on commas that are not nested in (), [] or {}
local function split(s)
  local parts, depth, from = {}, 0, 1
  for i = 1, #s do
    local c = s:sub(i, i)
    if c:find("[%(%[{]") then depth = depth + 1
    elseif c:find("[%)%]}]") then depth = depth - 1
    elseif c == "," and depth == 0 then
      parts[#parts + 1] = s:sub(from, i - 1)
      from = i + 1
    end
  end
  parts[#parts + 1] = s:sub(from)
  return parts
end

-- "input logic [3:0] foo [2] = '0"  ->  "foo", "'0"
local function name_and_default(decl)
  local lhs, default = decl:match("^(.-)=(.*)$")
  lhs = vim.trim(lhs or decl)
  while lhs:find("%b[]$") do lhs = vim.trim((lhs:gsub("%b[]$", ""))) end
  return lhs:match("([%a_][%w_$]*)$"), default and vim.trim(default)
end

function M.parse(text)
  local src = strip_comments(text):gsub("\r", "")
  src = ("\n" .. src):gsub("\n[ \t]*`[^\n]*", "\n") -- `ifdef, `timescale...
  local modules, pos = {}, 1
  while true do
    local _, e = src:find("%f[%w_]module%f[^%w_]%s+", pos)
    if not e then break end
    pos = e + 1
    local rest = src:sub(pos):gsub("^automatic%s+", ""):gsub("^static%s+", "")
    local name, after = rest:match("^([%a_][%w_$]*)()")
    if name then
      rest = rest:sub(after)
      while rest:find("^%s*import%s") do rest = rest:gsub("^[^;]*;", "", 1) end
      local plist = rest:match("^%s*#%s*(%b())")
      if plist then rest = rest:gsub("^%s*#%s*%b()", "", 1) end
      local ports_text = rest:match("^%s*(%b())")

      local mod = { name = name, params = {}, ports = {} }
      local is_local = false
      for _, d in ipairs(plist and split(plist:sub(2, -2)) or {}) do
        if d:find("^%s*localparam%s") then is_local = true
        elseif d:find("^%s*parameter%s") then is_local = false end
        local n, default = name_and_default(d)
        if n and not is_local then
          mod.params[#mod.params + 1] = { name = n, value = default or n }
        end
      end
      ports_text = (ports_text or "()"):sub(2, -2):gsub("%(%*.-%*%)", "")
      for _, d in ipairs(split(ports_text)) do
        local n = name_and_default(d)
        if n then mod.ports[#mod.ports + 1] = { name = n, value = n } end
      end
      modules[#modules + 1] = mod
    end
  end
  return modules
end

function M.snippet(mod)
  local stop = 0
  local function connections(list)
    local width, lines = 0, {}
    for _, x in ipairs(list) do width = math.max(width, #x.name) end
    for i, x in ipairs(list) do
      stop = stop + 1
      lines[i] = ("\t.%-" .. width .. "s(${%d:%s})"):format(x.name, stop, (x.value:gsub("[\\$}]", "\\%0")))
    end
    return "(\n" .. table.concat(lines, ",\n") .. "\n)"
  end
  local params = #mod.params > 0 and (" #" .. connections(mod.params)) or ""
  stop = stop + 1
  local inst = (" ${%d:u_%s} "):format(stop, mod.name)
  return mod.name .. params .. inst .. connections(mod.ports) .. ";$0"
end

local function source_files(bufname)
  local dir, files, seen = vim.fs.dirname(bufname), {}, {}
  local function add(path)
    path = vim.fs.normalize(path)
    if path:find("%.s?v$") and not seen[path] then
      seen[path] = true
      files[#files + 1] = path
    end
  end
  local root = vim.fs.root(bufname, "verible.filelist")
  if root then
    for line in io.lines(root .. "/verible.filelist") do
      line = vim.trim((line:gsub("//.*", ""):gsub("#.*", "")))
      if line ~= "" and not line:find("^[+-]") then
        add(line:sub(1, 1) == "/" and line or (root .. "/" .. line))
      end
    end
  end
  for name, kind in vim.fs.dir(dir) do
    if kind ~= "directory" then add(dir .. "/" .. name) end
  end
  return files
end

function M.modules(bufname)
  local out, seen = {}, {}
  for _, path in ipairs(source_files(bufname)) do
    local st = vim.uv.fs_stat(path)
    if st then
      local stamp = ("%d.%d.%d"):format(st.mtime.sec, st.mtime.nsec, st.size)
      if not cache[path] or cache[path].stamp ~= stamp then
        local f = io.open(path)
        cache[path] = { stamp = stamp, modules = f and M.parse(f:read("*a")) or {} }
        if f then f:close() end
      end
      if path ~= vim.fs.normalize(bufname) then
        for _, mod in ipairs(cache[path].modules) do
          if #mod.ports > 0 and not seen[mod.name] then
            seen[mod.name] = true
            out[#out + 1] = mod
          end
        end
      end
    end
  end
  return out
end

-- nvim-cmp source interface
function M.new() return setmetatable({}, { __index = M }) end

function M:is_available()
  local ft = vim.bo.filetype
  return (ft == "systemverilog" or ft == "verilog") and vim.api.nvim_buf_get_name(0) ~= ""
end

function M:complete(params, callback)
  -- Only at the start of a statement, where an instantiation can go
  if not params.context.cursor_before_line:find("^%s*[%a_][%w_$]*$") then
    return callback({ items = {}, isIncomplete = true })
  end
  local items = {}
  for _, mod in ipairs(M.modules(vim.api.nvim_buf_get_name(params.context.bufnr))) do
    local body = M.snippet(mod)
    items[#items + 1] = {
      label            = mod.name,
      kind             = 15, -- Snippet
      detail           = "module instance",
      insertText       = body,
      insertTextFormat = 2,  -- snippet syntax
    }
  end
  callback({ items = items, isIncomplete = true })
end

return M
