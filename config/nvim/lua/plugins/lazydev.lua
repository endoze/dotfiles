return {
  "folke/lazydev.nvim",
  ft = "lua",
  opts = {
    library = {
      { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      {
        path = "~/.local/share/lua_addons/love2d/library",
        words = { "love" },
      },
      { path = "snacks.nvim", words = { "Snacks" } },
      { path = "blink.cmp", words = { "blink" } },
    },
  },
}
