local cfg = TLTNIX or {}
local monitor_lines = cfg.monitorLines or {}

local function trim(value)
  return (value or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function parse_monitor(entry)
  local line = trim(entry)
  if line == "" or line:sub(1, 1) == "#" then
    return nil
  end

  line = line:gsub("^monitor%s*=%s*", "")
  local output, mode, position, scale = line:match("^([^,]+),([^,]+),([^,]+),(.+)$")
  if not output then
    return nil
  end

  return {
    output = trim(output),
    mode = trim(mode),
    position = trim(position),
    scale = trim(scale),
  }
end

for _, entry in ipairs(monitor_lines) do
  local spec = parse_monitor(entry)
  if spec then
    hl.monitor(spec)
  end
end

-- Settings made in the Displays app (tltnix-displays) win over the defaults
-- above. It saves them to ~/.config/hypr/monitors.lua and reloads Hyprland.
local user_file = (os.getenv("HOME") or "") .. "/.config/hypr/monitors.lua"
local f = io.open(user_file, "r")
if f then
  f:close()
  local ok, err = pcall(dofile, user_file)
  if not ok then
    print("tltnix: ignoring " .. user_file .. ": " .. tostring(err))
  end
end
