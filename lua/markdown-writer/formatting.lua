local M = {}

local utils = require('markdown-writer.utils')
local config = require('markdown-writer.config')

-- Text styling functions
function M.bold()
  local marker = config.get_formatting().strong_marker
  utils.wrap_word_or_insert(marker, marker, 'bold text')
end

function M.bold_visual()
  local marker = config.get_formatting().strong_marker
  utils.wrap_selection(marker, marker)
end

function M.italic()
  local marker = config.get_formatting().emphasis_marker
  utils.wrap_word_or_insert(marker, marker, 'italic text')
end

function M.italic_visual()
  local marker = config.get_formatting().emphasis_marker
  utils.wrap_selection(marker, marker)
end

function M.strikethrough()
  if config.get_github_features().strikethrough then
    utils.wrap_word_or_insert('~~', '~~', 'strikethrough text')
  end
end

function M.strikethrough_visual()
  if config.get_github_features().strikethrough then
    utils.wrap_selection('~~', '~~')
  end
end

-- Code formatting
function M.inline_code()
  utils.wrap_word_or_insert('`', '`', 'code')
end

function M.inline_code_visual()
  utils.wrap_selection('`', '`')
end

function M.code_block()
  local pos = vim.api.nvim_win_get_cursor(0)
  local lines = {'```', '', '```'}
  utils.insert_lines_at_cursor(lines)
  vim.api.nvim_win_set_cursor(0, {pos[1], 3}) -- Position cursor after opening ```
end

-- Headings
function M.heading(level)
  level = level or 1
  if level < 1 then level = 1 end
  if level > 6 then level = 6 end
  
  local line, line_num = utils.get_current_line()
  local prefix = string.rep('#', level) .. ' '
  
  -- Remove existing heading markers
  line = line:gsub('^#+%s*', '')
  
  utils.set_current_line(prefix .. line)
  vim.api.nvim_win_set_cursor(0, {line_num, #prefix + #line})
end

-- Lists
function M.unordered_list()
  local marker = config.get_formatting().list_marker
  local line, line_num = utils.get_current_line()
  local indent = utils.get_line_indent(line_num)
  
  if line:match('^%s*[%-*+]%s') then
    -- Toggle off: remove list marker
    line = line:gsub('^(%s*)[%-*+]%s', '%1')
  else
    -- Toggle on: add list marker
    line = line:gsub('^%s*', indent .. marker .. ' ')
  end
  
  utils.set_current_line(line)
end

function M.ordered_list()
  local line, line_num = utils.get_current_line()
  local indent = utils.get_line_indent(line_num)
  
  if line:match('^%s*%d+%.%s') then
    -- Toggle off: remove list marker
    line = line:gsub('^(%s*)%d+%.%s', '%1')
  else
    -- Toggle on: add ordered list marker
    line = line:gsub('^%s*', indent .. '1. ')
  end
  
  utils.set_current_line(line)
end

-- Task lists (GitHub feature)
function M.todo()
  if not config.get_github_features().task_lists then return end
  
  local line, line_num = utils.get_current_line()
  local indent = utils.get_line_indent(line_num)
  
  if line:match('^%s*-%s%[[ x]%]%s') then
    -- Already a task item, toggle state
    if line:match('%[ %]') then
      line = line:gsub('%[ %]', '[x]')
    else
      line = line:gsub('%[x%]', '[ ]')
    end
  else
    -- Convert to task item
    line = line:gsub('^%s*', indent .. '- [ ] ')
  end
  
  utils.set_current_line(line)
end

function M.todo_done()
  if not config.get_github_features().task_lists then return end
  
  local line, line_num = utils.get_current_line()
  local indent = utils.get_line_indent(line_num)
  
  if line:match('^%s*-%s%[[ x]%]%s') then
    -- Toggle to done
    line = line:gsub('%[.%]', '[x]')
  else
    -- Convert to done task item
    line = line:gsub('^%s*', indent .. '- [x] ')
  end
  
  utils.set_current_line(line)
end

-- Links
function M.link()
  local word = vim.fn.expand('<cword>')
  if word ~= '' then
    vim.cmd('normal! ciw[' .. word .. ']()')
    vim.cmd('normal! h')
  else
    utils.insert_at_cursor('[text](url)')
    vim.cmd('normal! 6h')
  end
end

function M.link_visual()
  local selection = utils.get_visual_selection()
  if #selection > 0 then
    utils.replace_visual_selection({'[' .. selection[1] .. ']()'})
    vim.cmd('normal! h')
  end
end

-- Quotes
function M.quote()
  local line, _ = utils.get_current_line()
  if line:match('^%s*>%s') then
    -- Remove quote
    line = line:gsub('^(%s*)>%s?', '%1')
  else
    -- Add quote
    line = line:gsub('^(%s*)', '%1> ')
  end
  utils.set_current_line(line)
end

function M.quote_visual()
  local vstart = vim.fn.getpos("'<")
  local vend = vim.fn.getpos("'>")
  
  for i = vstart[2], vend[2] do
    local line = vim.fn.getline(i)
    if line:match('^%s*>%s') then
      line = line:gsub('^(%s*)>%s?', '%1')
    else
      line = line:gsub('^(%s*)', '%1> ')
    end
    vim.fn.setline(i, line)
  end
end

-- Tables (GitHub feature)
function M.table()
  if not config.get_github_features().tables then return end
  
  local alignment = config.get_formatting().table_alignment
  local separator = alignment == 'center' and ':---:' or 
                   alignment == 'right' and '---:' or '---'
  
  local lines = {
    '| Header 1 | Header 2 | Header 3 |',
    '| ' .. separator .. ' | ' .. separator .. ' | ' .. separator .. ' |',
    '| Cell 1   | Cell 2   | Cell 3   |',
  }
  
  utils.insert_lines_at_cursor(lines)
end

-- GitHub Alerts
function M.alert(type)
  if not config.get_github_features().alerts then return end
  
  type = type:upper()
  local valid_types = {'NOTE', 'TIP', 'IMPORTANT', 'WARNING', 'CAUTION'}
  
  if not vim.tbl_contains(valid_types, type) then
    type = 'NOTE'
  end
  
  local lines = {
    '> [!' .. type .. ']',
    '> Alert content here',
  }
  
  utils.insert_lines_at_cursor(lines)
end

-- Line breaks
function M.line_break()
  utils.insert_at_cursor('  \n')
end

-- Horizontal rule
function M.horizontal_rule()
  utils.insert_lines_at_cursor({'', '---', ''})
end

-- Footnotes (GitHub feature)
function M.footnote()
  if not config.get_github_features().footnotes then return end
  
  local word = vim.fn.expand('<cword>')
  if word ~= '' then
    vim.cmd('normal! ciw' .. word .. '[^1]')
  else
    utils.insert_at_cursor('text[^1]')
    vim.cmd('normal! 5h')
  end
end

-- Image
function M.image()
  local word = vim.fn.expand('<cword>')
  if word ~= '' then
    vim.cmd('normal! ciw![' .. word .. ']()')
    vim.cmd('normal! h')
  else
    utils.insert_at_cursor('![alt text](image-url)')
    vim.cmd('normal! 12h')
  end
end

-- Subscript and superscript (HTML tags for GitHub)
function M.subscript()
  utils.wrap_word_or_insert('<sub>', '</sub>', 'text')
end

function M.subscript_visual()
  utils.wrap_selection('<sub>', '</sub>')
end

function M.superscript()
  utils.wrap_word_or_insert('<sup>', '</sup>', 'text')
end

function M.superscript_visual()
  utils.wrap_selection('<sup>', '</sup>')
end

-- Underline (HTML tags for GitHub)
function M.underline()
  utils.wrap_word_or_insert('<ins>', '</ins>', 'text')
end

function M.underline_visual()
  utils.wrap_selection('<ins>', '</ins>')
end

return M