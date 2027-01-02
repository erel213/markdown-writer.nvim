-- nvim --headless --clean -l tests/mermaid.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.rtp:prepend(root)
vim.cmd('filetype plugin on')
vim.cmd('runtime plugin/markdown-writer.vim')
vim.o.swapfile = false
vim.o.lines, vim.o.columns = 40, 80

local mermaid = require('markdown-writer.mermaid')
local failed, count = 0, 0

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

local function text(source, width)
  local lines, problem = mermaid.render(vim.split(vim.trim(source), '\n'), width or 80)
  if not lines then return nil, problem end
  lines = vim.deepcopy(lines) -- they are cached
  for i, chunks in ipairs(lines) do
    lines[i] = table.concat(vim.tbl_map(function(chunk) return chunk[1] end, chunks)):gsub('%s+$', '')
  end
  return lines
end

local function has(source, ...)
  local lines, problem = text(source)
  assert(lines, problem)
  local all = table.concat(lines, '\n')
  for _, part in ipairs({ ... }) do
    assert(all:find(part, 1, true), 'no ' .. part .. ' in\n' .. all)
  end
end

local function screen()
  vim.wait(60)
  vim.cmd('redraw!')
  local out = {}
  for row = 1, vim.api.nvim_win_get_height(0) do
    local cells = {}
    for col = 1, vim.o.columns do cells[col] = vim.fn.screenstring(row, col) end
    out[row] = (table.concat(cells):gsub('%s+$', ''))
  end
  while out[#out] == '' or out[#out] == '~' do out[#out] = nil end
  return out
end

local function move(row)
  vim.api.nvim_win_set_cursor(0, { row, 0 })
  vim.api.nvim_exec_autocmds('CursorMoved', { buffer = 0 })
end

local function open(lines, cursor)
  vim.cmd('silent! only | enew!')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.bo.filetype = 'markdown'
  vim.treesitter.start()
  move(cursor or #lines)
end

test('flowchart from left to right', function()
  eq({
    '┌───┐   ╭───╮', '│ A ├──▶│ b │', '└───┘   ╰───╯',
  }, text('flowchart LR\nA --> B(b)'))
end)

test('flowchart from top to bottom, with labels', function()
  eq({
    '    ╱────╲', '    │ ok │', '    ╲─┬──╱', '    ╭─┴─╮', '   yes  no', '  ╭─╯   ╰╮', '  ▼      ▼', '┌───┐  ┌───┐', '│ A │  │ B │',
    '└───┘  └───┘',
  }, text('graph TD;\nQ{ok} -->|yes| A; Q -- no --> B'))
end)

test('a chart too wide from left to right turns', function()
  eq({ '┌───┐', '│ A │', '└─┬─┘', '  │', '  ▼', '┌───┐', '│ B │', '└───┘' }, text('graph LR\nA-->B', 8))
  eq({ nil, 'too wide for this window' }, { text('graph LR\nA-->B', 3) })
end)

test('flowchart syntax', function()
  has('flowchart LR\nA["a (1); <b>x</b><br/>two"] & B --> C:::big\n%% note\nclassDef big fill:#fff', 'a (1); x', 'two', 'B', 'C')
  has('flowchart LR\nA@{ shape: cyl, label: "data" } -. "may" .-> B', 'data', '═', 'may', '┄')
  has('flowchart LR\nA == all ==> B --x C --o D', 'all', '━', '✗', '○')
  has('flowchart LR\nend-point --> my.node-2', 'end-point', 'my.node-2')
  has('flowchart LR\nA --> A\nA <--> B', '↻', '◀', '▶')
  has('flowchart TB\nsubgraph one [First]\nA\nend\nA --> B', ' First ', '┆')
  has('flowchart LR\nA[日本] --> B', '│ 日本 ├')
end)

test('edges that would be drawn on one line stay apart', function()
  -- C has two arrowheads: B does not lead to D
  local lines = table.concat(text('graph TD\nA --> C\nA --> D\nB --> C'), '\n')
  eq(3, select(2, lines:gsub('▼', '')))
end)

test('sequence diagram', function()
  eq({
    '┌───┐   ╭─────╮', '│ A │   │ Bob │', '└─┬─┘   ╰──┬──╯',
    '  │ 1. hi  │', '  ├───────▶│', '  │ 2. yes │', '  │◀┄┄┄┄┄┄┄┤',
    '┌─┴─┐   ╭──┴──╮', '│ A │   │ Bob │', '└───┘   ╰─────╯',
  }, text('sequenceDiagram\nautonumber\nparticipant A\nactor B as Bob\nA->>B: hi\nB-->>A: yes'))
end)

test('sequence syntax', function()
  has([[
sequenceDiagram
    participant A
    participant B
    A->>+B: go
    Note over A,B: both
    alt fine
        B-->>-A: done
    else broken
        loop twice
            A->>A: think
        end
    end
    A-xB: lost
]], 'both', '┃', '╭─ alt fine', '├┄ else broken', 'loop twice', '├─╮ think', '✗')
end)

test('long labels wrap to the width', function()
  for _, width in ipairs({ 40, 60, 100 }) do
    local lines = text('sequenceDiagram\nA->>B: ' .. ('word '):rep(40) .. '\nB->>B: ' .. ('x'):rep(90), width)
    for _, line in ipairs(lines) do assert(vim.fn.strwidth(line) <= width) end
  end
end)

test('what cannot be drawn gives a reason', function()
  for source, reason in pairs({
    ['erDiagram\nA ||--o{ B : has'] = 'erDiagram is not supported',
    ['flowchart LR\nA --'] = 'cannot read "A --"',
    ['flowchart LR\nsubgraph s\nA\nend\nB --> s'] = 'links to a subgraph are not supported',
    ['flowchart LR\nsubgraph s\nA'] = 'a subgraph has no "end"',
    ['sequenceDiagram\nA->>B: x\nend'] = '"end" without a block',
    ['flowchart'] = 'empty diagram',
    ['%% only a comment'] = 'empty diagram',
  }) do
    eq({ nil, reason }, { text(source) })
  end
end)

local BLOCK = { 'x', '', '```mermaid', 'flowchart LR', 'A --> B', '```', 'after', '' }

test('in a file: the diagram replaces the source until the cursor enters', function()
  open(BLOCK)
  local drawn = { 'x', '', '┌───┐   ┌───┐', '│ A ├──▶│ B │', '└───┘   └───┘', 'after' }
  eq(drawn, screen())
  move(5)
  local lines = screen()
  eq({ 'flowchart LR', 'A --> B', '┌───┐   ┌───┐' }, vim.list_slice(lines, #lines - 5, #lines - 3))
  move(1)
  eq(drawn, screen())
  eq(BLOCK, vim.api.nvim_buf_get_lines(0, 0, -1, false))
end)

test('in a file: a block that is the whole file, in a list and in a quote', function()
  open({ '', '- item', '  ```mermaid', '  graph LR', '  A --> B', '  ```', '', '> ```mermaid', '> graph LR', '> A --> B', '> ```', '', '' }, 1)
  eq({
    '', '● item', '  ┌───┐   ┌───┐', '  │ A ├──▶│ B │', '  └───┘   └───┘', '',
    '▎ ┌───┐   ┌───┐', '▎ │ A ├──▶│ B │', '▎ └───┘   └───┘',
  }, screen())
end)

test('in a file: a reason instead of a diagram, and the option', function()
  open({ '```mermaid', 'pie', '```', '' })
  eq(true, table.concat(screen(), '\n'):find('mermaid: pie is not supported', 1, true) ~= nil)
  require('markdown-writer').setup({ render = { mermaid = false } })
  open(BLOCK)
  eq(true, vim.list_contains(screen(), 'A --> B'))
  require('markdown-writer').setup()
end)

test('the diagram in its own tab', function()
  open(BLOCK, 4)
  vim.cmd('MarkdownDiagram')
  eq({ '┌───┐   ┌───┐', '│ A ├──▶│ B │', '└───┘   └───┘' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  vim.cmd('normal q')
  eq(1, #vim.api.nvim_list_tabpages())
end)

print(('%d tests, %d failed'):format(count, failed))
os.exit(failed == 0 and 0 or 1)
