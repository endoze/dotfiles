local keymap_table = {
  window = {
    n = {
      ["<C-h>"] = {
        "<C-w>h",
        "Switch window left",
      },
      ["<C-l>"] = {
        "<C-w>l",
        "Switch window right",
      },
      ["<C-j>"] = {
        "<C-w>j",
        "Switch window down",
      },
      ["<C-k>"] = {
        "<C-w>k",
        "Switch window up",
      },
      ["<Esc>"] = {
        "<cmd>noh<CR>",
        "Clear highlights",
      },
      ["<C-c>"] = {
        "<cmd>%y+<CR>",
        "Copy whole file",
      },
    },
  },
  comment = {
    n = {
      ["<leader>c "] = { "gcc", "Toggle comment", { remap = true } },
    },
    v = {
      ["<leader>c "] = { "gc", "Toggle comment", { remap = true } },
    },
  },
  tabufline = {
    n = {
      ["<leader>b"] = {
        "<cmd>enew<CR>",
        "Buffer new",
      },
      ["<tab>"] = {
        "<cmd>BufferLineCycleNext<CR>",
        "Buffer goto next",
      },
      ["<S-tab>"] = {
        "<cmd>BufferLineCyclePrev<CR>",
        "Buffer goto prev",
      },
      ["<leader>x"] = {
        function()
          Snacks.bufdelete()
        end,
        "Buffer close",
      },
    },
  },
  whichkey = {
    n = {
      ["<leader>wk"] = {
        "<cmd>WhichKey <CR>",
        "Whichkey all keymaps",
      },
    },
  },
  general = {
    n = {
      [";"] = {
        ":",
        "Enter command mode",
      },
      ["<leader><space>"] = {
        ":noh<CR>",
        "Remove all highlights",
      },
      ["<F3>"] = {
        ":%s/\\s\\+$//e<cr>:noh<cr>",
        "Remove extraneous whitespace",
      },
      ["<leader>lf"] = {
        ":lua vim.diagnostic.open_float(nil, { focusable = false })<CR>",
        "Floating diagnostic",
      },
      ["<leader>fm"] = {
        ":lua vim.lsp.buf.format()<CR>",
        "General Format file",
      },
      ["<leader>th"] = {
        function()
          local nvconfig = require("nvconfig")
          local pair = nvconfig.base46.theme_toggle
          nvconfig.base46.theme = (nvconfig.base46.theme == pair[1]) and pair[2]
            or pair[1]
          require("base46").load_all_highlights()
        end,
        "Toggle theme",
      },
      ["q:"] = {
        "",
        "",
      },
      ["<leader>es"] = {
        ":e $HOME/.config/nvim/lua/nvconfig.lua<CR>",
        "Edit nvconfig",
      },
      ["<leader>ft"] = {
        "za",
        "Toggle fold",
      },
      -- ["<leader>ft"] = {
      --   function()
      --     if vim.fn.foldclosedend(".") ~= -1 then
      --       vim.api.nvim_feedkeys(
      --         vim.api.nvim_replace_termcodes("zO", true, true, true),
      --         "n",
      --         true
      --       )
      --     else
      --       vim.api.nvim_feedkeys(
      --         vim.api.nvim_replace_termcodes("$zf%", true, true, true),
      --         "n",
      --         true
      --       )
      --     end
      --   end,
      --   "Toggle fold",
      -- },
    },
    i = {},
    v = {
      ["<"] = {
        "<gv",
        "Preserve highlight on left shift",
      },
      [">"] = {
        ">gv",
        "Preserve highlight on left shift",
      },
      ["<leader>r2"] = {
        ":s/^\\(\\s*\\)/\\=substitute(submatch(1), '    ', '  ', 'g')/<CR>:noh<CR>gv",
        "Reindent 4 spaces to 2",
      },
    },
    x = {
      ["p"] = {
        '"_dP',
        "Paste without yanking",
      },
    },
    c = {
      ["<C-f>"] = {
        "<C-y>",
        "Accept completion",
      },
      ["<C-j>"] = {
        "<C-n>",
        "Next completion",
      },
      ["<C-k>"] = {
        "<C-p>",
        "Previous completion",
      },
    },
  },
  nvimtree = {
    n = {
      ["<leader>n"] = { "<cmd> NvimTreeToggle <CR>", "Toggle nvimtree" },
    },
  },
  sqlua = {
    n = {
      ["<leader>sq"] = { "<cmd>SQLua<CR>", "Toggle SQLua" },
    },
  },
}

return keymap_table
