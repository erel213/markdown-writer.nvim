-- A grid of characters to draw diagrams on, and the text helpers they share.
-- Coordinates are 0-based screen cells. The grid grows as it is drawn on.
local Canvas = {}
Canvas.__index = Canvas

local UP, DOWN, LEFT, RIGHT = 1, 2, 4, 8

-- Indexed by the sides of the cell that a line leaves through
local LIGHT = {
  '│', '│', '│', '─', '╯', '╮', '┤', '─', '╰', '╭', '├', '─', '┴', '┬', '┼',
}
local HEAVY = {
  '┃', '┃', '┃', '━', '┛', '┓', '┫', '━', '┗', '┏', '┣', '━', '┻', '┳', '╋',
}
local DOTTED = vim.deepcopy(LIGHT)
DOTTED[UP], DOTTED[DOWN], DOTTED[UP + DOWN] = '┆', '┆', '┆'
DOTTED[LEFT], DOTTED[RIGHT], DOTTED[LEFT + RIGHT] = '┄', '┄', '┄'
local STYLES = { solid = LIGHT, thick = HEAVY, dotted = DOTTED }

local width_of = vim.api.nvim_strwidth

local function characters(text)
  return vim.fn.split(text, '\\zs')
end

function Canvas.new()
  return setmetatable({ rows = {}, strokes = {}, under = {}, height = 0 }, Canvas)
end

local function row_of(rows, y)
  rows[y] = rows[y] or {}
  return rows[y]
end

-- Write text, over whatever is there. Spaces count as text.
function Canvas:put(x, y, text, hl)
  self.height = math.max(self.height, y + 1)
  local row = row_of(self.rows, y)
  for _, char in ipairs(characters(text)) do
    local width = width_of(char)
    if width > 0 then
      row[x] = { char, hl }
      for extra = 1, width - 1 do row[x + extra] = { '', hl } end
      x = x + width
    elseif row[x - 1] then -- a combining character that stands alone
      row[x - 1] = { row[x - 1][1] .. char, hl }
    end
  end
end

function Canvas:has_stroke(x, y)
  return self.strokes[y] ~= nil and self.strokes[y][x] ~= nil
end

function Canvas:is_empty(x, y)
  return not (self.rows[y] and self.rows[y][x])
end

-- A line through a list of { x, y } corners. Strokes of one `group` join where
-- they meet. Where different groups cross, the vertical one passes over.
-- With `under`, the line shows only where nothing else is drawn.
function Canvas:stroke(points, group, style, hl, under)
  local function mark(x, y, side)
    self.height = math.max(self.height, y + 1)
    local row = row_of(under and self.under or self.strokes, y)
    row[x] = row[x] or {}
    local stroke = row[x][group] or { sides = 0, style = style, hl = hl }
    stroke.sides = bit.bor(stroke.sides, side)
    row[x][group] = stroke
  end
  for index = 2, #points do
    local x, y = points[index - 1][1], points[index - 1][2]
    local tx, ty = points[index][1], points[index][2]
    while x ~= tx or y ~= ty do
      local dx = tx > x and 1 or tx < x and -1 or 0
      local dy = dx ~= 0 and 0 or ty > y and 1 or -1
      mark(x, y, dx == 1 and RIGHT or dx == -1 and LEFT or dy == 1 and DOWN or UP)
      x, y = x + dx, y + dy
      mark(x, y, dx == 1 and LEFT or dx == -1 and RIGHT or dy == 1 and UP or DOWN)
    end
  end
end

local function stroke_char(cell)
  local sides, flat, pick, flat_pick = 0, 0, nil, nil
  for _, stroke in pairs(cell) do
    if bit.band(stroke.sides, UP + DOWN) == 0 then
      flat, flat_pick = bit.bor(flat, stroke.sides), stroke
    else
      sides = bit.bor(sides, stroke.sides)
      -- pairs() has no order, so choose one that does not depend on it
      if not pick or stroke.style > pick.style then pick = stroke end
    end
  end
  if not pick then sides, pick = flat, flat_pick end
  return { STYLES[pick.style][sides], pick.hl }
