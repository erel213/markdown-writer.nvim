# markdown-writer.nvim

A comprehensive Neovim plugin for writing GitHub-flavored markdown with keyboard shortcuts and live browser preview.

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

### 🚀 Live Preview
- **Browser Integration**: Live preview in your default browser
- **GitHub Styling**: Authentic GitHub CSS for accurate rendering  
- **Auto-Refresh**: Updates automatically as you type
- **Math Support**: KaTeX integration for mathematical expressions
- **Diagrams**: Mermaid diagram rendering
- **Theme Support**: Light and dark GitHub themes

### ⌨️ Smart Keyboard Shortcuts
- **Customizable Keybindings**: Default `<leader>m` prefix, fully customizable
- **Visual Mode Support**: Format selected text with the same shortcuts
- **Smart List Behavior**: Auto-continuation and intelligent indentation
- **Context Aware**: Different behavior based on cursor position

### 🔧 Highly Configurable
- **Zero Dependencies**: Pure Lua implementation using Neovim's built-in capabilities
- **Flexible Configuration**: Customize formatting styles, preview settings, and keybindings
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
- `<leader>mp` - Toggle live preview

> **Note**: Replace `<leader>m` with your configured prefix. Default leader is usually `\`.

## Configuration

### Default Setup
```lua
require('markdown-writer').setup({
    -- Keymap settings
    setup_keymaps = true,
    keymap_prefix = '<leader>m',
    
    -- Preview settings
    preview = {
        port = 8080,
        browser = 'default', -- 'default', 'chrome', 'firefox', 'safari'
        theme = 'github',    -- 'github', 'github-dark'
        math = true,         -- Enable KaTeX math rendering
        mermaid = true,      -- Enable Mermaid diagrams
        auto_start = false,  -- Start preview automatically
        sync_scroll = true,  -- Synchronized scrolling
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
| `<leader>mp` | Toggle preview |

## Live Preview

The live preview feature provides a browser-based preview of your markdown with authentic GitHub styling.

### Starting Preview
```vim
:MarkdownPreview
" or
<leader>mp
```

### Preview Features
- **GitHub CSS**: Authentic GitHub styling for accurate representation
- **Live Updates**: Automatically refreshes as you edit
- **Math Rendering**: KaTeX support for mathematical expressions
- **Mermaid Diagrams**: Interactive diagram rendering
- **Task Lists**: Properly styled checkbox lists
- **GitHub Alerts**: Styled note, tip, warning alerts
- **Dark/Light Themes**: Match your preference

### Preview Commands
- `:MarkdownPreview` - Start preview
- `:MarkdownPreviewStop` - Stop preview  
- `:MarkdownPreviewToggle` - Toggle preview on/off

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

-- Toggle preview
require('markdown-writer.preview').toggle()
```

### Custom Configuration Example
```lua
require('markdown-writer').setup({
    keymap_prefix = '<localleader>',
    preview = {
        port = 9000,
        theme = 'github-dark',
        browser = 'firefox',
    },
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

### Preview Not Working
1. Check if port is available: `netstat -an | grep 8080`
2. Try a different port in configuration
3. Ensure firewall allows local connections

### Keymaps Not Working  
1. Check if leader key is set: `:let mapleader`
2. Verify plugin is loaded: `:lua print(require('markdown-writer'))`
3. Check for key conflicts: `:map <leader>m`

### Performance Issues
1. Disable preview auto-refresh: `preview.auto_start = false`
2. Increase refresh intervals in configuration
3. Check for conflicting plugins

## Contributing

Contributions are welcome! Please feel free to submit issues, feature requests, or pull requests.

### Development Setup
1. Clone the repository
2. Link to your Neovim plugin directory
3. Test with various markdown files
4. Run tests (if available)

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Credits

- Inspired by various markdown plugins in the Neovim ecosystem
- GitHub markdown specification and styling
- Built with ❤️ for the Neovim community
