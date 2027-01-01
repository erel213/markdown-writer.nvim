-- nvim --headless --clean -l tests/render.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.rtp:prepend(root)
vim.cmd('filetype plugin on')
vim.cmd('runtime plugin/markdown-writer.vim')
require('markdown-writer').setup()
vim.o.swapfile = false

local render = require('markdown-writer.render')
local icons = require('markdown-writer.config').get().render.icons
local failed, count = 0, 0

local function settle()
  vim.wait(60)
  vim.cmd('redraw!')
end

local function screen(win)
  settle()
  local pos = vim.api.nvim_win_get_position(win or 0)
  local out = {}
  for row = 1, vim.api.nvim_win_get_height(win or 0) do
    local cells = {}
    for col = 1, vim.api.nvim_win_get_width(win or 0) do
      cells[col] = vim.fn.screenstring(pos[1] + row, pos[2] + col)
    end
    out[row] = (table.concat(cells):gsub('%s+$', ''))
  end
  while out[#out] == '' or out[#out] == '~' do out[#out] = nil end
  return out
end

local function open(lines, cursor)
  vim.cmd('silent! only | enew!')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.bo.filetype = 'markdown'
  vim.treesitter.start()
  vim.api.nvim_win_set_cursor(0, { cursor or #lines, 0 })
  vim.api.nvim_exec_autocmds('CursorMoved', { buffer = 0 })
end

local function test(name, fn)
  count = count + 1
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then failed = failed + 1 end
  io.stdout:write((ok and 'ok   ' or 'FAIL ') .. name .. (ok and '' or '\n' .. err) .. '\n')
end

local function eq(expected, actual)
  if not vim.deep_equal(expected, actual) then
    error('expected ' .. vim.inspect(expected) .. '\ngot ' .. vim.inspect(actual), 2)
  end
end

test('headings, and the cursor line stays raw', function()
  open({ '# One', '## Two **b**', '', 'Set', '---', '### Raw' })
  eq({ icons.headings[1] .. 'One', icons.headings[2] .. 'Two b', '', 'Set', ('─'):rep(vim.o.columns), '### Raw' }, screen())
end)

test('bullets and tasks', function()
  open({ '- a', '  * b', '    + c', '1. n', '', '- [ ] todo', '- [x] done', '', '' })
  eq({ '● a', '  ○ b', '    ◆ c', '1. n', '', icons.unchecked .. ' todo', icons.checked .. ' done' }, screen())
end)

test('rule, quotes and alerts', function()
  open({ '---', '', '> q', '> > deep', '', '> [!WARNING]', '> careful', '', '' })
  eq({ ('─'):rep(vim.o.columns), '', '▎ q', '▎ ▎ deep', '', '▎ ' .. icons.alerts.warning .. 'Warning', '▎ careful' }, screen())
end)

test('code block label', function()
  open({ 'x', '```lua', 'local a', '```', '' })
  local lines = screen()
  eq(true, lines[2]:match('^local a%s+lua$') ~= nil)
end)

test('links', function()
  open({ 'see [docs](http://x.y) and ![pic](a.png)', '' })
  eq({ 'see ' .. icons.link .. 'docs and ' .. icons.image .. 'pic' }, screen())
end)

test('table: alignment, hidden markup, empty and missing cells', function()
  open({
    'x', '', '| Name | N | Mid |', '|:--|--:|:-:|', '|**bold**||a|', '| [l](http://x) | 12345 | b |', '| a \\| b |', '', '',
  })
  eq({
    'x', '',
    '┌────────┬───────┬─────┐',
    '│ Name   │     N │ Mid │',
    '├────────┼───────┼─────┤',
    '│ bold   │       │  a  │',
    '│ ' .. icons.link .. 'l    │ 12345 │  b  │',
    '│ a \\| b │       │     │',
    '└────────┴───────┴─────┘',
  }, screen())
end)

test('table without outer pipes, in a list and in a quote', function()
  open({ 'x', '', 'a | b', '--|--', '1 | 日本', '', '- | q |', '  |-----------|', '  | 1 |', '', '> | q |', '> |---|', '> | 1 |', '', '' })
  eq({
    'x', '',
    '┌─────┬──────┐', '│ a   │ b    │', '├─────┼──────┤', '│ 1   │ 日本 │', '└─────┴──────┘', '',
    '  ┌─────┐', '● │ q   │', '  ├─────┤', '  │ 1   │', '  └─────┘', '',
    '▎ ┌─────┐', '▎ │ q   │', '▎ ├─────┤', '▎ │ 1   │', '▎ └─────┘',
  }, screen())
end)

test('a table that would wrap stays raw', function()
  local long = '| [l](http://' .. ('x'):rep(90) .. ') |'
  open({ '| a |', '|---|', long, '', '' })
  eq('| a |', screen()[1])
  vim.wo.wrap = false
  vim.cmd('doautocmd OptionSet wrap')
  eq('│ a   │', screen()[1])
  vim.wo.wrap = true
end)

test('moving the cursor reveals one line and restores the last', function()
  open({ '# One', '# Two', '' })
  for _, case in ipairs({ { 1, '# One', icons.headings[1] .. 'Two' }, { 2, icons.headings[1] .. 'One', '# Two' } }) do
    vim.api.nvim_win_set_cursor(0, { case[1], 0 })
    vim.api.nvim_exec_autocmds('CursorMoved', { buffer = 0 })
    eq({ case[2], case[3] }, screen())
  end
end)

test('edits are redrawn and the text is never changed', function()
  open({ 'x', '', '' })
  vim.api.nvim_buf_set_lines(0, 0, 1, false, { '- [ ] new' })
  eq({ icons.unchecked .. ' new' }, screen())
  eq({ '- [ ] new', '', '' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
end)

test('scrolling draws further down', function()
  local lines = {}
  for i = 1, 1000 do lines[i] = '- item ' .. i end
  open(lines, 1)
  settle()
  vim.cmd('normal! 900Gzt')
  vim.api.nvim_exec_autocmds('CursorMoved', { buffer = 0 })
  settle()
  vim.api.nvim_exec_autocmds('WinScrolled', {})
  render.toggle() render.toggle() -- WinScrolled needs the main loop
  eq('● item 901', screen()[2])
end)

test('toggle', function()
  open({ '# **One**', '' })
  render.toggle()
  eq({ '# **One**' }, screen())
  render.toggle()
  eq({ icons.headings[1] .. 'One' }, screen())
end)

test('not in diff mode or scratch buffers', function()
  open({ '# One', '' })
  settle()
  local ns = vim.api.nvim_get_namespaces()['markdown-writer-render']
  eq(true, #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0)
  vim.wo.diff = true
  vim.cmd('doautocmd OptionSet diff')
  settle()
  eq(0, #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
  vim.wo.diff = false
  vim.cmd('enew! | setlocal buftype=nofile')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { '# One', '' })
  vim.bo.filetype = 'markdown'
  settle()
  eq(0, #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
end)

test('draws a large file quickly', function()
  local lines = {}
  for i = 1, 5000 do
    vim.list_extend(lines, { '## H' .. i, '', '- [x] a **b** [l](http://x)', '', '| a | b |', '|---|---|', '| 1 | 2 |', '' })
  end
  open(lines, 20000)
  settle()
  local start = vim.uv.hrtime()
  for _ = 1, 10 do render.toggle() render.toggle() end
  local ms = (vim.uv.hrtime() - start) / 1e6 / 10
  io.stdout:write(('     %.1f ms per draw\n'):format(ms))
  eq(true, ms < 50)
end)

print(('%d tests, %d failed'):format(count, failed))
os.exit(failed == 0 and 0 or 1)
