local M = {}
local api = vim.api
local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local function size(lines)
  local width = 1
  for _, line in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  width = math.min(width, math.max(1, math.floor(vim.o.columns * 0.7)))
  local height = 0
  for _, line in ipairs(lines) do
    height = height + math.max(1, math.ceil(vim.fn.strdisplaywidth(line) / width))
  end
  return width, math.min(height, math.max(1, math.floor(vim.o.lines * 0.7)))
end

function M.open(config, on_close)
  local source, source_buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
  local cursor = api.nvim_win_get_cursor(source)
  local source_config = api.nvim_win_get_config(source)
  local zindex = source_config.relative ~= "" and (source_config.zindex or 50) + 1 or 50
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  local win = api.nvim_open_win(buf, false, {
    relative = "cursor",
    row = 1,
    col = 0,
    width = 1,
    height = 1,
    style = "minimal",
    border = "none",
    focusable = false,
    zindex = zindex,
  })
  local group = api.nvim_create_augroup("translate_" .. buf, {})
  local timer = vim.uv.new_timer()
  local closed = false
  local shown = false

  local function stop_spinner()
    if not timer then
      return
    end
    timer:stop()
    timer:close()
    timer = nil
  end

  local function close()
    if closed then
      return
    end
    closed = true
    stop_spinner()
    api.nvim_del_augroup_by_id(group)
    if api.nvim_get_current_win() == win and api.nvim_win_is_valid(source) then
      api.nvim_set_current_win(source)
    end
    on_close()
    if api.nvim_win_is_valid(win) then
      api.nvim_win_close(win, true)
    end
  end

  -- A response can be queued ahead of the scheduled WinClosed/BufEnter cleanup.
  local function is_current()
    if closed or not api.nvim_win_is_valid(win) or not api.nvim_win_is_valid(source) then
      return false
    end
    if api.nvim_get_current_win() ~= source or api.nvim_win_get_buf(source) ~= source_buf then
      return false
    end
    return not config.exit_on_move or vim.deep_equal(api.nvim_win_get_cursor(source), cursor)
  end

  local frame = 1
  timer:start(
    0,
    100,
    vim.schedule_wrap(function()
      if not timer then
        return
      end
      if not api.nvim_win_is_valid(win) then
        return close()
      end
      api.nvim_buf_set_lines(buf, 0, -1, false, { frames[frame] })
      frame = frame % #frames + 1
    end)
  )

  api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = { tostring(source), tostring(win) },
    callback = function()
      vim.schedule(close)
    end,
  })
  api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
    group = group,
    callback = function()
      local current = api.nvim_get_current_win()
      if current ~= win and (current ~= source or api.nvim_get_current_buf() ~= source_buf) then
        vim.schedule(close)
      end
    end,
  })
  if config.exit_on_move then
    api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
      group = group,
      buffer = source_buf,
      callback = function()
        if api.nvim_get_current_win() == source and not vim.deep_equal(api.nvim_win_get_cursor(source), cursor) then
          close()
        end
      end,
    })
  end
  vim.keymap.set({ "n", "x" }, "q", close, { buffer = buf, silent = true })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf, silent = true })

  local function show(text)
    stop_spinner()
    local lines = vim.split(text, "\n", { plain = true })
    local width, height = size(lines)
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    api.nvim_win_set_config(win, { width = width, height = height, border = "rounded", focusable = true })
    vim.wo[win].wrap = true
    shown = true
    if config.enter_flexible_window then
      api.nvim_set_current_win(win)
    end
  end

  local function enter()
    if closed or not shown or not api.nvim_win_is_valid(win) or not api.nvim_win_is_valid(source) then
      return false
    end
    api.nvim_set_current_win(win)
    return true
  end

  return { close = close, show = show, is_current = is_current, enter = enter }
end

return M
