-- Draws markdown elements over the raw text with extmarks. The text itself is
-- never changed. The line under the cursor is shown as written.
local M = {}

local config = require('markdown-writer.config')

local ns = vim.api.nvim_create_namespace('markdown-writer-render')
local MARGIN = 50 -- lines drawn beyond each edge of the window
local MAX_TABLE_ROWS = 500

-- buf -> { enabled, attached, pending, rows = { [row] = items }, marks = { [row] = ids }, diagrams, cursor, top, bot }
local states = {}

-- Context: collects what to draw ---------------------------------------------

local Context = {}
Context.__index = Context

function Context:line(row)
  local line = self.lines[row]
  if not line then
    line = vim.api.nvim_buf_get_lines(self.buf, row, row + 1, false)[1] or ''
    self.lines[row] = line
  end
  return line
end

-- `keep`: also shown on the cursor line
function Context:add(row, col, opts, keep)
  self.rows[row] = self.rows[row] or {}
  table.insert(self.rows[row], { col = col, opts = opts, keep = keep })
end

-- Drawn only while the cursor is in the diagram's code block, or only while it is not
function Context:add_diagram(diagram, inside, row, col, opts)
  self.rows[row] = self.rows[row] or {}
  table.insert(self.rows[row], { col = col, opts = opts, diagram = diagram, inside = inside })
end

function Context:conceal(row, from, to, char, hl, end_row)
  if (end_row or row) == row and to <= from then return end
  self:add(row, from, { end_row = end_row or row, end_col = to, conceal = char or '', hl_group = hl, priority = 200 })
end

