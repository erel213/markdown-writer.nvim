-- Markup inside a line: what Treesitter hides (emphasis, link URLs, ...) and
-- the icons in front of links. Collected before the blocks are drawn, because
-- tables need it to know how wide a cell looks on screen.
local M = {}

local icon_query

local function get_icon_query()
  icon_query = icon_query or vim.treesitter.query.parse('markdown_inline', [[
    [(inline_link) (full_reference_link) (collapsed_reference_link)] @link
    (image) @image
  ]])
  return icon_query
end

-- A badge, [![alt](image)](url), needs only the image's icon
local function wraps_image(node)
  for child in node:iter_children() do
    if child:type() == 'link_text' then
      local inner = child:named_child(0)
      return inner ~= nil and inner:type() == 'image'
    end
  end
  return false
end

function M.collect(ctx, parser)
  local inline = parser:children().markdown_inline
  if not inline then return end

  local highlights = vim.treesitter.query.get('markdown_inline', 'highlights')
  for _, tree in pairs(inline:trees()) do
    local root = tree:root()
    local first, _, last = root:range()
    if first < ctx.bot and last >= ctx.top then
      if highlights then
        for id, node, meta in highlights:iter_captures(root, ctx.buf, ctx.top, ctx.bot) do
          local own = meta[id] or {}
          local char = own.conceal or meta.conceal
          if char then
            local sr, sc, er, ec = node:range()
            ctx:conceal(sr, sc, ec, char, nil, er)
            if sr == er then ctx:hide(sr, sc, ec, char) end
          end
        end
      end

      local query = get_icon_query()
      for id, node in query:iter_captures(root, ctx.buf, ctx.top, ctx.bot) do
        local kind = query.captures[id]
        if kind == 'image' or not wraps_image(node) then
          local row, col = node:range()
          ctx.link_icons[row] = ctx.link_icons[row] or {}
          table.insert(ctx.link_icons[row], { col = col, text = ctx.icons[kind] })
        end
      end
    end
  end
end

-- Drawn last: an icon at the start of a table cell goes after the cell's padding
function M.draw_icons(ctx)
  for row, icons in pairs(ctx.link_icons) do
    for _, icon in ipairs(icons) do
      ctx:inline(row, icon.col, icon.text, 'MarkdownWriterLink')
    end
  end
end

return M
