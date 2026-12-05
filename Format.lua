local ADDON, ns = ...

-- Short names for the global channels, keyed by lowercased name without spaces.
local CHANNEL_SHORT = {
  general          = "Gen",
  trade            = "T",
  localdefense     = "LD",
  worlddefense     = "WD",
  lookingforgroup  = "LFG",
  guildrecruitment = "GR",
  services         = "S",
  world            = "W",
  newcomerschat    = "N",
  hardcore         = "HC",
}

-- Short names for chat types, keyed by the text shown in the [brackets].
local TYPE_SHORT = {}
local function addType(globalName, english, short)
  TYPE_SHORT[_G[globalName] or english] = short
  TYPE_SHORT[english] = short
end
addType("CHAT_MSG_GUILD",                "Guild",               "G")
addType("CHAT_MSG_OFFICER",              "Officer",             "O")
addType("CHAT_MSG_PARTY",                "Party",               "P")
addType("CHAT_MSG_PARTY_LEADER",         "Party Leader",        "PL")
addType("CHAT_MSG_RAID",                 "Raid",                "R")
addType("CHAT_MSG_RAID_LEADER",          "Raid Leader",         "RL")
addType("CHAT_MSG_RAID_WARNING",         "Raid Warning",        "RW")
addType("INSTANCE_CHAT",                 "Instance",            "I")
addType("INSTANCE_CHAT_LEADER",          "Instance Leader",     "IL")
addType("CHAT_MSG_BATTLEGROUND",         "Battleground",        "BG")
addType("CHAT_MSG_BATTLEGROUND_LEADER",  "Battleground Leader", "BGL")

local function shortName(name)
  local short = TYPE_SHORT[name]
  if short then return short end
  -- "2. Trade - City" -> number 2, channel "Trade"
  local num, chan = name:match("^(%d+)%.%s*(.+)$")
  chan = (chan or name):gsub("%s+%-%s+.*$", "")
  local key = chan:gsub("%s", ""):lower()
  short = CHANNEL_SHORT[key]
  if short then return short end
  return num and (num .. "." .. chan) or chan
end

local function shortenChannels(text)
  text = text:gsub("|Hchannel:(.-)|h%[(.-)%]|h", function(data, name)
    return "|Hchannel:" .. data .. "|h[" .. shortName(name) .. "]|h"
  end)
  -- Raid warnings are not links: "[Raid Warning] Name: ..."
  text = text:gsub("^%[(.-)%]", function(name)
    local s = TYPE_SHORT[name]
    if s then return "[" .. s .. "]" end
  end, 1)
  return text
end

---------------------------------------------------------------------------
-- URLs
---------------------------------------------------------------------------
local URL_PATTERNS = {
  "^%a[%w+.-]*://[^|]+$",                -- https://..., ts3server://...
  "^www%.[%w_-]+%.[^|]+$",               -- www.example.com
  "^[%w_-]+%.[%w_.-]*%a%a+/[^|]*$",      -- discord.gg/abc
  "^%d+%.%d+%.%d+%.%d+:?%d*/?[^|]*$",    -- 1.2.3.4:5678
}

local function isURL(word)
  if word:find("|", 1, true) then return false end
  for _, p in ipairs(URL_PATTERNS) do
    if word:match(p) then return true end
  end
  return false
end

local function linkWord(word)
  local core, tail = word:match("^(.-)([%.,!%?%)%]\"']*)$")
  if core ~= "" and isURL(core) then
    return "|cff3fa9f5|Haddon:ChatMaster:url:" .. core .. "|h[" .. core .. "]|h|r" .. tail
  end
end

local function linkURLs(text)
  -- Protect existing links and textures so we never touch their insides.
  local saved = {}
  local function protect(s)
    saved[#saved + 1] = s
    return "\001" .. #saved .. "\001"
  end
  text = text:gsub("|H.-|h.-|h", protect)
  text = text:gsub("|T.-|t", protect)
  text = text:gsub("|A.-|a", protect)
  text = text:gsub("[^%s\001]+", function(word) return linkWord(word) end)
  text = text:gsub("\001(%d+)\001", function(i) return saved[tonumber(i)] end)
  return text
end

---------------------------------------------------------------------------
-- AddMessage hook
---------------------------------------------------------------------------
local function blizzardTimestamps()
  local fmt = _G.CHAT_TIMESTAMP_FORMAT
  if fmt and fmt ~= "" and fmt ~= "none" then return true end
  local ok, cvar = pcall(GetCVar, "showTimestamps")
  return ok and cvar and cvar ~= "none" and cvar ~= "" and cvar ~= "0"
end

-- Does the line already begin with a time like 19:57 or [19:57:16]?
local function hasTimestamp(text)
  local plain = text:gsub("^|c%x%x%x%x%x%x%x%x", ""):gsub("^|cn.-:", "")
  return plain:find("^%[?%d%d?:%d%d") ~= nil
end

function ns.Format(text)
  local db = ns.db
  if db.shortChannels then text = shortenChannels(text) end
  if db.urls then text = linkURLs(text) end
  if db.timestamps and not blizzardTimestamps() and not hasTimestamp(text) then
    text = "|cff8a8a8a" .. date(db.timeFormat) .. "|r " .. text
  end
  return text
end

function ns.HookChatFrame(cf)
  if cf.cmOrigAddMessage or ns.IsCombatLog(cf) then return end
  local orig = cf.AddMessage
  cf.cmOrigAddMessage = orig
  cf.AddMessage = function(self, text, ...)
    if not ns.bypass and not ns.IsSecret(text) and type(text) == "string" then
      local ok, new = pcall(ns.Format, text)
      if ok and type(new) == "string" then text = new end
    end
    return orig(self, text, ...)
  end

  -- Watch link clicks AFTER Blizzard's own handler. Never replace that
  -- handler: anything it opens (like the player menu's "Copy Character Name")
  -- would then count as addon code and get blocked.
  cf:HookScript("OnHyperlinkClick", function(_, link) ns.HandleLink(link) end)
end

-- Our URL links: "addon:ChatMaster:url:<url>" (old lines: "cmurl:<url>").
local lastLink, lastTime
function ns.HandleLink(link)
  if ns.IsSecret(link) or type(link) ~= "string" then return end
  local url = link:match("^addon:ChatMaster:url:(.+)$") or link:match("^cmurl:(.+)$")
  if not url then return end
  -- The click can arrive both here and through EventRegistry; open once.
  local now = GetTime()
  if link == lastLink and lastTime == now then return end
  lastLink, lastTime = link, now
  ns.ShowURL(url)
end

function ns.InitFormat()
  ns.ForEachChatFrame(ns.HookChatFrame)
  -- Modern clients pass "addon:" links to addons through EventRegistry.
  if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link)
      ns.HandleLink(link)
    end, ns)
  end
end
