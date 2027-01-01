local M = {}

local config = require('markdown-writer.config')
local keymaps = require('markdown-writer.keymaps')

function M.setup(opts)
  opts = opts or {}
  
  -- Setup configuration
  config.setup(opts)
  
  -- Setup keymaps if enabled
  if config.get().setup_keymaps then
    keymaps.setup()
  end
  
  -- Setup rendering; this also keeps the highlight groups defined for :MarkdownRenderToggle
  require('markdown-writer.render').setup()
  
  -- Setup filetype detection and commands for markdown files
  vim.api.nvim_create_autocmd('FileType', {
    pattern = 'markdown',
    callback = function()
      M.setup_buffer()
    end,
    group = vim.api.nvim_create_augroup('MarkdownWriter', { clear = true })
  })
end

function M.setup_buffer()
  local buf = vim.api.nvim_get_current_buf()
  
  -- Set buffer-local options for better markdown editing
  vim.bo[buf].textwidth = 0
  -- Window-local options: set locally so they don't leak into other buffers
  vim.opt_local.wrap = true
  vim.opt_local.linebreak = true
  vim.opt_local.conceallevel = 2
  vim.opt_local.concealcursor = 'niv'
  
  local render = require('markdown-writer.render')
  if config.get().render.enabled and render.supports(buf) then
    render.setup_buffer(buf)
  end
  
  -- Setup buffer-local keymaps if enabled
  if config.get().setup_keymaps then
    keymaps.setup_buffer(buf)
  end
end

return M