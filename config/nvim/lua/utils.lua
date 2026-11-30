local M = {}

local map = vim.keymap.set

---Applies a table of keymaps as keybinds in nvim. Each entry is
---`{ map_to, desc, opts? }`, where `opts` is merged into the
---`vim.keymap.set` options (e.g. `{ remap = true }`).
--- @param keymap_table table Table containing keymaps to apply
function M.apply_keymap_table(keymap_table)
  for _, modes in pairs(keymap_table) do
    for mode, mappings in pairs(modes) do
      for key, value in pairs(mappings) do
        local map_to, desc, extra_opts = unpack(value)
        local opts = vim.tbl_extend("force", { desc = desc }, extra_opts or {})

        map(mode, key, map_to, opts)
      end
    end
  end
end

return M