-- Text inserted at a column. Several at one column become one mark, in call order.
function Context:inline(row, col, text, hl)
  if text == '' then return end
  local key = row .. ':' .. col
  local chunks = self.inlines[key]
  if not chunks then
    chunks = {}
    self.inlines[key] = chunks
    self:add(row, col, { virt_text = chunks, virt_text_pos = 'inline', hl_mode = 'combine' })
  end
  chunks[#chunks + 1] = { text, hl }
end

function Context:overlay(row, col, text, hl)
  self:add(row, col, { virt_text = { { text, hl } }, virt_text_pos = 'overlay', hl_mode = 'combine' })
end

function Context:rule(row, col, hl)
  local indent = vim.api.nvim_strwidth(self:line(row):sub(1, col))
  self:overlay(row, col, self.icons.rule:rep(math.max(self.width - indent, 1)), hl)
end

-- Remember that Treesitter hides these bytes, or shows `char` for them
function Context:hide(row, from, to, char)
  local hidden = self.hidden[row] or {}
  self.hidden[row] = hidden
  for byte = from, to - 1 do
    hidden[byte] = byte == from and char or hidden[byte] or ''
  end
end

-- Columns that a part of a line takes on screen, link icons included
function Context:visible_width(row, from, to)
  local line, hidden, parts = self:line(row), self.hidden[row] or {}, {}
  for byte = from, to - 1 do
    parts[#parts + 1] = hidden[byte] or line:sub(byte + 1, byte + 1)
  end
  for _, icon in ipairs(self.link_icons[row] or {}) do
    if icon.col >= from and icon.col < to then parts[#parts + 1] = icon.text end
  end
  return vim.api.nvim_strwidth(table.concat(parts))
end

-- Drawing --------------------------------------------------------------------

local function clear(buf, state)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  state.rows, state.marks, state.diagrams, state.top, state.bot, state.cursor = {}, {}, {}, nil, nil, nil
end

local function is_in(diagram, row)
  return row ~= nil and row >= diagram.first and row <= diagram.last
end

local function is_shown(item, row, cursor)
  if item.diagram then return is_in(item.diagram, cursor) == item.inside end
  return item.keep or row ~= cursor
end

local function place(buf, state, row)
  for _, id in ipairs(state.marks[row] or {}) do
    vim.api.nvim_buf_del_extmark(buf, ns, id)
  end
  local ids = {}
  for _, item in ipairs(state.rows[row] or {}) do
    if is_shown(item, row, state.cursor) then
      -- Fails only when the text changed since; a new draw is then on its way
      local ok, id = pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, item.col, item.opts)
      if ok then ids[#ids + 1] = id end
    end
  end
  state.marks[row] = ids
end

-- Only the current window shows its cursor line unconcealed
local function cursor_row(buf)
  if vim.api.nvim_get_current_buf() ~= buf then return nil end
  return vim.api.nvim_win_get_cursor(0)[1] - 1
end

local function view(buf)
  local top, bot, width, wrap = math.huge, 0, math.huge, false
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    -- Extra lines and hidden text would put the two sides of a diff out of step
    if vim.wo[win].diff then return nil end
    local info = vim.fn.getwininfo(win)[1]
    top = math.min(top, info.topline - 1)
    bot = math.max(bot, info.botline, info.topline - 1 + info.height)
    width = math.min(width, info.width - info.textoff)
    wrap = wrap or vim.wo[win].wrap
  end
  if top == math.huge then return nil end
  return { top = top, bot = math.min(bot, vim.api.nvim_buf_line_count(buf)), width = width, wrap = wrap }
end

local function draw(buf)
  local state = states[buf]
  if not state or not vim.api.nvim_buf_is_loaded(buf) then return end
  state.pending = false

  local seen = state.enabled and view(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, 'markdown')
  if not seen or not ok or not parser then return clear(buf, state) end

  local blocks = require('markdown-writer.render.blocks')
  local inline = require('markdown-writer.render.inline')

  local top = math.max(seen.top - MARGIN, 0)
  local bot = math.min(seen.bot + MARGIN, vim.api.nvim_buf_line_count(buf))
  parser:parse({ top, bot })
  local from, to = top, bot
  for _, tree in pairs(parser:trees()) do
    local a, b = blocks.table_range(tree:root(), top, bot, MAX_TABLE_ROWS)
    from, to = math.min(from, a), math.max(to, b)
  end
  if from < top or to > bot then parser:parse({ from, to }) end

  local ctx = setmetatable({
    buf = buf,
    top = from,
    bot = to,
    width = seen.width,
    wrap = seen.wrap,
    icons = config.get().render.icons,
    max_table_rows = MAX_TABLE_ROWS,
    mermaid = config.get().render.mermaid,
    lines = {},
    rows = {},
    diagrams = {},
    inlines = {},
    hidden = {},
    link_icons = {},
  }, Context)
  inline.collect(ctx, parser)
  for _, tree in pairs(parser:trees()) do
    blocks.draw(ctx, tree:root())
  end
  inline.draw_icons(ctx)

  clear(buf, state)
  state.rows, state.diagrams, state.top, state.bot, state.cursor = ctx.rows, ctx.diagrams, top, bot, cursor_row(buf)
  for row in pairs(ctx.rows) do
    place(buf, state, row)
  end
end

local function schedule(buf, delay)
  local state = states[buf]
  if not state or state.pending then return end
  state.pending = true
  vim.defer_fn(function()
    if states[buf] == state and state.pending then draw(buf) end
  end, delay or 0)
end

local function cursor_moved(buf)
  local state = states[buf]
  if not state or not state.top then return end
  local row, old = cursor_row(buf), state.cursor
  if row == old then return end
  -- After an edit the remembered rows may have shifted
  if state.pending then return draw(buf) end
  state.cursor = row
  if old then place(buf, state, old) end
  if row then place(buf, state, row) end
  for _, diagram in ipairs(state.diagrams) do
    if is_in(diagram, old) ~= is_in(diagram, row) then
      for lnum = diagram.first, diagram.last do place(buf, state, lnum) end
    end
  end
end

local function scrolled(buf)
  local state = states[buf]
  if not state or not state.enabled then return end
  local seen = view(buf)
  if seen and not (state.top and seen.top >= state.top and seen.bot <= state.bot) then draw(buf) end
end

-- Setup ----------------------------------------------------------------------

local function set_window_options(buf)
  local enabled = states[buf].enabled
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_set_option_value('conceallevel', enabled and 2 or 0, { win = win, scope = 'local' })
    vim.api.nvim_set_option_value('concealcursor', '', { win = win, scope = 'local' })
  end
end

local function attach(buf, state)
  if state.attached then return end
  state.attached = vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      if states[buf] ~= state then return true end
      if state.enabled then schedule(buf, 30) end
    end,
    on_reload = function()
      if state.enabled then schedule(buf) end
    end,
    on_detach = function()
      state.attached = false
    end,
  })
end

-- Whether the renderer handles this buffer. Hover windows and other scratch
-- buffers use the markdown filetype too, and belong to someone else.
function M.supports(buf)
  return vim.bo[buf].filetype == 'markdown' and vim.bo[buf].buftype == '' and vim.fn.has('nvim-0.10') == 1
end

function M.setup_buffer(buf)
  if not states[buf] then states[buf] = { enabled = true, rows = {}, marks = {}, diagrams = {} } end
  attach(buf, states[buf])
  set_window_options(buf)
  schedule(buf)
end

function M.toggle(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  if not M.supports(buf) then
    vim.notify('markdown-writer: not a markdown file', vim.log.levels.WARN)
    return
  end
  local state = states[buf]
  if not state then return M.setup_buffer(buf) end
  state.enabled = not state.enabled
  set_window_options(buf)
  draw(buf)
end

function M.setup()
  local highlights = require('markdown-writer.render.highlights')
  highlights.setup()

  local group = vim.api.nvim_create_augroup('MarkdownWriterRender', { clear = true })
  local function on(events, callback, pattern)
    vim.api.nvim_create_autocmd(events, { group = group, pattern = pattern, callback = callback })
  end
  local function redraw_all()
    for buf in pairs(states) do schedule(buf) end
  end

  on('ColorScheme', highlights.setup)
  on({ 'CursorMoved', 'CursorMovedI' }, function(args) cursor_moved(args.buf) end)
  on({ 'WinEnter', 'BufEnter', 'WinLeave', 'BufLeave' }, function()
    if next(states) == nil then return end
    -- The current window changes only after the Leave events
    vim.schedule(function()
      for buf in pairs(states) do
        if vim.api.nvim_buf_is_loaded(buf) then cursor_moved(buf) end
      end
    end)
  end)
  on('BufWinEnter', function(args)
    if not states[args.buf] then return end
    set_window_options(args.buf)
    schedule(args.buf)
  end)
  on({ 'WinScrolled', 'WinResized' }, function(args)
    if args.event == 'WinResized' then return redraw_all() end
    for id in pairs(vim.v.event) do
      local win = tonumber(id)
      if win and vim.api.nvim_win_is_valid(win) then scrolled(vim.api.nvim_win_get_buf(win)) end
    end
  end)
  on('OptionSet', redraw_all, { 'diff', 'wrap', 'number', 'relativenumber', 'signcolumn', 'foldcolumn' })
  on({ 'BufUnload', 'BufWipeout' }, function(args) states[args.buf] = nil end)
end

return M
