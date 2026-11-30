local M = {}

function M.setup()
  local helpers = require("lsp.helpers")

  helpers.setup_lsp("ruff", {
    autoformat = true,
    init_options = {
      settings = {
        -- editorFirst so 2-space indent wins over a project's ruff config.
        configurationPreference = "editorFirst",
        configuration = {
          ["indent-width"] = 2,
        },
      },
    },
  })
end

return M
