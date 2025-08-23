" markdown-writer.nvim - GitHub-flavored markdown writing plugin for Neovim
" Maintainer: Your Name <your.email@example.com>
" Version: 1.0.0

if exists('g:loaded_markdown_writer')
  finish
endif
let g:loaded_markdown_writer = 1

" Save user's cpoptions and set to Vim defaults
let s:save_cpo = &cpo
set cpo&vim

" Initialize plugin
lua require('markdown-writer').setup()

" Commands
command! MarkdownPreview lua require('markdown-writer.preview').start()
command! MarkdownPreviewStop lua require('markdown-writer.preview').stop()
command! MarkdownPreviewToggle lua require('markdown-writer.preview').toggle()

" Plug mappings for user customization
nnoremap <silent> <Plug>MarkdownBold :lua require('markdown-writer.formatting').bold()<CR>
vnoremap <silent> <Plug>MarkdownBold :lua require('markdown-writer.formatting').bold_visual()<CR>
nnoremap <silent> <Plug>MarkdownItalic :lua require('markdown-writer.formatting').italic()<CR>
vnoremap <silent> <Plug>MarkdownItalic :lua require('markdown-writer.formatting').italic_visual()<CR>
nnoremap <silent> <Plug>MarkdownStrikethrough :lua require('markdown-writer.formatting').strikethrough()<CR>
vnoremap <silent> <Plug>MarkdownStrikethrough :lua require('markdown-writer.formatting').strikethrough_visual()<CR>
nnoremap <silent> <Plug>MarkdownCode :lua require('markdown-writer.formatting').inline_code()<CR>
vnoremap <silent> <Plug>MarkdownCode :lua require('markdown-writer.formatting').inline_code_visual()<CR>
nnoremap <silent> <Plug>MarkdownCodeBlock :lua require('markdown-writer.formatting').code_block()<CR>
nnoremap <silent> <Plug>MarkdownLink :lua require('markdown-writer.formatting').link()<CR>
vnoremap <silent> <Plug>MarkdownLink :lua require('markdown-writer.formatting').link_visual()<CR>
nnoremap <silent> <Plug>MarkdownQuote :lua require('markdown-writer.formatting').quote()<CR>
vnoremap <silent> <Plug>MarkdownQuote :lua require('markdown-writer.formatting').quote_visual()<CR>
nnoremap <silent> <Plug>MarkdownTodo :lua require('markdown-writer.formatting').todo()<CR>
nnoremap <silent> <Plug>MarkdownTodoDone :lua require('markdown-writer.formatting').todo_done()<CR>
nnoremap <silent> <Plug>MarkdownTable :lua require('markdown-writer.formatting').table()<CR>
nnoremap <silent> <Plug>MarkdownH1 :lua require('markdown-writer.formatting').heading(1)<CR>
nnoremap <silent> <Plug>MarkdownH2 :lua require('markdown-writer.formatting').heading(2)<CR>
nnoremap <silent> <Plug>MarkdownH3 :lua require('markdown-writer.formatting').heading(3)<CR>
nnoremap <silent> <Plug>MarkdownH4 :lua require('markdown-writer.formatting').heading(4)<CR>
nnoremap <silent> <Plug>MarkdownH5 :lua require('markdown-writer.formatting').heading(5)<CR>
nnoremap <silent> <Plug>MarkdownH6 :lua require('markdown-writer.formatting').heading(6)<CR>
nnoremap <silent> <Plug>MarkdownList :lua require('markdown-writer.formatting').unordered_list()<CR>
nnoremap <silent> <Plug>MarkdownOrderedList :lua require('markdown-writer.formatting').ordered_list()<CR>
nnoremap <silent> <Plug>MarkdownAlertNote :lua require('markdown-writer.formatting').alert('NOTE')<CR>
nnoremap <silent> <Plug>MarkdownAlertTip :lua require('markdown-writer.formatting').alert('TIP')<CR>
nnoremap <silent> <Plug>MarkdownAlertImportant :lua require('markdown-writer.formatting').alert('IMPORTANT')<CR>
nnoremap <silent> <Plug>MarkdownAlertWarning :lua require('markdown-writer.formatting').alert('WARNING')<CR>
nnoremap <silent> <Plug>MarkdownAlertCaution :lua require('markdown-writer.formatting').alert('CAUTION')<CR>
nnoremap <silent> <Plug>MarkdownPreview :lua require('markdown-writer.preview').toggle()<CR>

" Restore user's cpoptions
let &cpo = s:save_cpo
unlet s:save_cpo