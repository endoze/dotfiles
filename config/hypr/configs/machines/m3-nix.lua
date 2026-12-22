-- MacBook Pro 16" built-in panel. Its 3456x2234 mode (notch rows included)
-- only divides evenly by 1 and 2, so 1.6 needs Hyprland's scale check off.
hl.config({ debug = { disable_scale_checks = true } })

-- The notch is 74 rows, 47 logical at 1.6. The bar covers 38 of them.
hl.monitor({
  output = "eDP-1",
  mode = "preferred",
  position = "auto",
  scale = 1.6,
  reserved = { top = 9 },
})
