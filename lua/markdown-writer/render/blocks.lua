-- Block elements: headings, lists, quotes, alerts, code blocks and rules.
local M = {}

local handlers = {}

local ALERTS = { NOTE = 'Note', TIP = 'Tip', IMPORTANT = 'Important', WARNING = 'Warning', CAUTION = 'Caution' }

-- Last row that belongs to a node (its end is exclusive at column 0)
local function last_row(node)
  local first, _, er, ec = node:range()
  return math.max(first, ec == 0 and er - 1 or er)
end

local function cycle(list, index)
  return list[(index - 1) % #list + 1]
end

function handlers.atx_heading(ctx, node)
  local marker = node:child(0)
  local level = marker and tonumber(marker:type():match('^atx_h(%d)_marker$'))
  if not level then return end
  local row, col, _, stop = marker:range()
  local line = ctx:line(row)
  local from = line:find('#', col + 1, true) - 1
  local to = line:find('%S', stop + 1)
  ctx:add(row, 0, { line_hl_group = 'MarkdownWriterH' .. level .. 'Bg' }, true)
  ctx:conceal(row, from, to and to - 1 or #line)
  ctx:inline(row, from, ctx.icons.headings[level] or '', 'MarkdownWriterH' .. level)
end

function handlers.setext_heading(ctx, node)
  for child in node:iter_children() do
    local level = child:type():match('^setext_h(%d)_underline$')
    if level then
      local first = node:range()
      local row, col = child:range()
      for lnum = first, row - 1 do
        ctx:add(lnum, 0, { line_hl_group = 'MarkdownWriterH' .. level .. 'Bg' }, true)
      end
      ctx:rule(row, col, 'MarkdownWriterH' .. level)
    end
  end
end

function handlers.thematic_break(ctx, node)
  local row, col = node:range()
  local indent = #ctx:line(row):sub(col + 1):match('^%s*')
  ctx:rule(row, col + indent, 'MarkdownWriterRule')
end

function handlers.list_item(ctx, node, env)
  local task
  for child in node:iter_children() do
    local kind = child:type()
    if kind:find('^task_list_marker') then task = child end
  end

  local marker = node:child(0)
  if not marker or not marker:type():find('^list_marker') then return end
  local row, col = marker:range()
  local bullet = ctx:line(row):find('[-*+]', col + 1)
  local is_bullet = marker:type():match('minus$') or marker:type():match('star$') or marker:type():match('plus$')

  if task then
    local _, from, _, to = task:range()
    local checked = task:type() == 'task_list_marker_checked'
    if is_bullet and bullet then from = bullet - 1 end
    ctx:conceal(row, from, to)
    ctx:inline(row, from, checked and ctx.icons.checked or ctx.icons.unchecked,
      checked and 'MarkdownWriterChecked' or 'MarkdownWriterUnchecked')
  elseif is_bullet and bullet then
    ctx:conceal(row, bullet - 1, bullet, cycle(ctx.icons.bullets, env.depth), 'MarkdownWriterBullet')
  end
end

-- The alert type when a quote starts with a line like [!NOTE]
local function alert_of(ctx, node)
  local row, col = node:range()
  local from, name, to = ctx:line(row):match('^[%s>]*()%[!(%a+)%]()%s*$', col + 1)
  return name and ALERTS[name:upper()], row, from, to
end

function handlers.block_quote(ctx, node, env)
  local alert, row, from, to = alert_of(ctx, node)
  env.quote = alert and 'MarkdownWriter' .. alert or env.quote or 'MarkdownWriterQuote'
  if alert then
    ctx:conceal(row, from - 1, to - 1)
    ctx:inline(row, from - 1, (ctx.icons.alerts[alert:lower()] or '') .. alert, env.quote)
  end
end

local function quote_bars(ctx, node, env)
  local row, from, er, to = node:range()
  if er ~= row then to = #ctx:line(row) end
  local line = ctx:line(row)
  for col = from, to - 1 do
    if line:sub(col + 1, col + 1) == '>' then
      ctx:conceal(row, col, col + 1, ctx.icons.quote, env.quote or 'MarkdownWriterQuote')
    end
  end
end

handlers.block_quote_marker = quote_bars
handlers.block_continuation = quote_bars

-- A mermaid block as a diagram. With the cursor in it, the source shows with the
-- diagram below. Returns false and the reason when there is none to draw.
local function draw_diagram(ctx, node, env, from, to)
  local _, col = node:range()
  local source = {}
  for row = from, to do source[#source + 1] = ctx:line(row):sub(col + 1) end
  local prefix = require('markdown-writer.render.table').prefix_chunks(ctx, ctx:line(from), col, env.quote)
  local indent = vim.api.nvim_strwidth(prefix[1])
  local lines, problem = require('markdown-writer.mermaid').render(source, ctx.width - indent)
  if not lines then return false, problem end

  local first, last = node:range(), last_row(node)
  local diagram = { first = first, last = last }
  table.insert(ctx.diagrams, diagram)
  local below = {}
  for i, chunks in ipairs(lines) do
    below[i] = { prefix }
    vim.list_extend(below[i], chunks)
  end

  for row = from, to do
    ctx:add_diagram(diagram, true, row, 0, { line_hl_group = 'MarkdownWriterCode' })
  end
  ctx:add_diagram(diagram, true, to, 0, { virt_lines = below })

  -- Lines can be hidden since Neovim 0.11. What hangs on a hidden line is hidden
  -- too, so one line of the source stays and carries the diagram.
  local anchor
  for row = from, to do
    if not anchor and vim.api.nvim_strwidth(ctx:line(row)) < ctx.width then anchor = row end
  end
  if vim.fn.has('nvim-0.11') == 0 or not anchor then
    ctx:add_diagram(diagram, false, to, 0, { virt_lines = below })
    return true
  end
  for row = from, to do
    if row ~= anchor then ctx:add_diagram(diagram, false, row, 0, { conceal_lines = '' }) end
  end
  local text = ctx:line(anchor)
  if #text > col then
    ctx:add_diagram(diagram, false, anchor, col, { end_col = #text, conceal = '', priority = 200 })
  end
  ctx:add_diagram(diagram, false, anchor, math.min(col, #text), {
    virt_text = lines[1], virt_text_pos = 'overlay', virt_lines = vim.list_slice(below, 2),
  })
  return true
end

function handlers.fenced_code_block(ctx, node, env)
  local first, last = node:range(), last_row(node)
  local language, opening, closing
  for child in node:iter_children() do
    if child:type() == 'fenced_code_block_delimiter' then
      if opening then closing = child:range() else opening = child:range() end
    elseif child:type() == 'info_string' then
      language = vim.treesitter.get_node_text(child, ctx.buf):match('^%S+')
    end
  end
  last = closing or last
  if language == 'mermaid' and ctx.mermaid and closing and closing - first > 1 then
    local drawn, problem = draw_diagram(ctx, node, env, first + 1, closing - 1)
    if drawn then return end
    language = 'mermaid: ' .. problem
  end
  for row = math.max(first, ctx.top), math.min(last, ctx.bot - 1) do
    ctx:add(row, 0, { line_hl_group = 'MarkdownWriterCode' }, true)
  end
  -- Treesitter hides the fence lines, so the label goes on the first line of code
  if language and first + 1 < (closing or last + 1) then
    ctx:add(first + 1, 0, {
      virt_text = { { language .. ' ', 'MarkdownWriterCodeLabel' } },
      virt_text_pos = vim.fn.has('nvim-0.11') == 1 and 'eol_right_align' or 'right_align',
      hl_mode = 'combine',
    }, true)
  end
end

function handlers.indented_code_block(ctx, node)
  local first, last = node:range(), last_row(node)
  while last > first and not ctx:line(last):find('%S') do last = last - 1 end
  for row = math.max(first, ctx.top), math.min(last, ctx.bot - 1) do
    ctx:add(row, 0, { line_hl_group = 'MarkdownWriterCode' }, true)
  end
end

function handlers.pipe_table(ctx, node, env)
  if last_row(node) - node:range() <= ctx.max_table_rows then
    require('markdown-writer.render.table').draw(ctx, node, env.quote)
  end
end

function handlers.list(_, _, env)
  env.depth = env.depth + 1
end

-- Draw a node and everything in it that is inside the drawn range
function M.draw(ctx, node, env)
  env = env or { depth = 0 }
  for child in node:iter_children() do
    local first, _, last = child:range()
    if first >= ctx.bot then break end
    if last >= ctx.top then
      local child_env = { depth = env.depth, quote = env.quote }
      local handler = handlers[child:type()]
      if handler then handler(ctx, child, child_env) end
      M.draw(ctx, child, child_env)
    end
  end
end

-- Columns depend on every row, so a table that is partly in range is drawn whole
function M.table_range(node, top, bot, max_rows)
  local from, to = top, bot
  for child in node:iter_children() do
    local first, _, last = child:range()
    if first >= bot then break end
    if last >= top then
      if child:type() == 'pipe_table' then
        if last - first <= max_rows then from, to = math.min(from, first), math.max(to, last + 1) end
      else
        local a, b = M.table_range(child, top, bot, max_rows)
        from, to = math.min(from, a), math.max(to, b)
      end
    end
  end
  return from, to
end

return M
