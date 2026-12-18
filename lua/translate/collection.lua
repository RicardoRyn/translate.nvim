local M = {}
local header = "queryText,translatedResult"

local function escape(value)
  if value:find('[,"\r\n]') then
    return '"' .. value:gsub('"', '""') .. '"'
  end
  return value
end

function M.append(path, result)
  path = vim.fs.normalize(path)
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p", 448) -- 0700
  local fd = assert(vim.uv.fs_open(path, "a+", 384)) -- 0600
  local ok, err = pcall(function()
    local size = assert(vim.uv.fs_fstat(fd)).size
    local prefix = header .. "\n"
    if size > 0 then
      local first = assert(vim.uv.fs_read(fd, #header + 2, 0)):match("^[^\r\n]*")
      assert(first == header, "Incompatible CSV header; choose a new collection.path")
      prefix = assert(vim.uv.fs_read(fd, 1, size - 1)) == "\n" and "" or "\n"
    end
    local row = prefix .. escape(result.queryText) .. "," .. escape(result.translatedResult) .. "\n"
    local written = assert(vim.uv.fs_write(fd, row, -1))
    assert(written == #row, "Incomplete CSV write")
  end)
  assert(vim.uv.fs_close(fd))
  if not ok then
    error(err)
  end
end

return M
