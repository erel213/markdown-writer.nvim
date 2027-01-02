-- Highlight groups used by the renderer. Every group is set with `default`, so
-- a colorscheme or the user's config can override any of them.
local M = {}

local function resolve(names, attr)
  for _, name in ipairs(names) do
    local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false })
    if ok and hl[attr] then return hl[attr] end
  end
end

local function blend(fg, bg, alpha)
  local out = 0
  for _, shift in ipairs({ 16, 8, 0 }) do
    local f = bit.band(bit.rshift(fg, shift), 0xff)
    local b = bit.band(bit.rshift(bg, shift), 0xff)
    out = out * 256 + math.floor(f * alpha + b * (1 - alpha) + 0.5)
  end
  return out
end

function M.setup()
  local dark = vim.o.background == 'dark'
  local normal_fg = resolve({ 'Normal' }, 'fg') or (dark and 0xe0e0e0 or 0x202020)
  -- Normal has no background in transparent setups
  local normal_bg = resolve({ 'Normal' }, 'bg') or (dark and 0x16161e or 0xffffff)

  local function set(name, hl)
    hl.default = true
    vim.api.nvim_set_hl(0, 'MarkdownWriter' .. name, hl)
  end

  for level = 1, 6 do
    local capture = '@markup.heading.' .. level
    local fg = resolve({ capture .. '.markdown', capture, '@markup.heading', 'Title' }, 'fg') or normal_fg
    set('H' .. level, { fg = fg, bold = true })
    set('H' .. level .. 'Bg', { bg = blend(fg, normal_bg, 0.15) })
  end

  set('Code', { bg = blend(normal_fg, normal_bg, 0.07) })
  set('CodeLabel', { link = 'Comment' })
  set('Bullet', { link = 'Special' })
  set('Unchecked', { link = 'Comment' })
  set('Checked', { link = 'DiagnosticOk' })
  set('Rule', { link = 'Comment' })
  set('Link', { link = '@markup.link' })
  set('TableBorder', { link = 'Comment' })
  set('Quote', { link = 'Comment' })
  set('Note', { link = 'DiagnosticInfo' })
  set('Tip', { link = 'DiagnosticOk' })
  set('Important', { link = 'DiagnosticHint' })
  set('Warning', { link = 'DiagnosticWarn' })
  set('Caution', { link = 'DiagnosticError' })
  set('DiagramBorder', { link = 'Special' })
  set('DiagramText', { link = 'Normal' })
  set('DiagramEdge', { link = 'Function' })
  set('DiagramLabel', { link = 'String' })
  set('DiagramFrame', { link = 'Comment' })
  set('DiagramLine', { link = 'Comment' })
  set('DiagramNote', { link = 'DiagnosticHint' })
end

return M
