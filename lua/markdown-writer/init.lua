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
  vim.bo[buf].wrap = true
  vim.bo[buf].linebreak = true
  vim.wo.conceallevel = 2
  vim.wo.concealcursor = 'niv'
  
  -- Setup buffer-local keymaps if enabled
  if config.get().setup_keymaps then
    keymaps.setup_buffer(buf)
  end
end

return M