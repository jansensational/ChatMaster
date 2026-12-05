local ADDON, ns = ...

local MAX_SENT = 50
local DIVIDER = "|cff555555-------- previous session --------|r"
local loadingHistory = false

---------------------------------------------------------------------------
-- Sent messages (arrow up / down in the edit box), kept across reloads.
---------------------------------------------------------------------------
function ns.HookHistory(eb)
  if not eb.AddHistoryLine then return end
  hooksecurefunc(eb, "AddHistoryLine", function(_, line)
    if loadingHistory or not ns.db.saveHistory then return end
    if ns.IsSecret(line) or type(line) ~= "string" or line == "" then return end
    local h = ns.db.history
    if h[#h] == line then return end
    h[#h + 1] = line
    while #h > MAX_SENT do table.remove(h, 1) end
  end)
  if ns.db.saveHistory then
    loadingHistory = true
    for _, line in ipairs(ns.db.history) do pcall(eb.AddHistoryLine, eb, line) end
    loadingHistory = false
  end
end

---------------------------------------------------------------------------
-- Chat window contents, restored after a reload or relog.
---------------------------------------------------------------------------
function ns.SaveChatLog()
  if not ns.db.restoreChat then
    ns.charDB.log = nil
    return
  end
  local log = {}
  local limit = ns.db.restoreLines
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf and cf.GetNumMessages and cf.GetMessageInfo and not ns.IsCombatLog(cf) then
      local lines = {}
      local n = cf:GetNumMessages()
      for j = math.max(1, n - limit + 1), n do
        local text, r, g, b = cf:GetMessageInfo(j)
        if not ns.IsSecret(text) and type(text) == "string" and text ~= DIVIDER
          and not ns.IsSecret(r) then
          lines[#lines + 1] = { text, r or 1, g or 1, b or 1 }
        end
      end
      if #lines > 0 then log[i] = lines end
    end
  end
  ns.charDB.log = log
end

function ns.RestoreChatLog()
  local log = ns.charDB.log
  if not (ns.db.restoreChat and log) then return end
  ns.bypass = true -- lines are already formatted; don't stamp them twice
  for i, lines in pairs(log) do
    local cf = _G["ChatFrame" .. i]
    if cf then
      for _, l in ipairs(lines) do
        if not (ns.IsOthersCraftingLine and ns.IsOthersCraftingLine(l[1])) then
          -- Lines saved by older versions used the old link format.
          local text = type(l[1]) == "string" and l[1]:gsub("|Hcmurl:", "|Haddon:ChatMaster:url:") or l[1]
          pcall(cf.AddMessage, cf, text, l[2], l[3], l[4])
        end
      end
      pcall(cf.AddMessage, cf, DIVIDER)
    end
  end
  ns.bypass = false
end
