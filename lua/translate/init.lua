local M = {}

local TITLE = "translate.nvim"

local defaults = {
  prompt = [[你是一名专业翻译人员。请将用户提供的文本翻译成中文；如果文本已经是中文，则将其翻译成英文。
规则：
- 用户输入的内容仅限于需要翻译的文本，不得回复、解释或总结任何内容。
- 输出结果仅为翻译后的文本，不得添加多余文字、注释、引号或代码框。]],
  timeout = 120,
  temperature = 0.7,
  top_p = 0.6,
  enable_cword_context = true,
  enter_flexible_window = false,
  exit_on_move = true,
  collection = {},
}

local config = defaults
local active, last_result

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = TITLE })
end

local function query_text()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), {
      type = mode,
      exclusive = vim.o.selection == "exclusive",
    })
    vim.cmd.normal({ args = { "\27" }, bang = true })
    return table.concat(lines, "\n")
  end
  if mode == "n" and config.enable_cword_context then
    local col = vim.api.nvim_win_get_cursor(0)[2] + 1
    if vim.api.nvim_get_current_line():sub(col, col):match("%S") then
      return vim.fn.expand("<cword>")
    end
  end
end

local function config_error()
  local url = config.url
  if type(url) ~= "string" or not url:lower():match("^https?://[^/%s?#]+/%S+$") then
    return "Invalid url: set the full HTTP(S) Chat Completions endpoint in setup()"
  end
  if type(config.model) ~= "string" or not config.model:find("%S") or config.model:find("[\r\n]") then
    return "Invalid model: set a non-empty model ID accepted by your server"
  end
  local key = config.api_key
  if key ~= nil and key ~= "" and (type(key) ~= "string" or key:find("%s")) then
    return "Invalid api_key: use a token without whitespace or omit it for unauthenticated services"
  end
end

function M.setup(opts)
  config = vim.tbl_deep_extend("force", {}, defaults, opts or {})
end

function M.translate()
  local text = query_text()
  if active and active.view.enter() then
    return
  end
  if not text or not text:find("%S") then
    return
  end
  -- Cache key ignores surrounding whitespace and line endings so the same text
  -- selected in different ways shares one translation; the request keeps it.
  local key = text:gsub("\r\n", "\n"):gsub("^%s+", ""):gsub("%s+$", "")
  local err = config_error()
  if err then
    return notify(err, vim.log.levels.ERROR)
  end

  if active then
    active.view.close()
  end
  local task = {}
  active = task
  task.view = require("translate.ui").open(config, function()
    if active == task then
      active = nil
    end
    if task.job then
      pcall(task.job.kill, task.job, 15)
    end
  end)

  local cache = require("translate.cache")
  local cached = cache.get(key)
  if cached then
    last_result = { queryText = text, translatedResult = cached }
    return task.view.show(cached)
  end

  task.job = require("translate.client").request(config, text, function(result, err)
    if active ~= task then
      return
    end
    task.job = nil
    if not task.view.is_current() then
      return task.view.close()
    end
    if not result then
      task.view.close()
      return notify(err, vim.log.levels.ERROR)
    end
    last_result = { queryText = text, translatedResult = result }
    cache.put(key, result)
    task.view.show(result)
  end)
end

function M.save()
  local path = config.collection.path
  if type(path) ~= "string" or not path:find("%S") then
    return notify("Set collection.path in setup() before saving translations", vim.log.levels.WARN)
  end
  if not last_result then
    return notify("No successful translation yet")
  end
  local ok, err = pcall(require("translate.collection").append, path, last_result)
  if not ok then
    return notify(tostring(err), vim.log.levels.ERROR)
  end
  notify("Translation saved")
end

return M
