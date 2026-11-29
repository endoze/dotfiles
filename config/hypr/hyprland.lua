-- Hyprland configuration. API stubs: /run/current-system/sw/share/hypr/stubs.
-- Each require() below is its own Lua scope: an error in one file does not stop
-- the others from loading.

------------------
---- MONITORS ----
------------------

local function hostname()
  local ok, file = pcall(io.open, "/etc/hostname", "r")

  if not ok or file == nil then
    return ""
  end

  local name = file:read("*l") or ""

  file:close()

  return name
end

local machine = "configs/machines/" .. hostname()
local machine_file = io.open(os.getenv("HOME") .. "/.config/hypr/" .. machine .. ".lua", "r")

if machine_file ~= nil then
  machine_file:close()
  require(machine)
end

-- Fallback rule for anything else that gets plugged in.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

require("configs/env")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
  ecosystem = {
    enforce_permissions = false,
    no_update_news = true,
    no_donation_nag = true,
  },

  general = {
    gaps_in = 6,
    gaps_out = 12,

    border_size = 0,

    resize_on_border = false,

    allow_tearing = false,

    layout = "dwindle",
  },

  xwayland = {
    force_zero_scaling = true,
  },

  cursor = {
    no_hardware_cursors = true,
  },

  debug = {
    disable_logs = true,
    enable_stdout_logs = true,
  },

  decoration = {
    rounding = 12,

    active_opacity = 1.0,
    inactive_opacity = 1.0,

    shadow = {
      enabled = true,
      range = 30,
      render_power = 4,
      color = "rgba(00000099)",
      offset = { 0, 8 },
    },

    blur = {
      enabled = true,
      size = 8,
      passes = 3,

      vibrancy = 0.3,
      vibrancy_darkness = 0.3,
      noise = 0.015,
      brightness = 0.95,
      contrast = 1.0,

      -- GTK popup menus (eww tray menus) get the same frost as the layers.
      popups = true,
      popups_ignorealpha = 0.5,
    },
  },

  dwindle = {
    preserve_split = true,
  },

  master = {
    new_status = "master",
  },

  misc = {
    force_default_wallpaper = -1, -- Set to 0 or 1 to disable the anime mascot wallpapers
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    vrr = 2,
  },
})

require("configs/startup")
require("configs/keybinds")
require("configs/window")
require("configs/inputs")
require("configs/animations")

