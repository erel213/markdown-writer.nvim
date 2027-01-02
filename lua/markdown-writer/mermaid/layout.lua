-- Layered graph layout, for flowcharts. Ranks follow each other along the main
-- axis (down, or to the right), and the nodes of a rank lie along the cross axis.
--
--  1. Turn edges around that would close a cycle, and give every node a rank.
--  2. Put a vertex in each rank that an edge passes, so edges only join
--     neighbouring ranks. An edge's label is such a vertex too.
--  3. Order each rank so that few edges cross. Subgraphs stay in one piece.
--  4. Find cross positions: every rule is "b is at least d after a", so the
--     average of a solution pushed forward and one pushed back is valid too.
--  5. Give the sideways part of each edge a track of its own between two ranks.
local M = {}

local Canvas = require('markdown-writer.mermaid.canvas')

local CORNERS = {
  round = { '╭', '╮', '╰', '╯' },
  database = { '╭', '╮', '╰', '╯' },
  decision = { '╱', '╲', '╲', '╱' },
}
local SWEEPS = 12
local PASSES = 8 -- even, so that the last one aligns nodes with what leads to them
local LONG_WORD = 24 -- longer words may be split

-- Only a very long word is split, so the text may come out wider than asked
local function wrap(lines, width)
  for _, line in ipairs(lines) do
    for word in line:gmatch('%S+') do
      width = math.max(width, math.min(vim.api.nvim_strwidth(word), LONG_WORD))
    end
  end
  return Canvas.wrap(lines, width)
end

-- 1. Ranks -------------------------------------------------------------------

