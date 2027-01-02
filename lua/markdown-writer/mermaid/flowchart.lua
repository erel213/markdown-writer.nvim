-- Flowcharts: reads the text into nodes, edges and subgraphs. layout.lua draws them.
local M = {}

local Canvas = require('markdown-writer.mermaid.canvas')
local layout = require('markdown-writer.mermaid.layout')

-- Longest opening first
local SHAPES = {
  { '(((', ')))', 'round' },
  { '([', '])', 'round' },
  { '((', '))', 'round' },
  { '[[', ']]', 'double' },
  { '[(', ')]', 'database' },
  { '{{', '}}', 'decision' },
  { '[/', '/]', 'box', '\\]' },
  { '[\\', '\\]', 'box', '/]' },
  { '[', ']', 'box' },
  { '(', ')', 'round' },
  { '{', '}', 'decision' },
  { '>', ']', 'box' },
}

-- The names used by the A@{ shape: ... } syntax
local NAMED_SHAPES = {
  rounded = 'round', stadium = 'round', circle = 'round', event = 'round', terminal = 'round', pill = 'round',
  cyl = 'database', cylinder = 'database', database = 'database', db = 'database',
  diam = 'decision', diamond = 'decision', decision = 'decision', question = 'decision', hex = 'decision',
  hexagon = 'decision', subproc = 'double', subprocess = 'double', subroutine = 'double',
}

local IGNORED = {
  classDef = true, class = true, style = true, linkStyle = true, click = true, direction = true,
  accTitle = true, accDescr = true,
}

