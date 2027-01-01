# markdown-writer.nvim

A comprehensive Neovim plugin for writing GitHub-flavored markdown with keyboard shortcuts and rendering inside the editor.

## Features

### ✨ GitHub-Flavored Markdown Support
- **Text Styling**: Bold, italic, strikethrough, inline code, code blocks
- **Headings**: H1-H6 with automatic numbering
- **Lists**: Unordered, ordered, and task lists with smart continuation
- **Links & Media**: Easy link and image insertion
- **Tables**: GitHub-style table creation
- **Quotes**: Block quote formatting
- **GitHub Alerts**: Note, tip, important, warning, and caution alerts
- **HTML Tags**: Subscript, superscript, and underline support

### 🎨 Rendering in the Editor
- **Elements drawn in place**: Headings, bullets, checkboxes, quotes, alerts, code blocks, rules, tables and links
- **Cursor line stays raw**: Edit the markdown where the cursor is; everything else is rendered
- **Text is never changed**: Everything is drawn with extmarks

### ⌨️ Smart Keyboard Shortcuts
- **Customizable Keybindings**: Default `<leader>m` prefix, fully customizable
- **Visual Mode Support**: Format selected text with the same shortcuts
- **Smart List Behavior**: Auto-continuation and intelligent indentation
- **Context Aware**: Different behavior based on cursor position

### 🔧 Highly Configurable
- **Zero Dependencies**: Pure Lua implementation using Neovim's built-in capabilities
- **Flexible Configuration**: Customize formatting styles, icons, and keybindings
- **Per-Feature Control**: Enable/disable GitHub features individually
- **Performance Optimized**: Lazy loading and minimal startup impact

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)
```lua
{
    'erel213/markdown-writer.nvim',
    ft = 'markdown',
    config = function()
        require('markdown-writer').setup()
    end
}
```

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)
```lua
use {
    'erel213/markdown-writer.nvim',
    ft = 'markdown',
    config = function()
        require('markdown-writer').setup()
    end
}
```

### Using [vim-plug](https://github.com/junegunn/vim-plug)
```vim
Plug 'erel213/markdown-writer.nvim'
```

## Quick Start

After installation, open any markdown file and start using the shortcuts:

- `<leader>mb` - **Bold** text
- `<leader>mi` - *Italic* text  
- `<leader>mc` - `Inline code`
- `<leader>m1` - # Heading 1
- `<leader>ml` - Toggle unordered list
- `<leader>mt` - Toggle task list item
- `<leader>mp` - Toggle rendering

> **Note**: Replace `<leader>m` with your configured prefix. Default leader is usually `\`.

## Configuration

### Default Setup
```lua
require('markdown-writer').setup({
    -- Keymap settings
    setup_keymaps = true,
    keymap_prefix = '<leader>m',
    
    -- Rendering (the default icons need a Nerd Font)
    render = {
        enabled = true,
        icons = {
            bullets = { '●', '○', '◆', '◇' }, -- by nesting level
            -- also: headings, unchecked, checked, quote, rule, link, image, alerts
        },
    },
    
    -- Formatting preferences
    formatting = {
        list_marker = '-',      -- '-', '*', or '+'
        emphasis_marker = '*',  -- '*' or '_'
        strong_marker = '**',   -- '**' or '__'
    },
})
```

### Custom Keybindings
To disable automatic keymaps and set your own:
```lua
require('markdown-writer').setup({
    setup_keymaps = false,
})

