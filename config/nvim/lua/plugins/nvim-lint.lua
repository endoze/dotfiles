return {
  "mfussenegger/nvim-lint",
  event = { "BufReadPost", "BufNewFile" },
  config = function()
    local lint = require("lint")

    lint.linters_by_ft = {
      lua = { "selene" },
    }

    -- Walk upward from the current buffer to find a project-local
    -- selene.toml; fall back to the global one in ~/.config/selene/.
    -- nvim-lint evaluates function-valued args at lint time, so this
    -- resolves per-buffer. We must pass --config explicitly because nvim-
    -- lint pipes via stdin and gives selene no path context for its own
    -- config discovery.
    lint.linters.selene.args = {
      "--display-style",
      "json",
      "--config",
      function()
        local found = vim.fs.find({ "selene.toml" }, {
          upward = true,
          path = vim.api.nvim_buf_get_name(0),
        })[1]
        return found or vim.fn.expand("~/.config/selene/selene.toml")
      end,
      "-",
    }

    vim.api.nvim_create_autocmd(
      { "BufReadPost", "BufWritePost", "InsertLeave" },
      {
        group = vim.api.nvim_create_augroup("UserNvimLint", { clear = true }),
        callback = function()
          lint.try_lint()
        end,
      }
    )
  end,
}
