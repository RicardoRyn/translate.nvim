local M = {}

-- curl reads both the secret and the JSON body from one config on stdin.
local function quote(value)
  return '"' .. value:gsub('([\\"])', "\\%1"):gsub("\r", "\\r"):gsub("\n", "\\n") .. '"'
end

local function content(stdout)
  return vim.json.decode(stdout).choices[1].message.content
end

local http_hints = {
  ["400"] = "Check model and request parameters",
  ["401"] = "Authentication failed; check api_key",
  ["403"] = "Check api_key permissions and model access",
  ["404"] = "Check the endpoint url and model ID",
  ["422"] = "Check model and request parameters",
  ["429"] = "Rate limit or quota exceeded",
}

local function request_error(out)
  if out.code == 22 then
    local status = (out.stderr or ""):match("(%d%d%d)%s*$")
    return "HTTP " .. (status or "error") .. ": " .. (http_hints[status] or "Check the model service")
  end
  if out.code == 28 then
    return "Request timed out; check url, server availability and timeout"
  end
  if out.code == 3 or out.code == 6 or out.code == 7 then
    return "Cannot reach the service; check url, hostname and port"
  end
  return "Request failed (curl exit code " .. out.code .. "); check url and network settings"
end

function M.request(config, text, callback)
  local body = vim.json.encode({
    model = config.model,
    temperature = config.temperature,
    top_p = config.top_p,
    stream = false,
    messages = {
      { role = "system", content = config.prompt },
      { role = "user", content = text },
    },
  })
  local stdin = "data-binary = " .. quote(body) .. "\n"
  if config.api_key and config.api_key ~= "" then
    stdin = "header = " .. quote("Authorization: Bearer " .. config.api_key) .. "\n" .. stdin
  end
  local args = {
    "curl",
    "--disable",
    "--silent",
    "--show-error",
    "--fail",
    "--globoff",
    "--write-out",
    "%{stderr}%{http_code}",
    "--max-time",
    tostring(config.timeout),
    "--connect-timeout",
    "10",
    "--header",
    "Content-Type: application/json",
    "--config",
    "-",
    "--url",
    config.url,
  }
  local ok, job = pcall(
    vim.system,
    args,
    { stdin = stdin },
    vim.schedule_wrap(function(out)
      if out.code ~= 0 then
        return callback(nil, request_error(out))
      end
      local valid, text_out = pcall(content, out.stdout)
      if not valid or type(text_out) ~= "string" or not text_out:find("%S") then
        return callback(nil, "Invalid API response or empty translation; check url and model compatibility")
      end
      callback(text_out)
    end)
  )
  if ok then
    return job
  end
  callback(nil, "Could not start curl: " .. tostring(job))
end

return M
