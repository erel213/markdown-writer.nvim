local M = {}

local config = require('markdown-writer.config')

function M.setup()
  local conf = config.get()
  if not conf.setup_keymaps then return end
  
  local prefix = conf.keymap_prefix
  
  -- Text styling
  vim.keymap.set({'n', 'v'}, prefix .. 'b', '<Plug>MarkdownBold', { desc = 'Bold text' })
  vim.keymap.set({'n', 'v'}, prefix .. 'i', '<Plug>MarkdownItalic', { desc = 'Italic text' })
  vim.keymap.set({'n', 'v'}, prefix .. 's', '<Plug>MarkdownStrikethrough', { desc = 'Strikethrough text' })
  vim.keymap.set({'n', 'v'}, prefix .. 'c', '<Plug>MarkdownCode', { desc = 'Inline code' })
  vim.keymap.set('n', prefix .. 'C', '<Plug>MarkdownCodeBlock', { desc = 'Code block' })
  
  -- Headings
  vim.keymap.set('n', prefix .. '1', '<Plug>MarkdownH1', { desc = 'Heading 1' })
  vim.keymap.set('n', prefix .. '2', '<Plug>MarkdownH2', { desc = 'Heading 2' })
  vim.keymap.set('n', prefix .. '3', '<Plug>MarkdownH3', { desc = 'Heading 3' })
  vim.keymap.set('n', prefix .. '4', '<Plug>MarkdownH4', { desc = 'Heading 4' })
  vim.keymap.set('n', prefix .. '5', '<Plug>MarkdownH5', { desc = 'Heading 5' })
  vim.keymap.set('n', prefix .. '6', '<Plug>MarkdownH6', { desc = 'Heading 6' })
  
  -- Lists
  vim.keymap.set('n', prefix .. 'l', '<Plug>MarkdownList', { desc = 'Toggle unordered list' })
  vim.keymap.set('n', prefix .. 'L', '<Plug>MarkdownOrderedList', { desc = 'Toggle ordered list' })
  vim.keymap.set('n', prefix .. 't', '<Plug>MarkdownTodo', { desc = 'Toggle task list item' })
  vim.keymap.set('n', prefix .. 'T', '<Plug>MarkdownTodoDone', { desc = 'Mark task as done' })
  
  -- Links and media
  vim.keymap.set({'n', 'v'}, prefix .. 'k', '<Plug>MarkdownLink', { desc = 'Insert/edit link' })
  vim.keymap.set('n', prefix .. 'I', function()
    require('markdown-writer.formatting').image()
  end, { desc = 'Insert image' })
  
  -- Quotes and blocks
  vim.keymap.set({'n', 'v'}, prefix .. 'q', '<Plug>MarkdownQuote', { desc = 'Toggle quote' })
  vim.keymap.set('n', prefix .. 'r', function()
    require('markdown-writer.formatting').horizontal_rule()
  end, { desc = 'Insert horizontal rule' })
  
  -- Tables
  vim.keymap.set('n', prefix .. 'tb', '<Plug>MarkdownTable', { desc = 'Insert table' })
  
  -- GitHub Alerts
  vim.keymap.set('n', prefix .. 'an', '<Plug>MarkdownAlertNote', { desc = 'Insert note alert' })
  vim.keymap.set('n', prefix .. 'at', '<Plug>MarkdownAlertTip', { desc = 'Insert tip alert' })
  vim.keymap.set('n', prefix .. 'ai', '<Plug>MarkdownAlertImportant', { desc = 'Insert important alert' })
  vim.keymap.set('n', prefix .. 'aw', '<Plug>MarkdownAlertWarning', { desc = 'Insert warning alert' })
  vim.keymap.set('n', prefix .. 'ac', '<Plug>MarkdownAlertCaution', { desc = 'Insert caution alert' })
  
  -- HTML tags (for GitHub compatibility)
  vim.keymap.set({'n', 'v'}, prefix .. 'sub', function()
    if vim.fn.mode():match('[vV]') then
      require('markdown-writer.formatting').subscript_visual()
    else
      require('markdown-writer.formatting').subscript()
    end
  end, { desc = 'Subscript' })
  
  vim.keymap.set({'n', 'v'}, prefix .. 'sup', function()
    if vim.fn.mode():match('[vV]') then
      require('markdown-writer.formatting').superscript_visual()
    else
      require('markdown-writer.formatting').superscript()
    end
  end, { desc = 'Superscript' })
  
  vim.keymap.set({'n', 'v'}, prefix .. 'u', function()
    if vim.fn.mode():match('[vV]') then
      require('markdown-writer.formatting').underline_visual()
    else
      require('markdown-writer.formatting').underline()
    end
  end, { desc = 'Underline' })
  
  -- Footnotes
  vim.keymap.set('n', prefix .. 'fn', function()
    require('markdown-writer.formatting').footnote()
  end, { desc = 'Insert footnote reference' })
  
  -- Rendering
  vim.keymap.set('n', prefix .. 'p', '<Plug>MarkdownRenderToggle', { desc = 'Toggle rendering' })
  vim.keymap.set('n', prefix .. 'd', '<Plug>MarkdownDiagram', { desc = 'Open mermaid diagram' })
  
  -- Line breaks
  vim.keymap.set('n', prefix .. '<CR>', function()
    require('markdown-writer.formatting').line_break()
  end, { desc = 'Insert line break' })
  
end

