return {
  "saghen/blink.cmp",
  event = { "InsertEnter", "CmdLineEnter" },
  version = "1.*",
  dependencies = {
    "rafamadriz/friendly-snippets",
  },
  opts_extend = { "sources.default" },
  ---@module 'blink.cmp'
  ---@return blink.cmp.Config
  opts = function()
    dofile(vim.g.base46_cache .. "blink")

    return {
      snippets = { preset = "default" },
      appearance = { nerd_font_variant = "normal" },
      fuzzy = { implementation = "prefer_rust" },
      keymap = {
        preset = "default",
        ["<C-f>"] = { "accept", "fallback" },
        ["<C-j>"] = { "select_next", "fallback" },
        ["<C-k>"] = { "select_prev", "fallback" },
      },
      cmdline = {
        enabled = true,
        completion = {
          menu = { auto_show = true },
          list = {
            selection = {
              -- When `true`, will automatically select the first item in the completion list
              preselect = true,
            },
          },
        },
        keymap = {
          ["<C-f>"] = { "accept", "fallback" },
          ["<C-j>"] = { "select_next", "fallback" },
          ["<C-k>"] = { "select_prev", "fallback" },
        },
      },
      completion = {
        accept = {
          auto_brackets = {
            enabled = true,
          },
        },
        documentation = {
          auto_show = false,
        },
        menu = {
          scrollbar = false,
          border = "single",
          draw = {
            padding = { 1, 1 },
            columns = {
              { "label" },
              { "kind_icon" },
              { "kind" },
            },
            components = {
              kind_icon = {
                text = function(ctx)
                  local icons = {
                    Namespace = "󰌗",
                    Text = "󰉿",
                    Method = "󰆧",
                    Function = "󰆧",
                    Constructor = "",
                    Field = "󰜢",
                    Variable = "󰀫",
                    Class = "󰠱",
                    Interface = "",
                    Module = "",
                    Property = "󰜢",
                    Unit = "󰑭",
                    Value = "󰎠",
                    Enum = "",
                    Keyword = "󰌋",
                    Snippet = "",
                    Color = "󱓻",
                    File = "󰈚",
                    Reference = "󰈇",
                    Folder = "󰉋",
                    EnumMember = "",
                    Constant = "󰏿",
                    Struct = "󰙅",
                    Event = "",
                    Operator = "󰆕",
                    TypeParameter = "󰊄",
                  }
                  return icons[ctx.kind] or "󰈚"
                end,
              },
              kind = {
                highlight = function(ctx)
                  return ctx.kind
                end,
              },
            },
          },
        },
      },
      sources = {
        default = { "lazydev", "lsp", "path", "snippets", "buffer" },
        providers = {
          lazydev = {
            name = "LazyDev",
            module = "lazydev.integrations.blink",
            score_offset = 100,
          },
        },
      },
    }
  end,
}
