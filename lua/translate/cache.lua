local M = {}

-- Max cached translations -- Capacity.
-- Each entry keeps a full text until nvim exits, so a larger value (or no limit)
-- holds memory longer; once full, the least recently used entry is dropped.
local CAP = 100

local entries = {}
-- Monotonic stamp; each entry stores the stamp of its last use, higher means more recent.
local counter = 0
local count = 0

function M.get(key)
  local entry = entries[key]
  if not entry then
    return nil
  end
  -- Refresh the stamp so a hit is not the first to be evicted.
  counter = counter + 1
  entry.used = counter
  return entry.value
end

function M.put(key, value)
  if not entries[key] then
    if count >= CAP then
      -- LRU: Least Recently Used, scan for the smallest stamp
      local oldest_key, oldest_used
      for k, e in pairs(entries) do
        if not oldest_used or e.used < oldest_used then
          oldest_key, oldest_used = k, e.used
        end
      end
      entries[oldest_key] = nil
      count = count - 1
    end
    count = count + 1
  end
  counter = counter + 1
  entries[key] = { value = value, used = counter }
end

return M
