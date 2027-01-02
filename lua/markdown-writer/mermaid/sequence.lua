-- Sequence diagrams.
local M = {}

local Canvas = require('markdown-writer.mermaid.canvas')

local LABEL_WIDTHS = { 60, 52, 46, 40, 36, 32, 28, 25, 22, 20, 18, 16, 14, 12 }
local SELF_SPACE = 5 -- what a message to oneself needs besides its text

-- Longest first, so that no arrow is taken for the start of another
local ARROWS = {
  { '<<-->>', dotted = true, head = '▶', tail = true },
  { '<<->>', head = '▶', tail = true },
  { '-->>', dotted = true, head = '▶' },
  { '->>', head = '▶' },
  { '--x', dotted = true, head = '✗' },
  { '--)', dotted = true, head = '>' },
  { '-->', dotted = true },
  { '-x', head = '✗' },
  { '-)', head = '>' },
  { '->' },
}

local BLOCKS = { alt = true, opt = true, loop = true, par = true, critical = true, ['break'] = true }
local DIVIDERS = { ['else'] = true, ['and'] = true, option = true }
local IGNORED = {
  title = true, accTitle = true, accDescr = true, link = true, links = true, properties = true, details = true,
}

-- Parsing --------------------------------------------------------------------

-- The leftmost arrow in a message; one between two known names wins, since a
-- name may itself contain something like "-x"
local function split_message(line, known)
  local head, text = line:match('^(.-):(.*)$')
  head = head or line
  local first
  for at = 1, #head do
    for _, arrow in ipairs(ARROWS) do
      if head:sub(at, at + #arrow[1] - 1) == arrow[1] then
        local from = vim.trim(head:sub(1, at - 1))
        local mark, to = head:sub(at + #arrow[1]):match('^%s*([+-]?)%s*(.-)%s*$')
        if from ~= '' and to ~= '' then
          local found = { from = from, to = to, mark = mark, arrow = arrow, text = text or '' }
          if known[from] and known[to] then return found end
          first = first or found
        end
        break
      end
    end
  end
  return first
end

local function parse(source)
  local people, index, items, open = {}, {}, {}, {}
  local number, step

  local function person(id, label, actor)
    if not index[id] then
      people[#people + 1] = { label = Canvas.clean(id) }
      index[id] = #people
    end
    local entry = people[index[id]]
    if label then entry.label = Canvas.clean(label) end
    if actor then entry.actor = true end
    return index[id]
  end

  for position = 2, #source do
    local line = vim.trim(source[position])
    local word, rest = line:match('^(%a+)%f[^%a]%s*(.-)$')
    local creates = word == 'create' and rest:match('^(%a+)%s')
    if creates == 'participant' or creates == 'actor' then
      word, rest = creates, rest:match('^%a+%s+(.-)$')
    end
    local message = not (word == 'participant' or word == 'actor' or word == 'Note' or word == 'note')
      and split_message(line, index)

    if line == '' then
      -- nothing
    elseif message then
      local from, to = person(message.from), person(message.to)
      local text = Canvas.clean(message.text)
      if number then
        text[1] = number .. '. ' .. text[1]
        number = number + step
      end
      items[#items + 1] = { kind = 'message', from = from, to = to, text = text, arrow = message.arrow }
      if message.mark == '+' then items[#items + 1] = { kind = 'active', who = to, by = 1 } end
      if message.mark == '-' then items[#items + 1] = { kind = 'active', who = from, by = -1 } end
    elseif word == 'participant' or word == 'actor' then
      local id, label = rest:match('^(.-)%s+as%s+(.+)$')
      id = (id or rest):gsub('@{.*}%s*$', '')
      person(vim.trim(id), label, word == 'actor')
    elseif word == 'autonumber' then
      if rest:match('^off') then
        number = nil
      else
        local from, by = rest:match('^(%d+)%s*(%d*)')
        number, step = tonumber(from) or 1, tonumber(by) or 1
      end
    elseif word == 'activate' or word == 'deactivate' then
      items[#items + 1] = { kind = 'active', who = person(rest), by = word == 'activate' and 1 or -1 }
    elseif word == 'Note' or word == 'note' then
      local side, who, text = rest:match('^(%a+%s*o?f?)%s+([^:]+):(.*)$')
      side = side and side:match('^%a+')
      if side ~= 'over' and side ~= 'left' and side ~= 'right' then return nil, 'cannot read "' .. line .. '"' end
      local from, to
      for id in vim.gsplit(who, ',', { plain = true }) do
        local at = person(vim.trim(id))
        from, to = math.min(from or at, at), math.max(to or at, at)
      end
      items[#items + 1] = { kind = 'note', side = side, from = from, to = to, text = Canvas.clean(text) }
    elseif BLOCKS[word] then
      open[#open + 1] = word
      items[#items + 1] = { kind = 'open', word = word, text = Canvas.clean(rest) }
    elseif word == 'rect' or word == 'box' then
      open[#open + 1] = false -- only a color or a grouping: not drawn, but it has an `end`
    elseif DIVIDERS[word] then
      if not open[#open] then return nil, '"' .. word .. '" outside a block' end
      items[#items + 1] = { kind = 'divide', word = word, text = Canvas.clean(rest) }
    elseif word == 'end' then
      if #open == 0 then return nil, '"end" without a block' end
      if table.remove(open) then items[#items + 1] = { kind = 'close' } end
    elseif not IGNORED[word] and word ~= 'destroy' then
      return nil, 'cannot read "' .. line .. '"'
    end
  end
  if #open > 0 then return nil, 'a block has no "end"' end
  if #people == 0 then return nil, 'no participants' end
  return { people = people, items = items }
end

-- Layout ---------------------------------------------------------------------

-- Distances between lifelines such that labels wrapped to `limit` fit
local function measure(diagram, limit)
  local people, plan = diagram.people, { boxes = {}, gaps = {}, x = {} }
  for i, person in ipairs(people) do
    local lines, width = Canvas.wrap(person.label, math.max(limit, 12))
    plan.boxes[i] = { lines = lines, width = width + 4 }
  end
  for i = 1, #people - 1 do
    plan.gaps[i] = math.ceil((plan.boxes[i].width + plan.boxes[i + 1].width) / 2) + 1
  end

  local needs, left, right = {}, math.floor(plan.boxes[1].width / 2), math.ceil(plan.boxes[#people].width / 2)
  local depth, max_depth, widest = 0, 0, 0
  for _, item in ipairs(diagram.items) do
    if item.kind == 'message' then
      local _, width = Canvas.wrap(item.text, limit)
      if item.from ~= item.to then
        needs[#needs + 1] = { math.min(item.from, item.to), math.max(item.from, item.to), width + 3 }
      elseif item.from == #people then
        right = math.max(right, width + SELF_SPACE)
      else
        needs[#needs + 1] = { item.from, item.from + 1, width + SELF_SPACE }
      end
    elseif item.kind == 'note' then
      local _, width = Canvas.wrap(item.text, limit)
      widest = math.max(widest, width + 4)
      if item.side == 'left' and item.from == 1 then left = math.max(left, width + 5) end
      if item.side == 'right' and item.to == #people then right = math.max(right, width + 6) end
    elseif item.kind == 'open' then
      depth = depth + 1
      max_depth = math.max(max_depth, depth)
    elseif item.kind == 'close' then
      depth = depth - 1
    end
  end

  table.sort(needs, function(a, b)
    local p, q = a[2] - a[1], b[2] - b[1]
    if p ~= q then return p < q end
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[3] > b[3]
  end)
  for _, need in ipairs(needs) do
    local missing, count = need[3], need[2] - need[1]
    for i = need[1], need[2] - 1 do missing = missing - plan.gaps[i] end
    for i = need[1], need[2] - 1 do
      if missing <= 0 then break end
      local share = math.ceil(missing / count)
      plan.gaps[i], missing, count = plan.gaps[i] + share, missing - share, count - 1
    end
  end

  plan.margin = max_depth > 0 and max_depth + 1 or 0
  plan.x[1] = plan.margin + left
  for i, gap in ipairs(plan.gaps) do plan.x[i + 1] = plan.x[i] + gap end
  plan.width = math.max(plan.x[#people] + right, plan.margin + widest) + plan.margin
  plan.limit = limit
  return plan
end

local function draw(diagram, plan)
  local canvas, x, y = Canvas.new(), plan.x, 0
  local people = diagram.people

  local function heads(top)
    local height = 0
    for _, box in ipairs(plan.boxes) do height = math.max(height, #box.lines) end
    for i, box in ipairs(plan.boxes) do
      local left = x[i] - math.floor(box.width / 2)
      local corners = people[i].actor and { '╭', '╮', '╰', '╯' } or nil
      canvas:box(left, y, box.width, height + 2, 'MarkdownWriterDiagramBorder', corners)
      for line, text in ipairs(box.lines) do
        local pad = math.floor((box.width - vim.api.nvim_strwidth(text)) / 2)
        canvas:put(left + pad, y + line, text, 'MarkdownWriterDiagramText')
      end
      canvas:put(x[i], top and y + height + 1 or y, top and '┬' or '┴', 'MarkdownWriterDiagramBorder')
    end
    y = y + height + 2
  end

  local function message(item)
    local hl, a, b = 'MarkdownWriterDiagramEdge', x[item.from], x[item.to]
    local line = item.arrow.dotted and '┄' or '─'
    if a == b then
      local after = x[item.from + 1] or plan.width - plan.margin
      local lines = Canvas.wrap(item.text, after - a - SELF_SPACE)
      local rows = math.max(#lines, 2)
      for i = 1, rows do
        if i == 1 then
          canvas:put(a, y, '├' .. line .. '╮', hl)
        elseif i == rows then
          local head = item.arrow.head == '▶' and '◀' or item.arrow.head == '>' and '<' or item.arrow.head
          canvas:put(a + 1, y, (head or line) .. '╯', hl)
        else
          canvas:put(a + 2, y, '│', hl)
        end
        if lines[i] then canvas:put(a + 4, y, lines[i], 'MarkdownWriterDiagramLabel') end
        y = y + 1
      end
      return
    end

    local left, right = math.min(a, b), math.max(a, b)
    local lines, width = Canvas.wrap(item.text, right - left - 3)
    if width > 0 then
      for _, text in ipairs(lines) do
        canvas:put(left + math.floor((right - left - 1 - width) / 2), y, ' ' .. text .. ' ', 'MarkdownWriterDiagramLabel')
        y = y + 1
      end
    end
    canvas:put(left + 1, y, line:rep(right - left - 1), hl)
    for i = math.min(item.from, item.to) + 1, math.max(item.from, item.to) - 1 do canvas:put(x[i], y, '┼', hl) end
    canvas:put(a, y, a < b and '├' or '┤', hl)
    local function point(at_right, char)
      if char == '▶' and not at_right then char = '◀' end
      if char == '>' and not at_right then char = '<' end
      canvas:put(at_right and right - 1 or left + 1, y, char, hl)
    end
    if item.arrow.head then point(b > a, item.arrow.head) end
    if item.arrow.tail then point(a > b, item.arrow.head) end
    y = y + 1
  end

  local function note(item)
    local from, to = x[item.from], x[item.to]
    local room = plan.width - 2 * plan.margin
    local lines, width = Canvas.wrap(item.text, math.min(math.max(plan.limit, to - from - 1), room - 4))
    width = math.max(width + 4, item.side == 'over' and item.from ~= item.to and to - from + 3 or 0)
    width = math.min(width, room)
    local left = item.side == 'left' and from - width - 1 or item.side == 'right' and to + 2
      or math.floor((from + to - width + 1) / 2)
    left = math.max(plan.margin, math.min(left, plan.width - plan.margin - width))
    canvas:box(left, y, width, #lines + 2, 'MarkdownWriterDiagramNote')
    for i, text in ipairs(lines) do
      canvas:put(left + 1, y + i, (' '):rep(width - 2))
      canvas:put(left + 2, y + i, text, 'MarkdownWriterDiagramText')
    end
    y = y + #lines + 2
  end

  local frames = {}
  local function bar(frame, left, fill, right, word, text)
    local hl, inner = 'MarkdownWriterDiagramFrame', frame.right - frame.left - 1
    canvas:put(frame.left, y, left .. fill:rep(inner) .. right, hl)
    if word then
      canvas:put(frame.left + 2, y, ' ' .. word .. ' ', hl)
      local start = #word + 3
      local lines, width = Canvas.wrap(text, math.max(inner - start - 3, 8))
      for i, line in ipairs(lines) do
        if i > 1 then y = y + 1 end
        if width > 0 then canvas:put(frame.left + start + 1, y, line .. ' ', 'MarkdownWriterDiagramLabel') end
      end
    end
    y = y + 1
  end

  heads(true)
  local top, active, runs = y, {}, {}
  for _, item in ipairs(diagram.items) do
    if item.kind == 'message' then
      message(item)
    elseif item.kind == 'note' then
      note(item)
    elseif item.kind == 'active' then
      local starts = active[item.who] or {}
      active[item.who] = starts
      if item.by > 0 then
        starts[#starts + 1] = y
      elseif #starts > 0 then
        runs[#runs + 1] = { item.who, table.remove(starts), y - 1 }
      end
    elseif item.kind == 'open' then
      local frame = { left = #frames, right = plan.width - 1 - #frames, top = y }
      frames[#frames + 1] = frame
      bar(frame, '╭', '─', '╮', item.word, item.text)
    elseif item.kind == 'divide' then
      bar(frames[#frames], '├', '┄', '┤', item.word, item.text)
    elseif item.kind == 'close' then
      local frame = table.remove(frames)
      bar(frame, '╰', '─', '╯')
      for row = frame.top + 1, y - 2 do
        for _, side in ipairs({ frame.left, frame.right }) do
          if canvas:is_empty(side, row) then canvas:put(side, row, '│', 'MarkdownWriterDiagramFrame') end
        end
      end
    end
  end
  for who, starts in pairs(active) do
    for _, start in ipairs(starts) do runs[#runs + 1] = { who, start, y - 1 } end
  end

  for _, run in ipairs(runs) do
    for row = run[2], run[3] do
      if canvas:is_empty(x[run[1]], row) then canvas:put(x[run[1]], row, '┃', 'MarkdownWriterDiagramBorder') end
    end
  end
  for i in ipairs(people) do
    for row = top, y - 1 do
      if canvas:is_empty(x[i], row) then canvas:put(x[i], row, '│', 'MarkdownWriterDiagramLine') end
    end
  end
  heads(false)
  return canvas:lines()
end

function M.render(source, width)
  local diagram, problem = parse(source)
  if not diagram then return nil, problem end
  for _, limit in ipairs(LABEL_WIDTHS) do
    local plan = measure(diagram, limit)
    if plan.width <= width then return draw(diagram, plan) end
  end
  return nil, 'too wide for this window'
end

return M