-- One statement per entry: split at `;` and line ends, but not inside quotes
local function statements(source)
  local out, text, quoted = {}, {}, false
  local function finish()
    local statement = vim.trim(table.concat(text))
    if statement ~= '' then out[#out + 1] = statement end
    text = {}
  end
  for _, line in ipairs(source) do
    for piece in line:gmatch('[^";]*[";]?') do
      local last = piece:sub(-1)
      if last == '"' then
        quoted = not quoted
      elseif last == ';' and not quoted and not piece:find('[&#]%w+;$') then
        piece = piece:sub(1, -2)
        text[#text + 1] = piece
        piece = nil
        finish()
      end
      text[#text + 1] = piece
    end
    if quoted then text[#text + 1] = '\n' else finish() end
  end
  finish()
  return out
end

-- Everything up to `close`, where the text may be quoted. Returns it and the next position.
local function read_label(text, at, close, other)
  local quoted = text:match('^%s*"[^"]*"%s*()', at)
  if quoted then
    for _, ending in ipairs({ close, other }) do
      if text:sub(quoted, quoted + #ending - 1) == ending then return text:sub(at, quoted - 1), quoted + #ending end
    end
  end
  local stop = text:find(close, at, true)
  local other_stop = other and text:find(other, at, true)
  if other_stop and (not stop or other_stop < stop) then stop = other_stop end
  if stop then return text:sub(at, stop - 1), stop + #close end
end

local function read_id(text, at)
  local stop = at
  while stop <= #text do
    local char, after = text:sub(stop, stop), text:sub(stop + 1, stop + 1)
    local inside = char:find('[%w_\128-\255]')
      or stop > at and char:find('[-./:]') and after:find('[%w_\128-\255]') and not (char == ':' and after == ':')
    if not inside then break end
    stop = stop + 1
  end
  if stop > at then return text:sub(at, stop - 1), stop end
end

local LINKS = {
  { body = '%-%-+', open = '^%-%-', base = 2, style = 'solid' },
  { body = '==+', open = '^==', base = 2, style = 'thick' },
  { body = '%-%.+%-', open = '^%-%.', base = 3, style = 'dotted', close = '%.+%-' },
}

local function read_link(text, at)
  local hidden = text:match('^~~~+()', at)
  if hidden then return { hidden = true, style = 'solid', length = 1 }, hidden end

  local link = {}
  local tail = text:match('^[<ox]', at)
  local start = tail and at + 1 or at
  for _, kind in ipairs(LINKS) do
    if text:find(kind.open, start) then
      link.style, link.tail = kind.style, tail
      local body, head, stop = text:match('^(' .. kind.body .. ')([>ox]?)()', start)
      -- "--x" is a head, "-- xyz -->" and "--xyz" are not
      if head and head:find('[ox]') and text:find('^[^%s|]', stop) then head, stop = '', stop - 1 end
      if body and head == '' and kind.style ~= 'dotted' and #body == 2 then body = nil end
      if not body then
        local from = start + 2
        local pattern = '()(' .. (kind.close or kind.body) .. ')([>ox]?)()'
        local search = text:match('^%s*"[^"]*"()', from) or from
        local label_end
        label_end, body, head, stop = text:match(pattern, search)
        if not body then return nil end
        link.label = text:sub(from, label_end - 1)
        if kind.style == 'dotted' then body = '-' .. body end
      end
      link.head = head ~= '' and head or nil
      link.length = math.max(1, #body - kind.base + (link.head and 1 or 0))
      local label, after = text:match('^%s*|([^|]*)|()', stop)
      if label then link.label, stop = label, after end
      return link, stop
    end
  end
end

local function parse(source)
  local graph = { nodes = {}, edges = {}, clusters = {} }
  local by_id, cluster_ids, stack = {}, {}, {}
  local list = statements(source)

  local direction = list[1]:match('^%S+%s+(%u%u)%f[%W]') or 'TB'
  graph.direction = direction == 'TD' and 'TB' or direction
  if not ({ TB = true, BT = true, LR = true, RL = true })[graph.direction] then
    return nil, 'unknown direction ' .. direction
  end

  local function skip(text, at)
    return text:match('^%s*()', at)
  end

  local function read_node(text, at)
    local id, next_at = read_id(text, skip(text, at))
    if not id then return nil end
    local node = by_id[id]
    if not node then
      node = { id = id, text = Canvas.clean(id), shape = 'box' }
      by_id[id] = node
      graph.nodes[#graph.nodes + 1] = node
    end
    node.cluster = node.cluster or stack[#stack]

    local attributes, after = text:match('^@(%b{})()', next_at)
    if attributes then
      local label = attributes:match('label:%s*("[^"]*")') or attributes:match('label:%s*([^,}]+)')
      if label then node.text = Canvas.clean(label) end
      node.shape = NAMED_SHAPES[attributes:match('shape:%s*([%w-]+)')] or node.shape
      next_at = after
    else
      for _, shape in ipairs(SHAPES) do
        if text:sub(next_at, next_at + #shape[1] - 1) == shape[1] then
          local label, stop = read_label(text, next_at + #shape[1], shape[2], shape[4])
          if label then
            node.text, node.shape, next_at = Canvas.clean(label), shape[3], stop
            break
          end
        end
      end
    end
    return node, text:match('^:::[%w_-]+()', next_at) or next_at
  end

  local function read_nodes(text, at)
    local nodes = {}
    repeat
      local node, next_at = read_node(text, at)
      if not node then return nil end
      nodes[#nodes + 1] = node
      at = skip(text, next_at)
      local more = text:sub(at, at) == '&'
      if more then at = at + 1 end
    until not more
    return nodes, at
  end

  for index = 2, #list do
    local text = list[index]
    local word = text:match('^(%a+)%f[^%w_-]')
    local used_as_node = word and text:find('^%s*[-=<~%[({&]', #word + 1)
    if word == 'subgraph' then
      local rest = vim.trim(text:sub(#word + 1))
      local id, title = rest:match('^([%w_-]+)%s*%[(.*)%]$')
      title = Canvas.clean(title or rest)
      local cluster = { title = table.concat(title, ' '), parent = stack[#stack] }
      graph.clusters[#graph.clusters + 1] = cluster
      cluster_ids[id or rest] = true
      stack[#stack + 1] = cluster
    elseif word == 'end' and not used_as_node then
      if #stack == 0 then return nil, '"end" without a subgraph' end
      table.remove(stack)
    elseif not (IGNORED[word] and not used_as_node) then
      local from, at = read_nodes(text, 1)
      while from and at <= #text do
        local link, to
        link, at = read_link(text, at)
        if not link then from = nil break end
        to, at = read_nodes(text, at)
        if not to then from = nil break end
        local label = link.label and Canvas.clean(link.label)
        if label and table.concat(label) == '' then label = nil end
        for _, a in ipairs(from) do
          for _, b in ipairs(to) do
            graph.edges[#graph.edges + 1] = {
              from = a, to = b, text = label, style = link.style, head = link.head, tail = link.tail,
              length = link.length, hidden = link.hidden,
            }
          end
        end
        from = to
      end
      if not from then return nil, 'cannot read "' .. text:gsub('\n', ' ') .. '"' end
    end
  end
  if #stack > 0 then return nil, 'a subgraph has no "end"' end
  for id in pairs(cluster_ids) do
    if by_id[id] then return nil, 'links to a subgraph are not supported' end
  end
  if #graph.nodes == 0 then return nil, 'empty diagram' end
  return graph
end

M.parse = parse

function M.render(source, width)
  local graph, problem = parse(source)
  if not graph then return nil, problem end
  if #graph.nodes > 150 or #graph.edges > 300 then return nil, 'too large to draw' end

  local attempts = {}
  if graph.direction == 'LR' or graph.direction == 'RL' then
    for _, wrap in ipairs({ 40, 28, 20 }) do attempts[#attempts + 1] = { graph.direction, wrap } end
  end
  -- A chart that is too wide from left to right often fits from top to bottom
  local vertical = graph.direction == 'BT' and 'BT' or 'TB'
  for _, wrap in ipairs({ 40, 28, 20, 14 }) do attempts[#attempts + 1] = { vertical, wrap } end

  for _, attempt in ipairs(attempts) do
    local lines
    lines, problem = layout.draw(graph, { direction = attempt[1], wrap = attempt[2], width = width })
    if lines then return lines end
  end
  return nil, problem
end

return M
