-- Draws mermaid diagrams as text. Everything is computed here, in Lua: no
-- browser, no mermaid-cli, no network.
local M = {}

local RENDERERS = {
  sequenceDiagram = 'sequence',
  flowchart = 'flowchart',
  graph = 'flowchart',
}
local CACHE_SIZE = 100

local cache, cached = {}, 0

-- Drop what comes before the diagram, comments and settings
local function prepare(source)
  local lines, front = {}, false
  for index, line in ipairs(source) do
    if line:match('^%s*%-%-%-%s*$') and (front or #lines == 0) then
      front = not front
    elseif not front and not line:match('^%s*%%%%') and (#lines > 0 or line:find('%S')) then
      lines[#lines + 1] = line
    end
    if index == #source and front then return nil end
  end
  return lines
end

local function render(source, width)
  local lines = prepare(source)
  local kind = lines and lines[1] and lines[1]:match('^%s*([%w-]+)')
  if not kind then return { problem = 'empty diagram' } end
  local name = RENDERERS[kind]
  if not name then return { problem = kind .. ' is not supported' } end
  local ok, drawn, problem = pcall(require('markdown-writer.mermaid.' .. name).render, lines, width)
  if not ok then return { problem = 'internal error: ' .. tostring(drawn) } end
  return { lines = drawn, problem = problem }
end

-- Rows of { text, highlight } chunks that fit in `width` cells, or nil and the reason
function M.render(source, width)
  local key = width .. '\n' .. table.concat(source, '\n')
  if not cache[key] then
    if cached >= CACHE_SIZE then cache, cached = {}, 0 end
    cache[key], cached = render(source, width), cached + 1
  end
  return cache[key].lines, cache[key].problem
end

-- The source of the mermaid block around the cursor
local function block_at_cursor()
  local row = vim.api.nvim_win_get_cursor(0)[1] - 1
  local ok, parser = pcall(vim.treesitter.get_parser, 0, 'markdown')
  if not ok or not parser then return nil end
  parser:parse({ row, row + 1 })
  -- The start of the line may belong to a list or quote around the block
  local node = parser:trees()[1] and vim.treesitter.get_node({ pos = { row, #vim.fn.getline(row + 1) }, lang = 'markdown',
    ignore_injections = true })
  while node and node:type() ~= 'fenced_code_block' do node = node:parent() end
  if not node then return nil end
  local first, col, last, last_col = node:range()
  local lines = vim.api.nvim_buf_get_lines(0, first, last_col == 0 and last or last + 1, false)
  for i, line in ipairs(lines) do lines[i] = line:sub(col + 1) end
  if not lines[1]:match('^[`~]+%s*mermaid') then return nil end
  table.remove(lines, 1)
  if lines[#lines] and lines[#lines]:match('^%s*[`~][`~][`~]+%s*$') then table.remove(lines) end
  return lines
end

-- Open the diagram at the cursor in a tab of its own, at its full width
function M.open()
  local source = block_at_cursor()
  if not source then return vim.notify('markdown-writer: no mermaid block at the cursor', vim.log.levels.WARN) end
  local lines, problem = M.render(source, math.huge)
  if not lines then return vim.notify('markdown-writer: ' .. problem, vim.log.levels.WARN) end

  local text, marks = {}, {}
  for row, chunks in ipairs(lines) do
    local line = ''
    for _, chunk in ipairs(chunks) do
      if chunk[2] then marks[#marks + 1] = { row - 1, #line, #line + #chunk[1], chunk[2] } end
      line = line .. chunk[1]
    end
    text[row] = line
  end

  vim.cmd('tabnew')
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype, vim.bo[buf].bufhidden, vim.bo[buf].swapfile = 'nofile', 'wipe', false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
  vim.bo[buf].modifiable = false
  for _, option in ipairs({ 'wrap', 'number', 'relativenumber', 'list', 'spell' }) do vim.opt_local[option] = false end
  local ns = vim.api.nvim_create_namespace('markdown-writer-diagram')
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark[1], mark[2], { end_col = mark[3], hl_group = mark[4] })
  end
  vim.keymap.set('n', 'q', '<cmd>close<CR>', { buffer = buf, desc = 'Close the diagram' })
end

return M