local function rank_nodes(graph)
  local out, incoming, edges, loops = {}, {}, {}, {}
  for _, node in ipairs(graph.nodes) do out[node], incoming[node] = {}, 0 end
  for _, edge in ipairs(graph.edges) do
    if edge.from == edge.to then
      loops[edge.from] = loops[edge.from] or {}
      table.insert(loops[edge.from], edge)
    else
      local link = { edge = edge, a = edge.from, b = edge.to }
      edges[#edges + 1] = link
      table.insert(out[edge.from], link)
      incoming[edge.to] = incoming[edge.to] + 1
    end
  end

  local state, order = {}, {}
  local function visit(node)
    state[node] = 'open'
    for _, link in ipairs(out[node]) do
      local target = link.edge.to
      if state[target] == 'open' then
        link.back, link.a, link.b = true, link.b, link.a
      elseif not state[target] then
        visit(target)
      end
    end
    state[node] = 'done'
    table.insert(order, 1, node)
  end
  for pass = 1, 2 do -- start where nothing leads to
    for _, node in ipairs(graph.nodes) do
      if not state[node] and (pass == 2 or incoming[node] == 0) then visit(node) end
    end
  end

  local rank, next_links, has_previous = {}, {}, {}
  for _, node in ipairs(graph.nodes) do rank[node], next_links[node] = 1, {} end
  for _, link in ipairs(edges) do
    link.length = math.max(link.edge.length or 1, link.edge.text and 2 or 1)
    table.insert(next_links[link.a], link)
    has_previous[link.b] = true
  end
  for _, node in ipairs(order) do
    for _, link in ipairs(next_links[node]) do
      rank[link.b] = math.max(rank[link.b], rank[node] + link.length)
    end
  end
  -- Move nodes that nothing leads to next to what they lead to
  for _, node in ipairs(order) do
    if not has_previous[node] and #next_links[node] > 0 then
      local nearest = math.huge
      for _, link in ipairs(next_links[node]) do nearest = math.min(nearest, rank[link.b] - link.length) end
      rank[node] = nearest
    end
  end

  -- Nodes without edges would make one long row, so make a block of them
  local alone = {}
  for _, node in ipairs(graph.nodes) do
    if not has_previous[node] and #next_links[node] == 0 then
      local key = node.cluster or graph
      alone[key] = alone[key] or {}
      table.insert(alone[key], node)
    end
  end
  for _, nodes in pairs(alone) do
    local per_rank = math.max(3, math.ceil(math.sqrt(#nodes)))
    for i, node in ipairs(nodes) do rank[node] = math.floor((i - 1) / per_rank) + 1 end
  end
  return rank, edges, loops
end

-- 2. Vertices ----------------------------------------------------------------

local function ancestors(cluster)
  local list = {}
  while cluster do
    table.insert(list, 1, cluster)
    cluster = cluster.parent
  end
  return list
end

local function common_cluster(a, b)
  local p, q, common = ancestors(a), ancestors(b), nil
  for i = 1, math.min(#p, #q) do
    if p[i] ~= q[i] then break end
    common = p[i]
  end
  return common
end

local function build(graph, options)
  local horizontal = options.direction == 'LR' or options.direction == 'RL'
  local rank, links, loops = rank_nodes(graph)
  local g = { ranks = {}, segments = {}, clusters = {}, horizontal = horizontal }
  local vertex_of = {}

  local function add(vertex)
    g.ranks[vertex.rank] = g.ranks[vertex.rank] or {}
    vertex.before, vertex.after, vertex.index = {}, {}, #g.ranks[vertex.rank] + 1
    table.insert(g.ranks[vertex.rank], vertex)
    return vertex
  end

  local deepest = 1
  for _, node in ipairs(graph.nodes) do deepest = math.max(deepest, rank[node]) end
  for r = 1, deepest do g.ranks[r] = {} end

  local has_back = {}
  for _, link in ipairs(links) do
    if link.back then has_back[link.a], has_back[link.b] = true, true end
  end

  for _, node in ipairs(graph.nodes) do
    local lines, width = wrap(node.text, options.wrap)
    for _, edge in ipairs(loops[node] or {}) do
      local extra, extra_width = wrap({ '↻ ' .. table.concat(edge.text or {}, ' ') }, options.wrap)
      vim.list_extend(lines, extra)
      width = math.max(width, extra_width)
    end
    width = math.max(width, 1) + 4
    local height = #lines + 2
    if has_back[node] then
      if horizontal then height = math.max(height, 4) else width = math.max(width, 7) end
    end
    local cross, main = horizontal and height or width, horizontal and width or height
    local port, back_port = math.floor((cross - 1) / 2), cross - 2
    if has_back[node] then port = math.min(port, back_port - (horizontal and 1 or 2)) end
    vertex_of[node] = add({
      kind = 'node', node = node, lines = lines, cross = cross, main = main, rank = rank[node],
      port = port, back_port = back_port, cluster = node.cluster,
    })
  end

  for _, link in ipairs(links) do
    local edge, previous = link.edge, vertex_of[link.a]
    local last = vertex_of[link.b]
    local cluster = common_cluster(link.a.cluster, link.b.cluster)
    local label_rank = edge.text and math.floor((previous.rank + last.rank) / 2)
    for r = previous.rank + 1, last.rank do
      local vertex = last
      if r < last.rank then
        vertex = { kind = 'pass', edge = edge, cross = 1, main = 0, port = 0, rank = r, cluster = cluster }
        if r == label_rank then
          local lines, width = wrap(edge.text, math.min(options.wrap, 24))
          vertex.kind, vertex.lines = 'label', lines
          vertex.cross = horizontal and #lines or width
          vertex.main = horizontal and width + 2 or #lines
          vertex.port = math.floor((vertex.cross - 1) / 2)
        end
        add(vertex)
      end
      local segment = {
        a = previous, b = vertex, edge = edge, back = link.back,
        a_port = previous.port, b_port = vertex.port, -- those at nodes are set by `arrivals`
      }
      if previous.kind == 'node' then segment.a_mark = link.back and edge.head or not link.back and edge.tail or nil end
      if vertex.kind == 'node' then segment.b_mark = link.back and edge.tail or not link.back and edge.head or nil end
      table.insert(previous.after, segment)
      table.insert(vertex.before, segment)
      table.insert(g.segments, segment)
      previous = vertex
    end
  end

  -- Subgraphs take part in every rank between their first and last, so that
  -- nothing else ends up inside their box
  local boxes = {}
  for r, vertices in ipairs(g.ranks) do
    for _, vertex in ipairs(vertices) do
      for _, cluster in ipairs(ancestors(vertex.cluster)) do
        local box = boxes[cluster]
        if not box then
          box = { cluster = cluster, first = r, last = r, present = {}, children = {} }
          boxes[cluster] = box
          g.clusters[#g.clusters + 1] = box
        end
        box.last = r
        box.present[r] = true
      end
    end
  end
  for _, box in ipairs(g.clusters) do
    box.parent = boxes[box.cluster.parent]
    if box.parent then table.insert(box.parent.children, box) end
    for r = box.first, box.last do
      if not box.present[r] then
        add({ kind = 'spacer', cross = 1, main = 0, port = 0, rank = r, cluster = box.cluster })
        for _, cluster in ipairs(ancestors(box.cluster)) do boxes[cluster].present[r] = true end
      end
    end
  end
  for _, vertices in ipairs(g.ranks) do
    for _, vertex in ipairs(vertices) do
      vertex.boxes = {}
      for i, cluster in ipairs(ancestors(vertex.cluster)) do vertex.boxes[i] = boxes[cluster] end
    end
  end
  return g
end

-- 3. Order -------------------------------------------------------------------

local function crossings(g)
  local total = 0
  for _, vertices in ipairs(g.ranks) do
    local pairs_ = {}
    for _, vertex in ipairs(vertices) do
      for _, segment in ipairs(vertex.after) do pairs_[#pairs_ + 1] = { vertex.index, segment.b.index } end
    end
    for i = 1, #pairs_ do
      for j = i + 1, #pairs_ do
        local p, q = pairs_[i], pairs_[j]
        if (p[1] - q[1]) * (p[2] - q[2]) < 0 then total = total + 1 end
      end
    end
  end
  return total
end

local function order(g)
  local function place(vertex)
    return (vertex.index - 0.5) / #g.ranks[vertex.rank]
  end
  local sequence = {}
  for _, vertices in ipairs(g.ranks) do
    for _, vertex in ipairs(vertices) do
      sequence[#sequence + 1] = vertex
      vertex.id = #sequence
    end
  end

  -- One position per subgraph for all ranks, so that two never change sides
  local function place_boxes()
    for _, box in ipairs(g.clusters) do box.sum, box.count = 0, 0 end
    for _, vertex in ipairs(sequence) do
      for _, box in ipairs(vertex.boxes) do
        box.sum, box.count = box.sum + place(vertex), box.count + 1
      end
    end
    for i, box in ipairs(g.clusters) do box.key, box.id = box.sum / box.count, i end
  end

  local function compare(a, b)
    local depth = 1
    while a.boxes[depth] and a.boxes[depth] == b.boxes[depth] do depth = depth + 1 end
    local p, q = a.boxes[depth], b.boxes[depth]
    local p_key, q_key = p and p.key or a.key, q and q.key or b.key
    if p_key ~= q_key then return p_key < q_key end
    if (p ~= nil) ~= (q ~= nil) then return p ~= nil end
    if p and q then return p.id < q.id end
    return a.id < b.id
  end

  local function sweep(down)
    place_boxes()
    for step = 1, #g.ranks do
      local vertices = g.ranks[down and step or #g.ranks + 1 - step]
      for _, vertex in ipairs(vertices) do
        local sum, links = 0, down and vertex.before or vertex.after
        for _, segment in ipairs(links) do sum = sum + place(down and segment.a or segment.b) end
        vertex.key = #links > 0 and sum / #links or place(vertex)
      end
      table.sort(vertices, compare)
      for i, vertex in ipairs(vertices) do vertex.index = i end
    end
  end

  local best, best_count
  for i = 1, SWEEPS do
    sweep(i % 2 == 1)
    local count = crossings(g)
    if not best_count or count < best_count then
      best, best_count = {}, count
      for _, vertex in ipairs(sequence) do best[vertex] = vertex.index end
    end
    if count == 0 and i >= 2 then break end
  end
  for _, vertices in ipairs(g.ranks) do
    table.sort(vertices, function(a, b) return best[a] < best[b] end)
    for i, vertex in ipairs(vertices) do vertex.index = i end
  end
end

-- Where edges arrive at a node. Sources share a place only if they lead to
-- exactly the same nodes; else a line could be followed to a wrong one.
local function arrivals(g)
  local function family(segment)
    return (segment.back and 1 or 0) .. segment.edge.style .. (segment.edge.hidden and 'hidden' or '')
  end
  local function key(segment)
    local ids = {}
    for _, other in ipairs(segment.a.after) do
      if family(other) == family(segment) then ids[#ids + 1] = other.b.id end
    end
    table.sort(ids)
    return family(segment) .. ':' .. table.concat(ids, ',')
  end

  local step = g.horizontal and 1 or 2
  for _, vertices in ipairs(g.ranks) do
    for _, vertex in ipairs(vertices) do
      if vertex.kind == 'node' and #vertex.before > 0 then
        -- Edges that go back keep to the far side, as they do where they end
        table.sort(vertex.before, function(a, b)
          if a.back ~= b.back then return not a.back end
          if a.a.index ~= b.a.index then return a.a.index < b.a.index end
          return family(a) < family(b)
        end)
        local slots, count = {}, 0
        for _, segment in ipairs(vertex.before) do
          local name = key(segment)
          if not slots[name] then slots[name], count = count, count + 1 end
          segment.slot = slots[name]
        end
        local cross = math.max(vertex.cross, (count - 1) * step + (g.horizontal and 3 or 5))
        if cross > vertex.cross then
          vertex.port = vertex.port + math.floor((cross - vertex.cross) / 2)
          vertex.back_port = vertex.back_port + math.floor((cross - vertex.cross) / 2)
          vertex.cross = cross
        end
        local first = math.floor((cross - 1 - (count - 1) * step) / 2)
        for _, segment in ipairs(vertex.before) do segment.b_port = first + segment.slot * step end
      end
    end
  end
  for _, segment in ipairs(g.segments) do
    if segment.a.kind == 'node' then segment.a_port = segment.back and segment.a.back_port or segment.a.port end
  end
end

-- 4. Cross positions ---------------------------------------------------------

local function median(values)
  table.sort(values)
  local middle = math.floor((#values + 1) / 2)
  return #values % 2 == 1 and values[middle] or math.floor((values[middle] + values[middle + 1]) / 2)
end

local function position(g)
  local variables, rules = {}, {}
  local pad = g.horizontal and 1 or 2
  local function variable(entry)
    entry.rules_out, entry.rules_in, entry.waiting = {}, {}, 0
    variables[#variables + 1] = entry
    return entry
  end
  local function rule(a, b, distance)
    local entry = { a = a, b = b, distance = distance }
    rules[#rules + 1] = entry
    table.insert(a.rules_out, entry)
    table.insert(b.rules_in, entry)
    b.waiting = b.waiting + 1
  end

  for _, box in ipairs(g.clusters) do
    box.low, box.high = variable({ side = 'low' }), variable({ side = 'high' })
    local title = vim.api.nvim_strwidth(box.cluster.title)
    rule(box.low, box.high, g.horizontal and 2 or title > 0 and title + 5 or 2)
  end
  for _, box in ipairs(g.clusters) do
    if box.parent then
      rule(box.parent.low, box.low, pad)
      rule(box.high, box.parent.high, pad)
    end
  end
  for _, vertices in ipairs(g.ranks) do
    for i, vertex in ipairs(vertices) do
      variable(vertex)
      local box = vertex.boxes[#vertex.boxes]
      if box then
        rule(box.low, vertex, pad)
        rule(vertex, box.high, vertex.cross - 1 + pad)
      end
      local previous = vertices[i - 1]
      if previous then
        local depth = 1
        while previous.boxes[depth] and previous.boxes[depth] == vertex.boxes[depth] do depth = depth + 1 end
        local p, q = previous.boxes[depth], vertex.boxes[depth]
        local gap = g.horizontal and 1 or 2
        rule(p and p.high or previous, q and q.low or vertex, (p and 1 or previous.cross) + gap)
      end
    end
  end

  local sorted, ready = {}, {}
  for _, entry in ipairs(variables) do
    if entry.waiting == 0 then ready[#ready + 1] = entry end
  end
  while #ready > 0 do
    local entry = table.remove(ready)
    sorted[#sorted + 1] = entry
    for _, r in ipairs(entry.rules_out) do
      r.b.waiting = r.b.waiting - 1
      if r.b.waiting == 0 then ready[#ready + 1] = r.b end
    end
  end
  assert(#sorted == #variables, 'contradicting positions')

  local function settle(wish)
    local forward, backward = {}, {}
    for i = 1, #sorted do
      local entry = sorted[i]
      local at = wish[entry] or -math.huge
      for _, r in ipairs(entry.rules_in) do at = math.max(at, forward[r.a] + r.distance) end
      forward[entry] = at
    end
    for i = #sorted, 1, -1 do
      local entry = sorted[i]
      local at = wish[entry] or math.huge
      for _, r in ipairs(entry.rules_out) do at = math.min(at, backward[r.b] - r.distance) end
      backward[entry] = at
    end
    -- The sides of a subgraph have no wish of their own: close them around the contents
    for i = #sorted, 1, -1 do
      local entry = sorted[i]
      if entry.side == 'low' then
        local at = math.huge
        for _, r in ipairs(entry.rules_out) do at = math.min(at, forward[r.b] - r.distance) end
        forward[entry] = at
      end
    end
    for i = 1, #sorted do
      local entry = sorted[i]
      if entry.side == 'high' then
        local at = -math.huge
        for _, r in ipairs(entry.rules_in) do at = math.max(at, backward[r.a] + r.distance) end
        backward[entry] = at
      end
    end
    for _, entry in ipairs(sorted) do entry.at = math.floor((forward[entry] + backward[entry]) / 2) end
  end

  local wish = {}
  for _, vertices in ipairs(g.ranks) do
    local at = 0
    for _, vertex in ipairs(vertices) do
      wish[vertex] = at
      at = at + vertex.cross + 2
    end
  end
  settle(wish)
  -- One rank at a time, so that a chain of nodes ends up in a straight line
  for pass = 1, PASSES do
    local down = pass % 2 == 0
    for step = 1, #g.ranks do
      wish = {}
      for _, entry in ipairs(variables) do
        if not entry.side then wish[entry] = entry.at end
      end
      local moved = false
      for _, vertex in ipairs(g.ranks[down and step or #g.ranks + 1 - step]) do
        local values = {}
        for _, s in ipairs(down and vertex.before or vertex.after) do
          values[#values + 1] = down and s.a.at + s.a_port - s.b_port or s.b.at + s.b_port - s.a_port
        end
        if #values > 0 then
          wish[vertex] = median(values)
          moved = moved or wish[vertex] ~= vertex.at
        end
      end
      if moved then settle(wish) end
    end
  end

  -- Close the boxes, then start at 0
  for i = #sorted, 1, -1 do
    local entry = sorted[i]
    if entry.side == 'low' then
      entry.at = math.huge
      for _, r in ipairs(entry.rules_out) do
        if r.b.side ~= 'high' then entry.at = math.min(entry.at, r.b.at - r.distance) end
      end
    end
  end
  for _, entry in ipairs(sorted) do
    if entry.side == 'high' then
      entry.at = -math.huge
      for _, r in ipairs(entry.rules_in) do entry.at = math.max(entry.at, r.a.at + r.distance) end
    end
  end
  local low, high = math.huge, 0
  for _, entry in ipairs(sorted) do low = math.min(low, entry.at) end
  for _, entry in ipairs(sorted) do
    entry.at = entry.at - low
    high = math.max(high, entry.at + (entry.cross or 1))
  end
  g.cross = high
end

-- 5. Tracks ------------------------------------------------------------------

-- Edges that leave one port share a track, and so do those of several sources
-- with exactly the same targets. Any other sharing would suggest false links.
local function assign_tracks(g, r)
  local sources, list = {}, {}
  for _, vertex in ipairs(g.ranks[r]) do
    for _, segment in ipairs(vertex.after) do
      if not segment.edge.hidden then
        local from, to = vertex.at + segment.a_port, segment.b.at + segment.b_port
        local key = from .. segment.edge.style
        local group = sources[key]
        if not group then
          group = { from = { from }, to = {}, style = segment.edge.style, segments = {} }
          sources[key] = group
          list[#list + 1] = group
        end
        group.to[to] = true
        table.insert(group.segments, segment)
      end
    end
  end

  local merged, groups = {}, {}
  for _, group in ipairs(list) do
    local targets = vim.tbl_keys(group.to)
    table.sort(targets)
    local key = group.style .. table.concat(targets, ',')
    local other = merged[key]
    if other then
      table.insert(other.from, group.from[1])
      vim.list_extend(other.segments, group.segments)
    else
      merged[key] = group
      groups[#groups + 1] = group
    end
  end

  local bent = {}
  for _, group in ipairs(groups) do
    group.low, group.high = math.huge, -math.huge
    for _, at in ipairs(group.from) do group.low, group.high = math.min(group.low, at), math.max(group.high, at) end
    local first = group.from[1]
    for at in pairs(group.to) do group.low, group.high = math.min(group.low, at), math.max(group.high, at) end
    group.right = group.high > first
    group.key = group.right and -first or first
    if group.high > group.low then bent[#bent + 1] = group end
  end
  table.sort(bent, function(a, b)
    if a.right ~= b.right then return a.right end
    if a.key ~= b.key then return a.key < b.key end
    return a.style < b.style
  end)

  -- A line that goes on below its track must not run into another that starts
  -- in the same column, so that other one has to turn first
  local function blocks(a, b)
    if a == b then return false end
    for _, at in ipairs(a.from) do
      if b.to[at] and not vim.list_contains(b.from, at) then return true end
    end
    return false
  end

  local left, track, clash = #bent, 0, false
  while left > 0 do
    local placed, waiting = {}, {}
    for _, group in ipairs(bent) do
      if not group.track then
        for _, other in ipairs(bent) do
          if not other.track and blocks(other, group) then waiting[group] = true end
        end
      end
    end
    local function try(group)
      for _, other in ipairs(placed) do
        if group.low <= other.high and other.low <= group.high then return end
      end
      placed[#placed + 1] = group
    end
    for _, group in ipairs(bent) do
      if not group.track and not waiting[group] then try(group) end
    end
    if #placed == 0 then -- they wait for each other
      clash = true
      for _, group in ipairs(bent) do
        if not group.track then try(group) break end
      end
    end
    for _, group in ipairs(placed) do group.track = track end
    left, track = left - #placed, track + 1
  end
  return groups, track, clash
end

-- Main positions and drawing -------------------------------------------------

local function nesting(box, field)
  local depth = 0
  for _, child in ipairs(box.children) do
    if child[field] == box[field] then depth = math.max(depth, nesting(child, field)) end
  end
  return depth + 1
end

local function paint(g, options)
  local count, start, size, gaps = #g.ranks, {}, {}, {}
  for r, vertices in ipairs(g.ranks) do
    size[r] = 0
    for _, vertex in ipairs(vertices) do size[r] = math.max(size[r], vertex.main) end
  end
  for r = 0, count do
    local gap = { top = 0, close = 0, open = 0, bottom = 0, tracks = 0, lead = 0, groups = {} }
    gaps[r] = gap
    for _, box in ipairs(g.clusters) do
      if box.last == r then gap.close = math.max(gap.close, nesting(box, 'last')) end
      if box.first == r + 1 then gap.open = math.max(gap.open, nesting(box, 'first')) end
    end
    local leaves, drawn = false, false
    for _, vertex in ipairs(g.ranks[r] or {}) do
      for _, segment in ipairs(vertex.after) do
        drawn = true
        if vertex.kind ~= 'pass' then leaves = true end
        if segment.a_mark then gap.top = 1 end
        if segment.b_mark then gap.bottom = 1 end
      end
    end
    -- Side by side with a box, a border needs some air
    gap.open_pad = g.horizontal and gap.open > 0 and 1 - gap.bottom or 0
    gap.close_pad = g.horizontal and gap.close > 0 and 1 - gap.top or 0
    gap.open, gap.close = gap.open + gap.open_pad, gap.close + gap.close_pad
    if r > 0 and r < count then
      local clash
      gap.groups, gap.tracks, clash = assign_tracks(g, r)
      if clash then return nil, 'its links are too tangled to draw' end
      if g.horizontal and leaves then gap.lead = 1 end
      if gap.tracks == 0 and (leaves or not drawn) then gap.tracks = 1 end
    end
  end

  local at = 0
  for r = 0, count do
    local gap = gaps[r]
    if r > 0 then
      start[r] = at
      at = at + size[r]
    end
    gap.track_start = at + gap.top + gap.close + gap.lead
    at = gap.track_start + gap.tracks + gap.open + gap.bottom
  end
  -- A title needs its width along the main axis too
  for _, box in ipairs(g.clusters) do
    box.main_low = start[box.first] - gaps[box.first - 1].bottom - gaps[box.first - 1].open_pad - nesting(box, 'first')
    box.main_high = start[box.last] + size[box.last] - 1 + gaps[box.last].top + gaps[box.last].close_pad + nesting(box, 'last')
  end
  local total = at
  if g.horizontal then
    for _, box in ipairs(g.clusters) do
      total = math.max(total, box.main_low + vim.api.nvim_strwidth(box.cluster.title) + 6)
    end
  end

  local width = g.horizontal and total or g.cross
  if width > options.width then return nil, 'too wide for this window' end

  local canvas = Canvas.new()
  local flipped = options.direction == 'RL' or options.direction == 'BT'
  local function cell(main, cross)
    if flipped then main = total - 1 - main end
    if g.horizontal then return main, cross end
    return cross, main
  end
  -- The top left corner of a rectangle
  local function corner(main, cross, main_size)
    return cell(flipped and main + main_size - 1 or main, cross)
  end
  local function put(main, cross, text, hl)
    local x, y = cell(main, cross)
    canvas:put(x, y, text, hl)
  end

  -- Outer subgraphs first
  table.sort(g.clusters, function(a, b)
    if a.main_low ~= b.main_low then return a.main_low < b.main_low end
    return a.low.at < b.low.at
  end)
  for _, box in ipairs(g.clusters) do
    local hl = 'MarkdownWriterDiagramFrame'
    local points = {}
    for i, point in ipairs({
      { box.main_low, box.low.at }, { box.main_low, box.high.at }, { box.main_high, box.high.at },
      { box.main_high, box.low.at }, { box.main_low, box.low.at },
    }) do points[i] = { cell(point[1], point[2]) } end
    canvas:stroke(points, box, 'dotted', hl, true)
  end

  local arrows = g.horizontal and { '▶', '◀' } or { '▼', '▲' }
  if flipped then arrows = { arrows[2], arrows[1] } end
  local function mark(kind, main, cross, towards)
    local char = kind == 'o' and '○' or kind == 'x' and '✗' or arrows[towards]
    put(main, cross, char, 'MarkdownWriterDiagramEdge')
  end

  for r = 1, count - 1 do
    for _, group in ipairs(gaps[r].groups) do
      local turn = gaps[r].track_start + (group.track or 0)
      for _, segment in ipairs(group.segments) do
        local a, b = segment.a, segment.b
        local from, to = a.at + segment.a_port, b.at + segment.b_port
        local first = start[r] + a.main - 1
        if a.kind ~= 'node' then first = start[r] end
        local points = { { cell(first, from) } }
        if from ~= to then
          points[2], points[3] = { cell(turn, from) }, { cell(turn, to) }
        end
        points[#points + 1] = { cell(start[r + 1], to) }
        canvas:stroke(points, group, group.style, 'MarkdownWriterDiagramEdge')
      end
    end
  end

  local joints = g.horizontal and { '├', '┤' } or { '┬', '┴' }
  if flipped then joints = { joints[2], joints[1] } end
  for r, vertices in ipairs(g.ranks) do
    for _, vertex in ipairs(vertices) do
      if vertex.kind == 'node' then
        local x, y = corner(start[r], vertex.at, vertex.main)
        local w = g.horizontal and vertex.main or vertex.cross
        local h = g.horizontal and vertex.cross or vertex.main
        local shape = vertex.node.shape
        for row = 1, h - 2 do canvas:put(x + 1, y + row, (' '):rep(w - 2)) end
        canvas:box(x, y, w, h, 'MarkdownWriterDiagramBorder', CORNERS[shape], shape == 'database' and '═' or nil)
        local first = y + 1 + math.floor((h - 2 - #vertex.lines) / 2)
        for i, text in ipairs(vertex.lines) do
          canvas:put(x + math.floor((w - vim.api.nvim_strwidth(text)) / 2), first + i - 1, text,
            'MarkdownWriterDiagramText')
        end
        if shape == 'double' then
          for row = 1, h - 2 do
            canvas:put(x, y + row, '║', 'MarkdownWriterDiagramBorder')
            canvas:put(x + w - 1, y + row, '║', 'MarkdownWriterDiagramBorder')
          end
        end
        for _, segment in ipairs(vertex.after) do
          if segment.edge.hidden then
            -- nothing
          elseif segment.a_mark then
            mark(segment.a_mark, start[r] + vertex.main, vertex.at + segment.a_port, 2)
          else
            put(start[r] + vertex.main - 1, vertex.at + segment.a_port, joints[1], 'MarkdownWriterDiagramBorder')
          end
        end
        for _, segment in ipairs(vertex.before) do
          if segment.edge.hidden then
            -- nothing
          elseif segment.b_mark then
            mark(segment.b_mark, start[r] - 1, vertex.at + segment.b_port, 1)
          else
            put(start[r], vertex.at + segment.b_port, joints[2], 'MarkdownWriterDiagramBorder')
          end
        end
      elseif vertex.kind == 'label' then
        local main = start[r] + (g.horizontal and math.floor((size[r] - vertex.main) / 2) or 0)
        local x, y = corner(main, vertex.at, vertex.main)
        for i, text in ipairs(vertex.lines) do
          local on_line = g.horizontal and i - 1 == vertex.port
          canvas:put(x + (g.horizontal and 1 or 0), y + i - 1, text, 'MarkdownWriterDiagramLabel')
          if on_line then
            canvas:put(x, y + i - 1, ' ')
            canvas:put(x + 1 + vim.api.nvim_strwidth(text), y + i - 1, ' ')
          end
        end
      end
    end
  end

  for _, box in ipairs(g.clusters) do
    if box.cluster.title ~= '' then
      local x, y = corner(box.main_low, box.low.at, box.main_high - box.main_low + 1)
      local title = ' ' .. box.cluster.title .. ' '
      local size_x = vim.api.nvim_strwidth(title)
      local room = (g.horizontal and box.main_high - box.main_low or box.high.at - box.low.at) - size_x - 1
      -- Where no edge comes through the border: at the top, or else at the bottom
      local height = g.horizontal and box.high.at - box.low.at or box.main_high - box.main_low
      local shift, row
      for _, line in ipairs({ y, y + height }) do
        for try = 0, math.max(room, 0) do
          local free = not shift
          for column = 0, size_x - 1 do free = free and not canvas:has_stroke(x + 1 + try + column, line) end
          if free then shift, row = try, line end
        end
      end
      canvas:put(x + 1 + (shift or 0), row or y, title, 'MarkdownWriterDiagramLabel')
    end
  end
  return canvas:lines()
end

-- Rows of chunks, or nil and the reason. Options: direction, wrap, width
function M.draw(graph, options)
  local g = build(graph, options)
  order(g)
  arrivals(g)
  position(g)
  return paint(g, options)
end

return M
