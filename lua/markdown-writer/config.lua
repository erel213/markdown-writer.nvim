local M = {}

local default_config = {
  -- Keymap settings
  setup_keymaps = true,
  keymap_prefix = '<leader>m',
  
  -- Formatting settings
  formatting = {
    list_marker = '-', -- '-', '*', or '+'
    emphasis_marker = '*', -- '*' or '_'
    strong_marker = '**', -- '**' or '__'
    code_block_style = 'fenced', -- 'fenced' or 'indented'
    table_alignment = 'left', -- 'left', 'center', 'right'
  },
  
  -- GitHub specific features
  github_features = {
    alerts = true,
    task_lists = true,
    tables = true,
    strikethrough = true,
    autolinks = true,
    footnotes = true,
    mentions = true,
    issue_references = true,
  },
  
  -- Draw elements in place of their markdown, except on the cursor line.
  -- The default icons need a Nerd Font.
  render = {
    enabled = true,
    mermaid = true, -- draw mermaid code blocks as diagrams
    icons = {
      headings = { '\u{f0ca1} ', '\u{f0ca3} ', '\u{f0ca5} ', '\u{f0ca7} ', '\u{f0ca9} ', '\u{f0cab} ' },
      bullets = { '●', '○', '◆', '◇' }, -- by nesting level, one character each
      unchecked = '\u{f0131}',
      checked = '\u{f0c52}',
      quote = '▎', -- one character
      rule = '─',
      link = '\u{f0339} ',
      image = '\u{f0976} ',
      alerts = {
        note = '\u{f02fd} ',
        tip = '\u{f0336} ',
        important = '\u{f017e} ',
        warning = '\u{f002a} ',
        caution = '\u{f0ce6} ',
      },
    },
  },
  
  -- File handling
  filetypes = { 'markdown', 'md' },
}

local config = vim.deepcopy(default_config)

function M.setup(opts)
  config = vim.tbl_deep_extend('force', default_config, opts or {})
end

function M.get()
  return config
end


function M.get_formatting()
  return config.formatting
end

function M.get_github_features()
  return config.github_features
end

return M