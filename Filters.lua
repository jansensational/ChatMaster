local ADDON, ns = ...

local function addFilter(event, fn)
  if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter(event, fn)
  elseif ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
    ChatFrameUtil.AddMessageEventFilter(event, fn)
  end
end

local function shortName(name)
  if Ambiguate then
    local ok, n = pcall(Ambiguate, name, "none")
    if ok and n then return n end
  end
  return (name:gsub("%-.*$", ""))
end

---------------------------------------------------------------------------
-- Hide other players' crafting messages ("Bob creates [Linen Bandage].")
---------------------------------------------------------------------------
local function toPattern(fmt)
  local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", ".+"):gsub("%%%%d", "%%d+")
  return "^" .. p .. "$"
end

local firstPerson = {}
for _, g in ipairs({ "TRADESKILL_LOG_FIRSTPERSON", "CREATED_ITEM", "CREATED_ITEM_MULTIPLE" }) do
  local s = _G[g]
  if type(s) == "string" and s:find("^You") then firstPerson[#firstPerson + 1] = toPattern(s) end
end

local function isMine(msg, sender)
  if sender and not ns.IsSecret(sender) and sender ~= "" then
    if shortName(sender) == UnitName("player") then return true end
  end
  if msg:find("^You ") then return true end
  for _, p in ipairs(firstPerson) do
    if msg:match(p) then return true end
  end
  return false
end

-- For restored chat lines: "19:51 Bob creates [Item]." from someone else?
local thirdPerson = toPattern(type(TRADESKILL_LOG_THIRDPERSON) == "string"
  and TRADESKILL_LOG_THIRDPERSON or "%s creates %s.")
function ns.IsOthersCraftingLine(text)
  if not (ns.db and ns.db.hideOthersCrafting) or type(text) ~= "string" then return false end
  local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
  plain = plain:gsub("^%[?%d%d?:%d%d:?%d?%d?%]?%s*", "")
  return plain:match(thirdPerson) ~= nil and not plain:find("^You ")
end

local function craftFilter(_, _, msg, sender)
  if not (ns.db and ns.db.hideOthersCrafting) then return false end
  if ns.IsSecret(msg) or type(msg) ~= "string" then return false end
  return not isMine(msg, sender)
end

---------------------------------------------------------------------------
-- Emote bubbles: show /emotes above the player's nameplate, like Say/Yell.
---------------------------------------------------------------------------
local DURATION = 6
local bubbles = {}     -- active, keyed by nameplate
local pool = {}

local function findPlate(name)
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  local ok, plates = pcall(C_NamePlate.GetNamePlates)
  if not ok or not plates then return end
  for _, plate in ipairs(plates) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then
      local ok2, n = pcall(UnitName, unit)
      if ok2 and not ns.IsSecret(n) and n == name then return plate end
    end
  end
end

local function newBubble()
  local b = tremove(pool)
  if b then return b end
  b = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  b:SetFrameStrata("BACKGROUND")
  b:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  b:SetBackdropColor(0, 0, 0, 0.7)
  b:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
  b.text = b:CreateFontString(nil, "OVERLAY")
  b.text:SetFontObject(_G.ChatBubbleFont or GameFontHighlight)
  b.text:SetPoint("CENTER")
  b.text:SetJustifyH("CENTER")
  b:SetScript("OnUpdate", function(self)
    if GetTime() > self.expires or not (self.plate and self.plate:IsVisible()) then
      self:Hide()
      bubbles[self.plate] = nil
      self.plate = nil
      pool[#pool + 1] = self
    end
  end)
  return b
end

local function showBubble(plate, text)
  local b = bubbles[plate] or newBubble()
  bubbles[plate] = b
  b.plate = plate
  b.expires = GetTime() + DURATION
  b.text:SetWidth(0)
  b.text:SetText(text)
  if b.text:GetStringWidth() > 220 then b.text:SetWidth(220) end
  local info = ChatTypeInfo and ChatTypeInfo.EMOTE
  if info then b.text:SetTextColor(info.r, info.g, info.b) end
  b:SetSize(b.text:GetWidth() + 18, b.text:GetHeight() + 14)
  b:ClearAllPoints()
  if not pcall(b.SetPoint, b, "BOTTOM", plate, "TOP", 0, 6) then
    bubbles[plate] = nil
    return
  end
  b:Show()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, msg, sender)
  if not (ns.db and ns.db.emoteBubbles) then return end
  if ns.IsSecret(msg) or ns.IsSecret(sender) or type(msg) ~= "string" or type(sender) ~= "string" then return end
  local name = shortName(sender)
  if name == UnitName("player") then return end -- you have no nameplate
  local plate = findPlate(name)
  if not plate then return end
  -- /e text arrives without the name; built-in emotes (/wave) already include it.
  local text = event == "CHAT_MSG_EMOTE" and (name .. " " .. msg) or msg
  pcall(showBubble, plate, text)
end)

function ns.InitFilters()
  addFilter("CHAT_MSG_TRADESKILLS", craftFilter)
end
