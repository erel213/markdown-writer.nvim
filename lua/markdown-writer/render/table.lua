-- Tables: box-drawing borders and aligned columns.
local M = {}

local MIN_WIDTH = 3

-- Split a row at its unescaped pipes, as GitHub does, even inside `code`.
-- Columns are 0-based byte offsets in the line; `to` is exclusive.
local function split(line, from)
  local stop = #(line:gsub('%s+$', ''))
  local pipes, i = {}, from + 1
  while i <= stop do
    local char = line:sub(i, i)
    if char == '\\' then
      i = i + 1
    elseif char == '|' then
      pipes[#pipes + 1] = i - 1
    end
    i = i + 1
  end

  local row = { from = from, to = stop, pipes = pipes, cells = {} }
  row.leading = pipes[1] == from
  row.trailing = pipes[#pipes] == stop - 1 and #pipes > (row.leading and 1 or 0)

  local start = from
  for index, pipe in ipairs(pipes) do
    if not (index == 1 and row.leading) then
      table.insert(row.cells, { from = start, to = pipe })
    end
    start = pipe + 1
  end
  if not row.trailing then table.insert(row.cells, { from = start, to = stop }) end
  return row
end

local function alignment(text)
  local left, right = text:match('^%s*:') ~= nil, text:match(':%s*$') ~= nil
  if left and right then return 'center' end
  return right and 'right' or 'left'
end

local function border(widths, left, middle, right)
  local parts = {}
  for _, width in ipairs(widths) do
    parts[#parts + 1] = ('─'):rep(width + 2)
  end
  return left .. table.concat(parts, middle) .. right
end

-- What stands before the table on its line, for the border lines above and below
function M.prefix_chunks(ctx, line, from, quote_hl)
  local text = line:sub(1, from):gsub('[^>]', ' '):gsub('>', ctx.icons.quote)
  return { text, quote_hl or 'MarkdownWriterQuote' }
end

function M.draw(ctx, node, quote_hl)
  local rows, delimiter = {}, nil
  for child in node:iter_children() do
    local kind = child:type()
    if kind == 'pipe_table_header' or kind == 'pipe_table_row' or kind == 'pipe_table_delimiter_row' then
      local lnum, col = child:range()
      local row = split(ctx:line(lnum), col)
      row.lnum = lnum
      rows[#rows + 1] = row
      if kind == 'pipe_table_delimiter_row' then delimiter = row end
    end
  end
  if not delimiter then return end

  -- Measure
  local widths = {}
  for _, row in ipairs(rows) do
    local line = ctx:line(row.lnum)
    for index, cell in ipairs(row.cells) do
      local text = line:sub(cell.from + 1, cell.to)
      cell.before = #text:match('^%s*')
      cell.after = cell.before == #text and 0 or #text:match('%s*$')
      cell.width = row == delimiter and 0 or ctx:visible_width(row.lnum, cell.from + cell.before, cell.to - cell.after)
      widths[index] = math.max(widths[index] or MIN_WIDTH, cell.width)
    end
  end

  local aligns = {}
  for index, cell in ipairs(delimiter.cells) do
    aligns[index] = alignment(ctx:line(delimiter.lnum):sub(cell.from + 1, cell.to))
  end

  local total = 1
  for _, width in ipairs(widths) do
    total = total + width + 3
  end

  -- Plan every row before drawing any, since the table may turn out too wide
  local hl = 'MarkdownWriterTableBorder'
  local ops = {}
  local function conceal(...)
    local args = { ... }
    ops[#ops + 1] = function() ctx:conceal(unpack(args, 1, 5)) end
  end
  local function inline(...)
    local args = { ... }
    if args[3] ~= '' then
      ops[#ops + 1] = function() ctx:inline(unpack(args, 1, 4)) end
    end
  end

  for _, row in ipairs(rows) do
    local line = ctx:line(row.lnum)
    local used = vim.api.nvim_strwidth(line)

    if row == delimiter then
      used = math.max(used, row.from + total)
      ops[#ops + 1] = function()
        ctx:overlay(row.lnum, row.from, border(widths, '├', '┼', '┤'), hl)
        -- The overlay covers the first `total` columns, this hides the rest
        if row.to - row.from > total then ctx:conceal(row.lnum, row.from + total, row.to) end
      end
    else
      for _, icon in ipairs(ctx.link_icons[row.lnum] or {}) do
        used = used + vim.api.nvim_strwidth(icon.text)
      end
      if not row.leading then
        inline(row.lnum, row.from, '│', hl)
        used = used + 1
      end
      for _, pipe in ipairs(row.pipes) do
        conceal(row.lnum, pipe, pipe + 1, '│', hl)
      end

      for index, cell in ipairs(row.cells) do
        local spare = widths[index] - cell.width
        local left = aligns[index] == 'right' and spare or aligns[index] == 'center' and math.floor(spare / 2) or 0
        -- Hide the cell's own spaces and draw the padding, so tabs work too
        conceal(row.lnum, cell.from, cell.from + cell.before)
        conceal(row.lnum, cell.to - cell.after, cell.to)
        if cell.width == 0 then
          inline(row.lnum, cell.to, (' '):rep(spare + 2))
        else
          inline(row.lnum, cell.from, (' '):rep(left + 1))
          inline(row.lnum, cell.to, (' '):rep(spare - left + 1))
        end
        used = used + spare + 2
      end

      -- Close the row, adding the cells it lacks
      local tail = row.trailing and '' or '│'
      for index = #row.cells + 1, #widths do
        tail = tail .. (' '):rep(widths[index] + 2) .. '│'
      end
      inline(row.lnum, row.to, tail, hl)
      used = used + vim.api.nvim_strwidth(tail)
    end

    -- Neovim wraps by the length of the raw text, hidden parts included. A
    -- wrapped row would break the borders, so such a table stays as written.
    if ctx.wrap and used > ctx.width then return end
  end

  for _, op in ipairs(ops) do op() end

  local first, last = rows[1], rows[#rows]
  ctx:add(first.lnum, 0, {
    virt_lines = { { M.prefix_chunks(ctx, ctx:line(first.lnum), first.from, quote_hl), { border(widths, '┌', '┬', '┐'), hl } } },
    virt_lines_above = true,
  }, true)
  ctx:add(last.lnum, 0, {
    virt_lines = { { M.prefix_chunks(ctx, ctx:line(last.lnum), last.from, quote_hl), { border(widths, '└', '┴', '┘'), hl } } },
  }, true)
end

return M
