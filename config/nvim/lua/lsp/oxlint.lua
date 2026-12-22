local M = {}

--- Enables the oxlint language server and adds `:LspOxlintFixAll` to
--- each attached buffer to apply oxlint's safe fixes.
function M.setup()
  local helpers = require("lsp.helpers")

  helpers.setup_lsp("oxlint", {
    autoformat = false,
    on_attach_extra = function(client, bufnr)
      vim.api.nvim_buf_create_user_command(bufnr, "LspOxlintFixAll", function()
        client:exec_cmd({
          title = "Apply Oxlint automatic fixes",
          command = "oxc.fixAll",
          arguments = { { uri = vim.uri_from_bufnr(bufnr) } },
        })
      end, { desc = "Apply Oxlint automatic fixes" })
    end,
  })
end

return M
