local M = {}

local default_config = {
  -- Keymap settings
  setup_keymaps = true,
  keymap_prefix = '<leader>m',
  
  -- Preview settings
  preview = {
    port = 8080,
    browser = 'default', -- 'default', 'chrome', 'firefox', 'safari', or custom command
    auto_start = false,
    auto_close = true,
    sync_scroll = true,
    theme = 'github', -- 'github', 'github-dark'
    math = true, -- Enable KaTeX math rendering
    mermaid = true, -- Enable Mermaid diagrams
    refresh_slow = 256, -- Refresh interval in ms for slow connections
    refresh_fast = 50,  -- Refresh interval in ms for fast connections
  },
  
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

function M.get_preview()
  return config.preview
end

function M.get_formatting()
  return config.formatting
end

function M.get_github_features()
  return config.github_features
end

return M