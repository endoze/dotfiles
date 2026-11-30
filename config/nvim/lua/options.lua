local opt = vim.opt
local o = vim.o
local g = vim.g

o.cursorline = true
o.ignorecase = true
o.laststatus = 3
o.number = true
o.numberwidth = 2
o.ruler = false
o.showmode = false
o.signcolumn = "yes"
o.smartcase = true
o.smartindent = true
o.splitbelow = true
o.splitkeep = "screen"
o.splitright = true
o.timeoutlen = 400
o.undofile = true
o.updatetime = 250
o.cmdheight = 0

o.expandtab = true
o.shiftwidth = 2
o.softtabstop = 2
o.tabstop = 2

opt.backspace = "indent,eol,start"
opt.clipboard = "unnamedplus"
opt.cursorlineopt = "number"
opt.mouse = "a"
opt.fillchars = { eob = " " }
opt.shortmess:append("sI")
opt.whichwrap = "b,s"

g.health = { style = "float" }
g.loaded_node_provider = 0
g.loaded_perl_provider = 0
g.loaded_python3_provider = 0
g.loaded_ruby_provider = 0
g.python_recommended_style = false
g.rust_recommended_style = false

vim.hl.priorities.semantic_tokens = 1

o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldlevel = 99
o.foldlevelstart = 99
o.foldenable = true

vim.filetype.add({
  extension = {
    ["env"] = "dotenv",
    ["podspec"] = "ruby",
    ["http"] = "http",
    ["gotmpl"] = "gotmpl",
    ["ejson"] = "json",
    ["mdx"] = "markdown.mdx",
  },
  filename = {
    ["Brewfile"] = "ruby",
    ["Podfile"] = "ruby",
    ["Fastfile"] = "ruby",
    [".pryrc"] = "ruby",
    ["pryrc"] = "ruby",
    [".irbrc"] = "ruby",
    ["irbrc"] = "ruby",
  },
  pattern = {
    [".*/templates/.*%.tpl"] = "helm",
    [".*/templates/.*%.ya?ml"] = "helm",
    ["helmfile.*%.ya?ml"] = "helm",
    [".*/helm/.*%.ya?ml"] = "helm",
    ["compose%.ya?ml"] = "yaml.docker-compose",
    ["compose%.[%w.-]+%.ya?ml"] = "yaml.docker-compose",
    ["docker%-compose%.ya?ml"] = "yaml.docker-compose",
    ["docker%-compose[%w.-]+%.ya?ml"] = "yaml.docker-compose",
    -- Higher priority than the helm template patterns above, which also
    -- match values files inside helm/ and templates/ directories.
    [".*/values[%w._-]*%.ya?ml"] = {
      function(path)
        local chart = vim.fs.joinpath(vim.fs.dirname(path), "Chart.yaml")

        if vim.uv.fs_stat(chart) then
          return "yaml.helm-values"
        end
      end,
      { priority = 10 },
    },
  },
})

vim.treesitter.language.register(
  "yaml",
  { "yaml.docker-compose", "yaml.helm-values" }
)
vim.treesitter.language.register("markdown", "markdown.mdx")
