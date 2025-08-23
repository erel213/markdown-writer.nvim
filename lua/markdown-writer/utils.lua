local M = {}

function M.get_visual_selection()
  local vstart = vim.fn.getpos("'<")
  local vend = vim.fn.getpos("'>")
  local line_start = vstart[2]
  local line_end = vend[2]
  local col_start = vstart[3]
  local col_end = vend[3]
  
  if line_start == line_end then
    local line = vim.fn.getline(line_start)
    return { line:sub(col_start, col_end) }
  else
    local lines = vim.fn.getline(line_start, line_end)
    if #lines == 0 then return {} end
    
    lines[1] = lines[1]:sub(col_start)
    lines[#lines] = lines[#lines]:sub(1, col_end)
    return lines
  end
end

function M.replace_visual_selection(text)
  local vstart = vim.fn.getpos("'<")
  local vend = vim.fn.getpos("'>")
  local line_start = vstart[2] - 1
  local line_end = vend[2] - 1
  local col_start = vstart[3] - 1
  local col_end = vend[3]
  
  vim.api.nvim_buf_set_text(0, line_start, col_start, line_end, col_end, text)
end

function M.get_current_line()
  local line_num = vim.fn.line('.')
  return vim.fn.getline(line_num), line_num
end

function M.set_current_line(text)
  local line_num = vim.fn.line('.')
  vim.fn.setline(line_num, text)
end

function M.insert_at_cursor(text)
  local pos = vim.api.nvim_win_get_cursor(0)
  vim.api.nvim_buf_set_text(0, pos[1]-1, pos[2], pos[1]-1, pos[2], {text})
  vim.api.nvim_win_set_cursor(0, {pos[1], pos[2] + #text})
end

function M.insert_lines_at_cursor(lines)
  local pos = vim.api.nvim_win_get_cursor(0)
  vim.api.nvim_buf_set_lines(0, pos[1]-1, pos[1]-1, false, lines)
  vim.api.nvim_win_set_cursor(0, {pos[1] + #lines - 1, #lines[#lines]})
end

function M.wrap_selection(prefix, suffix)
  suffix = suffix or prefix
  local selection = M.get_visual_selection()
  if #selection == 0 then return end
  
  if #selection == 1 then
    M.replace_visual_selection({prefix .. selection[1] .. suffix})
  else
    selection[1] = prefix .. selection[1]
    selection[#selection] = selection[#selection] .. suffix
    M.replace_visual_selection(selection)
  end
end

function M.wrap_word_or_insert(prefix, suffix, placeholder)
  suffix = suffix or prefix
  placeholder = placeholder or ''
  
  if vim.fn.mode() == 'v' or vim.fn.mode() == 'V' then
    M.wrap_selection(prefix, suffix)
  else
    local word = vim.fn.expand('<cword>')
    if word ~= '' then
      vim.cmd('normal! ciw' .. prefix .. word .. suffix)
    else
      M.insert_at_cursor(prefix .. placeholder .. suffix)
      if placeholder ~= '' then
        vim.cmd('normal! ' .. #suffix .. 'h')
      end
    end
  end
end

function M.get_line_indent(line_num)
  local line = vim.fn.getline(line_num)
  local indent = line:match('^%s*')
  return indent or ''
end

function M.trim(str)
  return str:match('^%s*(.-)%s*$')
end

function M.escape_pattern(text)
  return text:gsub('[%(%)%.%%%+%-%*%?%[%]%^%$]', '%%%1')
end

function M.is_markdown_file(buf)
  buf = buf or 0
  -- Use vim.schedule to safely access buffer options from async context
  local ok, ft = pcall(function()
    return vim.api.nvim_buf_get_option(buf, 'filetype')
  end)
  
  if not ok then
    -- Fallback to file extension if we can't get filetype
    local filename = vim.api.nvim_buf_get_name(buf)
    local ext = filename:match('%.([^%.]+)$')
    return ext == 'md' or ext == 'markdown'
  end
  
  return ft == 'markdown' or ft == 'md'
end

function M.get_file_extension()
  return vim.fn.expand('%:e')
end

function M.open_url(url)
  local cmd
  if vim.fn.has('mac') == 1 then
    cmd = 'open'
  elseif vim.fn.has('unix') == 1 then
    cmd = 'xdg-open'
  elseif vim.fn.has('win32') == 1 then
    cmd = 'start'
  else
    vim.notify('Cannot determine how to open URL on this system', vim.log.levels.ERROR)
    return
  end
  
  vim.fn.jobstart({cmd, url}, {detach = true})
end

function M.get_available_port(start_port)
  start_port = start_port or 8080
  
  for port = start_port, start_port + 100 do
    local handle = vim.loop.new_tcp()
    local success = handle:bind('127.0.0.1', port)
    handle:close()
    
    if success then
      return port
    end
  end
  
  return nil
end

function M.debounce(func, delay)
  local timer = nil
  return function(...)
    if timer then
      timer:stop()
      timer:close()
    end
    
    local args = {...}
    timer = vim.loop.new_timer()
    timer:start(delay, 0, function()
      timer:stop()
      timer:close()
      timer = nil
      vim.schedule(function()
        func(unpack(args))
      end)
    end)
  end
end

return M