-- Set your custom keymaps
vim.keymap.set('n', '<C-b>', '<Plug>MarkdownBold', { desc = 'Bold text' })
vim.keymap.set('n', '<C-i>', '<Plug>MarkdownItalic', { desc = 'Italic text' })
-- ... more custom mappings
```

## Keyboard Shortcuts

### Text Styling
| Shortcut | Action | Mode |
|----------|--------|------|
| `<leader>mb` | **Bold** text | Normal/Visual |
| `<leader>mi` | *Italic* text | Normal/Visual |
| `<leader>ms` | ~~Strikethrough~~ text | Normal/Visual |
| `<leader>mc` | `Inline code` | Normal/Visual |
| `<leader>mC` | Code block | Normal |
| `<leader>mu` | <ins>Underline</ins> text | Normal/Visual |

### Headings
| Shortcut | Action |
|----------|--------|
| `<leader>m1` | # Heading 1 |
| `<leader>m2` | ## Heading 2 |
| `<leader>m3` | ### Heading 3 |
| `<leader>m4` | #### Heading 4 |
| `<leader>m5` | ##### Heading 5 |
| `<leader>m6` | ###### Heading 6 |

### Lists & Tasks
| Shortcut | Action |
|----------|--------|
| `<leader>ml` | Toggle unordered list |
| `<leader>mL` | Toggle ordered list |
| `<leader>mt` | Toggle task list `- [ ]` |
| `<leader>mT` | Mark task as done `- [x]` |

### Links & Media
| Shortcut | Action | Mode |
|----------|--------|------|
| `<leader>mk` | [Link](url) | Normal/Visual |
| `<leader>mI` | ![Image](url) | Normal |

### GitHub Alerts
| Shortcut | Action |
|----------|--------|
| `<leader>man` | > [!NOTE] alert |
| `<leader>mat` | > [!TIP] alert |
| `<leader>mai` | > [!IMPORTANT] alert |
| `<leader>maw` | > [!WARNING] alert |
| `<leader>mac` | > [!CAUTION] alert |

### Other Features
| Shortcut | Action |
|----------|--------|
| `<leader>mq` | Toggle blockquote |
| `<leader>mr` | Horizontal rule |
| `<leader>mtb` | Insert table |
| `<leader>mp` | Toggle rendering |

## Rendering

Markdown files are rendered as you edit, except the line under the cursor.
`<leader>mp` or `:MarkdownRenderToggle` switches the current file between rendered and raw.

- Requires Neovim 0.10 or later. The default icons need a [Nerd Font](https://www.nerdfonts.com); replace them under `render.icons`.
- Files shown in diff mode are not rendered, so both sides stay aligned.
- A table that is too wide for the window stays raw when `wrap` is on. Neovim wraps by the length of the raw text,
  hidden URLs included, so long links can also make ordinary text wrap early.
- Colors come from your colorscheme. Override any `MarkdownWriter*` highlight group, such as `MarkdownWriterH1Bg`,
  `MarkdownWriterCode` or `MarkdownWriterTableBorder`.

## GitHub Features

### Alerts
Create GitHub-style alerts:
```markdown
> [!NOTE]
> This is a note alert

> [!WARNING]  
> This is a warning alert
```

### Task Lists
Smart task list management:
```markdown
- [x] Completed task
- [ ] Pending task
  - [ ] Sub-task
```

### Tables
Easy table creation:
```markdown
| Header 1 | Header 2 | Header 3 |
| --- | --- | --- |
| Cell 1 | Cell 2 | Cell 3 |
```

## Advanced Usage

### Lua API
Call functions directly from Lua:
```lua
-- Format current word as bold
require('markdown-writer.formatting').bold()

-- Insert a table
require('markdown-writer.formatting').table()

-- Insert a horizontal rule
require('markdown-writer.formatting').horizontal_rule()
```

### Custom Configuration Example
```lua
require('markdown-writer').setup({
    keymap_prefix = '<localleader>',
    formatting = {
        list_marker = '*',
        strong_marker = '__',
        emphasis_marker = '_',
    },
    github_features = {
        alerts = true,
        task_lists = true,
        tables = true,
    },
})
```

## Troubleshooting

### Keymaps Not Working  
1. Check if leader key is set: `:let mapleader`
2. Verify plugin is loaded: `:lua print(require('markdown-writer'))`
3. Check for key conflicts: `:map <leader>m`

### Performance Issues
1. Check for conflicting plugins
2. Disable unused GitHub features in configuration
3. Report issues if you experience slowdowns

## Contributing

Contributions are welcome! Please feel free to submit issues, feature requests, or pull requests.

### Development Setup
1. Clone the repository
2. Link to your Neovim plugin directory
3. Test with various markdown files
4. Run the tests: `nvim --headless --clean -l tests/render.lua`

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Credits

- Inspired by various markdown plugins in the Neovim ecosystem
- GitHub markdown specification and styling
- Built with ❤️ for the Neovim community
