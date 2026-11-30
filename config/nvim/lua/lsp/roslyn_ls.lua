local M = {}

-- The Nix Roslyn wrapper sets DOTNET_ROOT by resolving `dotnet` on PATH
-- through symlinks. A mise shim resolves to the mise binary, leaving
-- Roslyn's project loader with no SDK, so put the project's real SDK
-- directory first on PATH.
local function sdk_env(root_dir)
  local ok, result = pcall(function()
    return vim
      .system({ "mise", "which", "dotnet" }, { cwd = root_dir, text = true })
      :wait()
  end)

  if not ok or result.code ~= 0 then
    return nil
  end

  local sdk_dir = vim.fs.dirname(vim.trim(result.stdout))

  return { PATH = sdk_dir .. ":" .. vim.env.PATH }
end

function M.setup()
  local helpers = require("lsp.helpers")
  local base_capabilities = helpers.capabilities

  local lspconfig_roslyn = vim.lsp.config.roslyn_ls

  local roslyn_cmd = {
    "Microsoft.CodeAnalysis.LanguageServer",
    "--logLevel",
    "Information",
    "--extensionLogDirectory",
    vim.fn.stdpath("cache") .. "/roslyn_ls",
    "--stdio",
  }

  helpers.setup_lsp("roslyn_ls", {
    autoformat = true,
    cmd = function(dispatchers, config)
      return vim.lsp.rpc.start(roslyn_cmd, dispatchers, {
        cwd = config.root_dir,
        env = sdk_env(config.root_dir),
      })
    end,
    capabilities = base_capabilities,
    on_init = lspconfig_roslyn.on_init,
    on_attach_extra = function(client, bufnr)
      client.server_capabilities.documentFormattingProvider = true
      client.server_capabilities.documentRangeFormattingProvider = true

      if lspconfig_roslyn.on_attach then
        lspconfig_roslyn.on_attach(client, bufnr)
      end
    end,
    settings = {
      ["csharp|inlay_hints"] = {
        csharp_enable_inlay_hints_for_implicit_object_creation = true,
        csharp_enable_inlay_hints_for_implicit_variable_types = true,
        csharp_enable_inlay_hints_for_lambda_parameter_types = true,
        csharp_enable_inlay_hints_for_types = true,
        dotnet_enable_inlay_hints_for_indexer_parameters = true,
        dotnet_enable_inlay_hints_for_literal_parameters = true,
        dotnet_enable_inlay_hints_for_object_creation_parameters = true,
        dotnet_enable_inlay_hints_for_other_parameters = true,
        dotnet_enable_inlay_hints_for_parameters = true,
        dotnet_suppress_inlay_hints_for_parameters_that_differ_only_by_suffix = true,
        dotnet_suppress_inlay_hints_for_parameters_that_match_argument_name = true,
        dotnet_suppress_inlay_hints_for_parameters_that_match_method_intent = true,
      },
      ["csharp|code_lens"] = {
        dotnet_enable_references_code_lens = true,
      },
    },
  })
end

return M