end

-- `corners` is top left, top right, bottom left, bottom right
function Canvas:box(x, y, width, height, hl, corners, top, bottom)
  corners = corners or { '┌', '┐', '└', '┘' }
  self:put(x, y, corners[1] .. (top or '─'):rep(width - 2) .. corners[2], hl)
  for line = y + 1, y + height - 2 do
    self:put(x, line, '│', hl)
    self:put(x + width - 1, line, '│', hl)
  end
  self:put(x, y + height - 1, corners[3] .. (bottom or '─'):rep(width - 2) .. corners[4], hl)
end

-- The drawing as rows of { text, highlight } chunks
function Canvas:lines()
  local out = {}
  for y = 0, self.height - 1 do
    local row, strokes, under = self.rows[y] or {}, self.strokes[y] or {}, self.under[y] or {}
    local last = -1
    for x in pairs(row) do last = math.max(last, x) end
    for x in pairs(strokes) do last = math.max(last, x) end
    for x in pairs(under) do last = math.max(last, x) end
    local chunks, text, hl = {}, {}, nil
    for x = 0, last do
      local stroke = strokes[x] or under[x]
      local cell = row[x] or stroke and stroke_char(stroke) or { ' ', hl }
      if cell[2] ~= hl and #text > 0 then
        chunks[#chunks + 1] = { table.concat(text), hl }
        text = {}
      end
      hl = cell[2]
      text[#text + 1] = cell[1]
    end
    if #text > 0 then chunks[#chunks + 1] = { table.concat(text), hl } end
    out[#out + 1] = chunks
  end
  return out
end

-- Text -----------------------------------------------------------------------

local ENTITIES = { lt = '<', gt = '>', amp = '&', quot = '"', apos = "'", nbsp = ' ' }

-- A mermaid label as plain lines
function Canvas.clean(text)
  text = vim.trim(text)
  text = text:match('^"(.*)"$') or text
  text = text:match('^`(.*)`$') or text
  text = text:gsub('<[bB][rR]%s*/?>', '\n'):gsub('\\n', '\n')
  text = text:gsub('</?%a[%w]*>', ''):gsub('%*%*(.-)%*%*', '%1')
  text = text:gsub('[&#](%a+);', ENTITIES):gsub('&?#(%d+);', function(code)
    local number = tonumber(code)
    if number >= 32 and number < 0x110000 then return vim.fn.nr2char(number, 1) end
  end)
  local lines = {}
  for line in vim.gsplit(text, '\n', { plain = true }) do
    lines[#lines + 1] = vim.trim((line:gsub('%c', ' ')))
  end
  return lines
end

local function wrap_line(line, width, out)
  local current, used = '', 0
  for word in line:gmatch('%S+') do
    local size = width_of(word)
    if used > 0 and used + 1 + size <= width then
      current, used = current .. ' ' .. word, used + 1 + size
    else
      if used > 0 then out[#out + 1] = current end
      current, used = word, size
      while used > width do -- a word longer than a line
        local head, taken, chars = {}, 0, characters(current)
        for _, char in ipairs(chars) do
          local next_taken = taken + width_of(char)
          if next_taken > width and #head > 0 then break end
          head[#head + 1], taken = char, next_taken
        end
        if #head == #chars then break end
        -- Rather after punctuation than inside a name
        for cut = #head, math.ceil(#head / 2), -1 do
          if head[cut]:find('[_/.,:;(){}=&?-]') then
            head = vim.list_slice(head, 1, cut)
            break
          end
        end
        out[#out + 1] = table.concat(head)
        current = table.concat(chars, '', #head + 1)
        used = width_of(current)
      end
    end
  end
  out[#out + 1] = current
end

-- Lines wrapped to a width, and the width they really take
function Canvas.wrap(lines, width)
  local out, widest = {}, 0
  for _, line in ipairs(lines) do wrap_line(line, width, out) end
  for _, line in ipairs(out) do widest = math.max(widest, width_of(line)) end
  return out, widest
end

return Canvas
