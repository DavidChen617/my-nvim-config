-- Per-buffer PlantUML preview in the browser.
--
-- Each buffer gets its own directory under stdpath('cache') with an index.html
-- and a diagram.svg, so several .puml files can be previewed at once (the old
-- plantuml-previewer.vim shares one global viewer, so only one file at a time).
--
-- Rendering pipes the buffer text into `plantuml -pipe`: unsaved edits show up
-- and the source file is never touched. Needs the `plantuml` command (brew /
-- apt) so the jar is always a current version.
local M = {}

local root = vim.fn.stdpath 'cache' .. '/plantuml-preview'
local state = {} -- bufnr -> { dir, version, timer }

-- The page polls version.js (a <script> tag works on file://, fetch() does not)
-- and reloads the image only when the version changed, so it doesn't flicker.
local HTML = [[<!doctype html>
<meta charset="utf-8">
<title>%s</title>
<body style="margin:0;padding:16px;background:#fff">
<img id="d" src="diagram.svg">
<script>
let last = null;
const img = document.getElementById('d');
setInterval(() => {
  const s = document.createElement('script');
  s.src = 'version.js?' + Date.now();
  s.onload = () => { if (window.__v !== last) { last = window.__v; img.src = 'diagram.svg?' + last; } s.remove(); };
  s.onerror = () => s.remove();
  document.head.appendChild(s);
}, 700);
</script>
]]

local function write_file(path, data)
  local f = assert(io.open(path, 'wb'))
  f:write(data)
  f:close()
end

local function render(buf)
  local st = state[buf]
  if not st or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n'
  local cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(buf))
  vim.system({ 'plantuml', '-tsvg', '-charset', 'UTF-8', '-pipe' }, { stdin = text, cwd = cwd }, function(res)
    -- A syntax error exits non-zero but stdout is still an SVG showing the error.
    if not res.stdout or res.stdout == '' then
      return
    end
    st.version = st.version + 1
    write_file(st.dir .. '/diagram.svg.tmp', res.stdout)
    os.rename(st.dir .. '/diagram.svg.tmp', st.dir .. '/diagram.svg')
    write_file(st.dir .. '/version.js', 'window.__v=' .. st.version .. ';')
  end)
end

local function schedule_render(buf)
  local st = state[buf]
  if not st then
    return
  end
  st.timer:stop()
  st.timer:start(250, 0, vim.schedule_wrap(function() render(buf) end))
end

function M.stop(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local st = state[buf]
  if not st then
    return false
  end
  st.timer:stop()
  st.timer:close()
  pcall(vim.api.nvim_del_augroup_by_id, st.group)
  state[buf] = nil
  return true
end

function M.start(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if vim.fn.executable 'plantuml' == 0 then
    vim.notify('plantuml command not found (brew install plantuml / apt install plantuml)', vim.log.levels.ERROR)
    return
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then
    vim.notify('Save the buffer to a file first', vim.log.levels.WARN)
    return
  end

  if not state[buf] then
    local dir = root .. '/' .. vim.fn.sha256(name):sub(1, 12)
    vim.fn.mkdir(dir, 'p')
    write_file(dir .. '/index.html', HTML:format(vim.fn.fnamemodify(name, ':t')))
    local group = vim.api.nvim_create_augroup('plantuml-preview-' .. buf, { clear = true })
    state[buf] = { dir = dir, version = 0, timer = assert(vim.uv.new_timer()), group = group }
    vim.api.nvim_create_autocmd({ 'BufWritePost', 'TextChanged', 'InsertLeave' }, {
      group = group,
      buffer = buf,
      callback = function() schedule_render(buf) end,
    })
    vim.api.nvim_create_autocmd({ 'BufWipeout', 'BufUnload' }, {
      group = group,
      buffer = buf,
      callback = function() M.stop(buf) end,
    })
  end

  render(buf)
  -- Give the first render a moment so the page doesn't open on a missing image.
  vim.defer_fn(function()
    if state[buf] then
      vim.ui.open(state[buf].dir .. '/index.html')
    end
  end, 400)
end

function M.toggle()
  local buf = vim.api.nvim_get_current_buf()
  if state[buf] then
    M.stop(buf)
    vim.notify 'PlantUML preview stopped (close the browser tab yourself)'
  else
    M.start(buf)
  end
end

function M.setup()
  vim.api.nvim_create_user_command('PlantumlPreview', function() M.toggle() end, { desc = 'Toggle PlantUML preview for this buffer' })
end

return M
