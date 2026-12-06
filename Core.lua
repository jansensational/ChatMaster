local ADDON, ns = ...
ChatMaster = ns

ns.defaults = {
  -- look
  bgAlpha      = 0.35,
  hideButtons  = true,
  fadeTabs     = true,
  tabReveal    = "default",
  fontOutline  = false,
  editBoxTop   = false,
  -- text
  shortChannels = true,
  timestamps    = true,
  timeFormat    = "%H:%M",
  urls          = true,
  copyButton    = true,
  showFriends   = true,
  -- edit box / history
  sticky        = true,
  arrowKeys     = true,
  saveHistory   = true,
  restoreChat   = true,
  restoreLines  = 100,
  -- filters
  hideOthersCrafting = true,
  emoteBubbles  = true,
  history       = {},
  -- tab layouts (account-wide)
  layouts       = {},
  nextLayoutId  = 1,
}

local function copyDefaults(src, dst)
  for k, v in pairs(src) do
    if dst[k] == nil then
      dst[k] = type(v) == "table" and {} or v
    end
  end
end

-- True when the client hands us a "secret" value we must not touch.
function ns.IsSecret(v)
  return issecretvalue and issecretvalue(v) or false
end

function ns.IsCombatLog(cf)
  if cf == _G.COMBATLOG then return true end
  if IsCombatLog then
    local ok, res = pcall(IsCombatLog, cf)
    if ok and res then return true end
  end
  return false
end

-- Every chat frame Blizzard knows about (numbered + temporary whisper windows).
function ns.ForEachChatFrame(fn)
  local seen = {}
  local function visit(cf)
    if cf and not seen[cf] then
      seen[cf] = true
      local ok, err = pcall(fn, cf)
      if not ok then geterrorhandler()(err) end
    end
  end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do visit(_G["ChatFrame" .. i]) end
  for _, name in ipairs(CHAT_FRAMES or {}) do visit(_G[name]) end
end

function ns.Print(msg)
  ns.Style.Print("Chat Master", msg)
end

local driver = CreateFrame("Frame")
ns.driver = driver
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_LOGOUT")
driver:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    ChatMasterDB = ChatMasterDB or {}
    ChatMasterCharDB = ChatMasterCharDB or {}
    copyDefaults(ns.defaults, ChatMasterDB)
    ns.db = ChatMasterDB
    ns.charDB = ChatMasterCharDB
    if ns.RestoreChatLog then pcall(ns.RestoreChatLog) end
  elseif event == "PLAYER_LOGIN" then
    for _, step in ipairs({ "InitFormat", "InitSkin", "InitEditBox", "InitFilters", "InitTabMenu", "BuildOptions" }) do
      if ns[step] then
        local ok, err = pcall(ns[step])
        if not ok then geterrorhandler()(err) end
      end
    end
  elseif event == "PLAYER_LOGOUT" then
    if ns.SaveChatLog then pcall(ns.SaveChatLog) end
  end
end)

SLASH_CHATMASTER1 = "/chatmaster"
SLASH_CHATMASTER2 = "/cm"
SlashCmdList.CHATMASTER = function(msg)
  local cmd, rest = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "tabs" or cmd == "layout" or cmd == "layouts" then
    ns.OpenTabs()
  elseif cmd == "copy" then
    ns.ShowCopy(SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME)
  elseif cmd == "alpha" and tonumber(rest) then
    ns.db.bgAlpha = math.max(0, math.min(1, tonumber(rest)))
    ns.ApplyAll()
    ns.Print(("background alpha %.2f"):format(ns.db.bgAlpha))
  elseif cmd == "clearhistory" then
    wipe(ns.db.history)
    ns.Print("sent-message history cleared.")
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    ns.OpenOptions()
  else
    ns.Print("/cm  - options")
    ns.Print("/cm tabs  - tab layouts shared by all your characters")
    ns.Print("/cm copy  - copy the current chat window")
    ns.Print("/cm alpha 0-1  - background darkness")
    ns.Print("/cm clearhistory  - forget sent messages")
  end
end
