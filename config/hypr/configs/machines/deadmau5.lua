hl.monitor({
  output = "desc:Microstep MPG272UX OLED 0x01010101",
  mode = "3840x2160@120",
  position = "0x0",
  scale = 1.33,
  bitdepth = 10,
  cm = "hdr",
  sdrbrightness = 2.5,
})

-- Temporary: the LinkVM server sends scrolling already flipped by macOS's
-- natural scrolling, so natural scrolling here would flip it back. Remove
-- once LinkVM sends the raw wheel direction. Hyprland names the device
-- with a "-1" suffix when another one with its name existed at the time.
for _, name in ipairs({ "linkvm-pointer", "linkvm-pointer-1" }) do
  hl.device({ name = name, natural_scroll = false })
end