function M.setup_buffer(buf)
  buf = buf or 0
  local conf = config.get()
  if not conf.setup_keymaps then return end
  
  local opts = { buffer = buf, silent = true }
  
  -- Buffer-specific keymaps that might override global ones
  
  -- Quick list navigation
  vim.keymap.set('n', '<Tab>', function()
    local line, line_num = require('markdown-writer.utils').get_current_line()
    if line:match('^%s*[%-*+]%s') or line:match('^%s*%d+%.%s') then
      -- In a list, increase indent
      local indent = require('markdown-writer.utils').get_line_indent(line_num)
      require('markdown-writer.utils').set_current_line('  ' .. line)
    else
      -- Normal tab behavior
      vim.cmd('normal! >>')
    end
  end, vim.tbl_extend('force', opts, { desc = 'Increase list indent' }))
  
  vim.keymap.set('n', '<S-Tab>', function()
    local line, line_num = require('markdown-writer.utils').get_current_line()
    if line:match('^%s*[%-*+]%s') or line:match('^%s*%d+%.%s') then
      -- In a list, decrease indent
      require('markdown-writer.utils').set_current_line(line:gsub('^  ', ''))
    else
      -- Normal shift-tab behavior
      vim.cmd('normal! <<')
    end
  end, vim.tbl_extend('force', opts, { desc = 'Decrease list indent' }))
  
  -- Enter key behavior for lists
  vim.keymap.set('i', '<CR>', function()
    local line = require('markdown-writer.utils').get_current_line()
    -- With autoindent, <CR> already repeats the indent
    local indent = vim.bo.autoindent and '' or line:match('^%s*')
    -- Text can't be changed inside an expr mapping, so clear the line from the returned keys
    local clear_line = "<Cmd>call setline('.', '')<CR>"
    
    -- Handle unordered lists
    local list_match = line:match('^(%s*[%-*+])%s')
    if list_match then
      if line:match('^%s*[%-*+]%s*$') then
        -- Empty list item, remove it and exit list
        return clear_line .. '<CR>'
      else
        -- Continue list
        return '<CR>' .. indent .. vim.trim(list_match) .. ' '
      end
    end
    
    -- Handle ordered lists
    local ordered_match = line:match('^(%s*)(%d+)%.%s')
    if ordered_match then
      local indent_part, num = ordered_match, line:match('^%s*(%d+)%.')
      if line:match('^%s*%d+%.%s*$') then
        -- Empty numbered item, remove it and exit list
        return clear_line .. '<CR>'
      else
        -- Continue numbered list
        return '<CR>' .. indent .. (tonumber(num) + 1) .. '. '
      end
    end
    
    -- Handle task lists
    local task_match = line:match('^(%s*-%s%[[ x]%])%s')
    if task_match then
      if line:match('^%s*-%s%[[ x]%]%s*$') then
        -- Empty task item, remove it and exit list
        return clear_line .. '<CR>'
      else
        -- Continue task list
        return '<CR>' .. indent .. '- [ ] '
      end
    end
    
    -- Normal enter behavior
    return '<CR>'
  end, vim.tbl_extend('force', opts, { expr = true, desc = 'Smart list continuation' }))
end

-- Function to get all available keymaps for documentation
function M.get_keymaps()
  local conf = config.get()
  local prefix = conf.keymap_prefix
  
  return {
    -- Text styling
    { prefix .. 'b', 'Bold text', {'n', 'v'} },
    { prefix .. 'i', 'Italic text', {'n', 'v'} },
    { prefix .. 's', 'Strikethrough text', {'n', 'v'} },
    { prefix .. 'c', 'Inline code', {'n', 'v'} },
    { prefix .. 'C', 'Code block', {'n'} },
    
    -- Headings
    { prefix .. '1', 'Heading 1', {'n'} },
    { prefix .. '2', 'Heading 2', {'n'} },
    { prefix .. '3', 'Heading 3', {'n'} },
    { prefix .. '4', 'Heading 4', {'n'} },
    { prefix .. '5', 'Heading 5', {'n'} },
    { prefix .. '6', 'Heading 6', {'n'} },
    
    -- Lists
    { prefix .. 'l', 'Toggle unordered list', {'n'} },
    { prefix .. 'L', 'Toggle ordered list', {'n'} },
    { prefix .. 't', 'Toggle task list item', {'n'} },
    { prefix .. 'T', 'Mark task as done', {'n'} },
    
    -- Links and media
    { prefix .. 'k', 'Insert/edit link', {'n', 'v'} },
    { prefix .. 'I', 'Insert image', {'n'} },
    
    -- Quotes and blocks
    { prefix .. 'q', 'Toggle quote', {'n', 'v'} },
    { prefix .. 'r', 'Insert horizontal rule', {'n'} },
    
    -- Tables
    { prefix .. 'tb', 'Insert table', {'n'} },
    
    -- GitHub Alerts
    { prefix .. 'an', 'Insert note alert', {'n'} },
    { prefix .. 'at', 'Insert tip alert', {'n'} },
    { prefix .. 'ai', 'Insert important alert', {'n'} },
    { prefix .. 'aw', 'Insert warning alert', {'n'} },
    { prefix .. 'ac', 'Insert caution alert', {'n'} },
    
    -- HTML tags
    { prefix .. 'sub', 'Subscript', {'n', 'v'} },
    { prefix .. 'sup', 'Superscript', {'n', 'v'} },
    { prefix .. 'u', 'Underline', {'n', 'v'} },
    
    -- Other
    { prefix .. 'fn', 'Insert footnote reference', {'n'} },
    { prefix .. 'p', 'Toggle rendering', {'n'} },
    { prefix .. 'd', 'Open mermaid diagram', {'n'} },
    { prefix .. '<CR>', 'Insert line break', {'n'} },
  }
end

return M