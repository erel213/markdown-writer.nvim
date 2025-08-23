local M = {}

local utils = require('markdown-writer.utils')
local config = require('markdown-writer.config')

local preview_server = nil
local preview_timer = nil
local preview_buffer = nil
local preview_is_markdown = false

-- GitHub CSS for authentic rendering
local github_css = [[
<style>
body {
  box-sizing: border-box;
  min-width: 200px;
  max-width: 980px;
  margin: 0 auto;
  padding: 45px;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "Noto Sans", Helvetica, Arial, sans-serif, "Apple Color Emoji", "Segoe UI Emoji";
  font-size: 16px;
  line-height: 1.5;
  word-wrap: break-word;
}

.dark {
  color: #f0f6fc;
  background-color: #0d1117;
}

h1, h2, h3, h4, h5, h6 {
  margin-top: 24px;
  margin-bottom: 16px;
  font-weight: 600;
  line-height: 1.25;
}

h1 { font-size: 2em; border-bottom: 1px solid #21262d; padding-bottom: 0.3em; }
h2 { font-size: 1.5em; border-bottom: 1px solid #21262d; padding-bottom: 0.3em; }
h3 { font-size: 1.25em; }
h4 { font-size: 1em; }
h5 { font-size: 0.875em; }
h6 { font-size: 0.85em; color: #656d76; }

p { margin-bottom: 16px; }

blockquote {
  padding: 0 1em;
  color: #656d76;
  border-left: 0.25em solid #30363d;
  margin: 0 0 16px 0;
}

ul, ol { margin-bottom: 16px; padding-left: 2em; }
li { margin: 0.25em 0; }

pre {
  padding: 16px;
  overflow: auto;
  font-size: 85%;
  line-height: 1.45;
  background-color: #161b22;
  border-radius: 6px;
  margin-bottom: 16px;
}

code {
  padding: 0.2em 0.4em;
  margin: 0;
  font-size: 85%;
  background-color: rgba(110,118,129,0.4);
  border-radius: 6px;
}

table {
  border-spacing: 0;
  border-collapse: collapse;
  margin-bottom: 16px;
  width: 100%;
}

table th, table td {
  padding: 6px 13px;
  border: 1px solid #30363d;
}

table th {
  font-weight: 600;
  background-color: #21262d;
}

.alert {
  padding: 8px 16px;
  margin-bottom: 16px;
  border-left: 0.25em solid;
  border-radius: 6px;
}

.alert-note { border-color: #1f6feb; background-color: rgba(31, 111, 235, 0.1); }
.alert-tip { border-color: #238636; background-color: rgba(35, 134, 54, 0.1); }
.alert-important { border-color: #a871e0; background-color: rgba(168, 113, 224, 0.1); }
.alert-warning { border-color: #d29922; background-color: rgba(210, 153, 34, 0.1); }
.alert-caution { border-color: #f85149; background-color: rgba(248, 81, 73, 0.1); }

.task-list-item { list-style-type: none; }
.task-list-item-checkbox { margin: 0 0.2em 0.25em -1.4em; vertical-align: middle; }

hr {
  height: 0.25em;
  padding: 0;
  margin: 24px 0;
  background-color: #30363d;
  border: 0;
}

a { color: #58a6ff; text-decoration: none; }
a:hover { text-decoration: underline; }

img { max-width: 100%; height: auto; }

del { color: #656d76; }
</style>
]]

-- HTML template
local html_template = [[
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Markdown Preview</title>
    %s
    <script src="https://cdn.jsdelivr.net/npm/marked/marked.min.js"></script>
    <script src="https://cdn.jsdelivr.net/npm/katex@0.16.8/dist/katex.min.js"></script>
    <script src="https://cdn.jsdelivr.net/npm/katex@0.16.8/dist/contrib/auto-render.min.js"></script>
    <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.8/dist/katex.min.css">
    <script src="https://cdn.jsdelivr.net/npm/mermaid@10.6.1/dist/mermaid.min.js"></script>
</head>
<body class="%s">
    <div id="content">%s</div>
    <script>
        // Configure marked for GitHub-flavored markdown
        marked.setOptions({
            gfm: true,
            breaks: true,
            tables: true,
            sanitize: false,
            highlight: function(code, lang) {
                return code; // Simple highlighting, can be enhanced
            }
        });

        // Auto-refresh functionality
        let lastContent = '';
        function checkForUpdates() {
            fetch('/content')
                .then(response => response.text())
                .then(content => {
                    if (content !== lastContent) {
                        lastContent = content;
                        updateContent(content);
                    }
                })
                .catch(err => console.error('Failed to fetch content:', err));
        }

        function updateContent(markdown) {
            // Convert markdown to HTML
            let html = marked.parse(markdown);
            
            // Process GitHub alerts
            html = html.replace(
                />\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*\n([\s\S]*?)(?=\n>|\n\n|$)/g,
                function(match, type, content) {
                    const className = 'alert-' + type.toLowerCase();
                    const title = type.charAt(0) + type.slice(1).toLowerCase();
                    return `<div class="alert ${className}"><strong>${title}:</strong> ${content.replace(/>\s*/g, '').trim()}</div>`;
                }
            );

            // Process task lists
            html = html.replace(
                /<li>\s*\[([x ])\]\s*/g,
                '<li class="task-list-item"><input type="checkbox" class="task-list-item-checkbox" $1 disabled> '
                    .replace('$1', function(match, p1) { return p1 === 'x' ? 'checked' : ''; })
            );

            document.getElementById('content').innerHTML = html;

            // Render math with KaTeX
            if (typeof renderMathInElement !== 'undefined') {
                renderMathInElement(document.body, {
                    delimiters: [
                        {left: '$$', right: '$$', display: true},
                        {left: '$', right: '$', display: false}
                    ]
                });
            }

            // Render Mermaid diagrams
            if (typeof mermaid !== 'undefined') {
                mermaid.init(undefined, document.querySelectorAll('.language-mermaid'));
            }
        }

        // Auto-refresh every %d ms
        setInterval(checkForUpdates, %d);
        
        // Initial load
        checkForUpdates();
    </script>
</body>
</html>
]]

local function get_markdown_content()
  if not preview_is_markdown then
    return "Not a markdown file"
  end
  
  if not preview_buffer or not vim.api.nvim_buf_is_valid(preview_buffer) then
    return "Buffer no longer valid"
  end
  
  local ok, lines = pcall(vim.api.nvim_buf_get_lines, preview_buffer, 0, -1, false)
  if not ok then
    return "Error reading buffer content"
  end
  
  return table.concat(lines, '\n')
end

local function create_http_server(port)
  local uv = vim.loop
  local server = uv.new_tcp()
  
  server:bind('127.0.0.1', port)
  server:listen(128, function(err)
    if err then
      vim.notify('Failed to start preview server: ' .. err, vim.log.levels.ERROR)
      return
    end
    
    local client = uv.new_tcp()
    server:accept(client)
    
    client:read_start(function(err, data)
      if err then
        client:close()
        return
      end
      
      if data then
        -- Parse HTTP request
        local method, path = data:match('(%S+) (%S+)')
        
        local response_body
        local content_type = 'text/html'
        
        if path == '/' then
          -- Serve main HTML page
          local preview_config = config.get_preview()
          local theme_class = preview_config.theme == 'github-dark' and 'dark' or ''
          local refresh_rate = preview_config.refresh_fast
          
          response_body = string.format(html_template, github_css, theme_class, 
                                      'Loading...', refresh_rate, refresh_rate)
        elseif path == '/content' then
          -- Serve markdown content
          response_body = get_markdown_content()
          content_type = 'text/plain'
        else
          -- 404
          response_body = 'Not Found'
          content_type = 'text/plain'
        end
        
        local response = string.format(
          'HTTP/1.1 200 OK\r\n' ..
          'Content-Type: %s; charset=utf-8\r\n' ..
          'Content-Length: %d\r\n' ..
          'Connection: close\r\n' ..
          'Access-Control-Allow-Origin: *\r\n' ..
          '\r\n%s',
          content_type, #response_body, response_body
        )
        
        client:write(response)
        client:close()
      end
    end)
  end)
  
  return server
end

function M.start()
  if preview_server then
    vim.notify('Preview server already running', vim.log.levels.INFO)
    return
  end
  
  local current_buf = vim.api.nvim_get_current_buf()
  if not utils.is_markdown_file(current_buf) then
    vim.notify('Not a markdown file', vim.log.levels.WARN)
    return
  end
  
  local preview_config = config.get_preview()
  local port = utils.get_available_port(preview_config.port)
  
  if not port then
    vim.notify('Could not find available port for preview server', vim.log.levels.ERROR)
    return
  end
  
  preview_server = create_http_server(port)
  preview_buffer = current_buf
  preview_is_markdown = true
  
  if preview_server then
    local url = 'http://127.0.0.1:' .. port
    vim.notify('Preview server started at ' .. url, vim.log.levels.INFO)
    
    -- Open browser
    vim.defer_fn(function()
      utils.open_url(url)
    end, 500)
    
    -- Setup auto-refresh on buffer changes
    if preview_config.auto_start then
      M.setup_auto_refresh()
    end
  else
    vim.notify('Failed to start preview server', vim.log.levels.ERROR)
  end
end

function M.stop()
  if preview_server then
    preview_server:close()
    preview_server = nil
    vim.notify('Preview server stopped', vim.log.levels.INFO)
  end
  
  if preview_timer then
    preview_timer:stop()
    preview_timer:close()
    preview_timer = nil
  end
  
  preview_buffer = nil
  preview_is_markdown = false
end

function M.toggle()
  if preview_server then
    M.stop()
  else
    M.start()
  end
end

function M.setup_auto_refresh()
  if preview_timer then
    preview_timer:stop()
    preview_timer:close()
  end
  
  local preview_config = config.get_preview()
  local refresh_func = utils.debounce(function()
    -- Content is automatically served by the HTTP server
    -- No additional action needed here
  end, preview_config.refresh_slow)
  
  -- Setup autocmd for buffer changes
  vim.api.nvim_create_autocmd({'TextChanged', 'TextChangedI'}, {
    buffer = preview_buffer,
    callback = refresh_func,
    group = vim.api.nvim_create_augroup('MarkdownWriterPreview', { clear = true })
  })
end

function M.is_running()
  return preview_server ~= nil
end

function M.get_status()
  if preview_server then
    return 'Preview server running'
  else
    return 'Preview server stopped'
  end
end

-- Cleanup on vim exit
vim.api.nvim_create_autocmd('VimLeavePre', {
  callback = function()
    M.stop()
  end,
  group = vim.api.nvim_create_augroup('MarkdownWriterCleanup', { clear = true })
})

return M