local ADDON, ns = ...

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local function hideForever(obj)
  if obj and obj.SetParent then obj:SetParent(hiddenParent) end
end

local BG_TEXTURES = CHAT_FRAME_TEXTURES or {
  "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture",
  "BottomRightTexture", "LeftTexture", "RightTexture", "BottomTexture", "TopTexture",
}

local skinned = {}

local function clearTexture(region)
  if region and region.GetObjectType and region:GetObjectType() == "Texture" then
    region:SetTexture(nil)
    region:SetAlpha(0)
  end
end

local function styleFont(cf)
  local font, size = cf:GetFont()
  if not font then return end
  cf:SetFont(font, size, ns.db.fontOutline and "OUTLINE" or "")
  cf:SetShadowOffset(1, -1)
  cf:SetShadowColor(0, 0, 0, ns.db.fontOutline and 0.4 or 1)
end

local function skinTab(cf, name)
  local tab = _G[name .. "Tab"]
  if not tab or tab.cmSkinned then return end
  tab.cmSkinned = true
  local keep = {
    [tab.glow or _G[name .. "TabGlow"] or false] = true,
    [tab.conversationIcon or _G[name .. "TabConversationIcon"] or false] = true,
  }
  for _, region in ipairs({ tab:GetRegions() }) do
    if not keep[region] then clearTexture(region) end
  end
  local fs = tab:GetFontString() or tab.Text or _G[name .. "TabText"]
  if fs then
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    -- A dark plate behind the name and an accent line on the active tab,
    -- so tabs stand out when they fade in.
    tab.cmBG = tab:CreateTexture(nil, "BACKGROUND", nil, -6)
    tab.cmBG:SetColorTexture(0, 0, 0, 0.75)
    tab.cmBG:SetPoint("TOPLEFT", fs, "TOPLEFT", -8, 5)
    tab.cmBG:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 8, -5)
    tab.cmLine = tab:CreateTexture(nil, "BORDER")
    tab.cmLine:SetColorTexture(1, 0.82, 0, 1)
    tab.cmLine:SetPoint("BOTTOMLEFT", tab.cmBG, "BOTTOMLEFT")
    tab.cmLine:SetPoint("BOTTOMRIGHT", tab.cmBG, "BOTTOMRIGHT")
    tab.cmLine:SetHeight(2)
  end
  cf.cmTab = tab
end

-- Blizzard's own hover timing, remembered so "Default" can put it back.
local blizzShowDelay = CHAT_TAB_SHOW_DELAY
local blizzFadeTime = CHAT_FRAME_FADE_TIME

-- How fast tabs appear when the mouse moves over a chat window.
-- "instant": no wait, no fade. "quick": no wait. "slow": twice Blizzard's wait.
local function applyReveal()
  local mode = ns.db.tabReveal or "default"
  if blizzShowDelay then
    local delay = blizzShowDelay
    if mode == "instant" or mode == "quick" then delay = 0
    elseif mode == "slow" then delay = math.max(0.5, blizzShowDelay * 2) end
    CHAT_TAB_SHOW_DELAY = delay
  end
  if blizzFadeTime then
    CHAT_FRAME_FADE_TIME = (mode == "instant") and 0.01 or blizzFadeTime
  end
end

-- Tab visibility when the mouse is not over the chat: 0 hidden, 0.5 faint, 1 shown.
function ns.ApplyTabAlpha()
  applyReveal()
  local a = ns.db.tabIdleAlpha or 0
  CHAT_FRAME_TAB_SELECTED_NOMOUSE_ALPHA = a
  CHAT_FRAME_TAB_NORMAL_NOMOUSE_ALPHA = a
  CHAT_FRAME_TAB_SELECTED_MOUSEOVER_ALPHA = 1
  CHAT_FRAME_TAB_NORMAL_MOUSEOVER_ALPHA = 1
  ns.ForEachChatFrame(function(cf)
    if FCFTab_UpdateAlpha then pcall(FCFTab_UpdateAlpha, cf) end
  end)
end

local function makeButton(cf, icon, tip, onClick)
  local b = CreateFrame("Button", nil, cf)
  b:SetSize(18, 18)
  b:SetFrameLevel(cf:GetFrameLevel() + 5)
  b:SetNormalTexture(icon)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetAlpha(0)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(tip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

function ns.SkinChatFrame(cf)
  local name = cf:GetName()
  if not name then return end

  if not skinned[cf] then
    skinned[cf] = true

    -- Our background replaces Blizzard's nine textures.
    for _, t in ipairs(BG_TEXTURES) do clearTexture(_G[name .. t]) end
    cf.cmBG = cf:CreateTexture(nil, "BACKGROUND", nil, -8)
    cf.cmBG:SetPoint("TOPLEFT", -4, 4)
    cf.cmBG:SetPoint("BOTTOMRIGHT", 4, -4)

    if ns.db.hideButtons then
      hideForever(cf.buttonFrame or _G[name .. "ButtonFrame"])
      hideForever(cf.ScrollBar)
      hideForever(cf.ScrollToBottomButton)
    end

    if cf.SetResizeBounds then
      pcall(cf.SetResizeBounds, cf, 160, 60)
    elseif cf.SetMinResize then
      pcall(cf.SetMinResize, cf, 160, 60)
    end
    cf:SetClampRectInsets(0, 0, 0, 0)

    -- Wheel: Shift = top/bottom, Ctrl = page, plain = 3 lines.
    cf:EnableMouseWheel(true)
    cf:SetScript("OnMouseWheel", function(self, delta)
      if IsShiftKeyDown() then
        if delta > 0 then self:ScrollToTop() else self:ScrollToBottom() end
      elseif IsControlKeyDown() then
        if delta > 0 then self:PageUp() else self:PageDown() end
      else
        for _ = 1, 3 do
          if delta > 0 then self:ScrollUp() else self:ScrollDown() end
        end
      end
    end)

    cf.cmCopy = makeButton(cf, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
      "Copy chat", function() ns.ShowCopy(cf) end)
    cf.cmCopy:SetPoint("TOPRIGHT", cf, "TOPRIGHT", 2, 2)

    cf.cmBottom = makeButton(cf, "Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up",
      "Jump to newest", function() cf:ScrollToBottom() end)
    cf.cmBottom:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 2, -2)
  end

  skinTab(cf, name)
  styleFont(cf)
  cf.cmBG:SetColorTexture(0, 0, 0, ns.db.bgAlpha)
end

function ns.ApplyAll()
  ns.ForEachChatFrame(ns.SkinChatFrame)
  if ns.SkinEditBoxes then ns.SkinEditBoxes() end
  if ns.PlaceFriendsButton then pcall(ns.PlaceFriendsButton) end
end

-- Show the copy / jump-to-bottom buttons only when they're useful.
local elapsed = 0
local function onUpdate(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.1 then return end
  elapsed = 0
  for cf in pairs(skinned) do
    if cf:IsVisible() then
      local over = cf:IsMouseOver(4, -4, -4, 4)
      cf.cmCopy:SetAlpha((over and ns.db.copyButton) and 1 or 0)
      cf.cmCopy:EnableMouse(over and ns.db.copyButton or false)
      local atBottom = not cf.AtBottom or cf:AtBottom()
      cf.cmBottom:SetAlpha(atBottom and 0 or (over and 1 or 0.6))
      cf.cmBottom:EnableMouse(not atBottom)
      local tab = cf.cmTab
      if tab and tab.cmLine then
        tab.cmLine:SetShown(cf == SELECTED_CHAT_FRAME or not cf.isDocked)
      end
    end
  end
end

local function skinLater()
  C_Timer.After(0, function()
    ns.ForEachChatFrame(function(cf)
      ns.SkinChatFrame(cf)
      ns.HookChatFrame(cf)
    end)
    if ns.SkinEditBoxes then ns.SkinEditBoxes() end
  end)
end

-- The friends / social button sits on the side bar we hide, so give it its
-- own spot: just above the top-right corner of the main chat window.
function ns.PlaceFriendsButton()
  local b = _G.QuickJoinToastButton or _G.FriendsMicroButton
  if not b or InCombatLockdown() then return end
  b.cmOrigParent = b.cmOrigParent or b:GetParent()
  if ns.db.showFriends == false then
    b:SetParent(hiddenParent)
    return
  end
  if not ns.db.hideButtons then
    -- Side bar is shown: the button stays where Blizzard puts it.
    b:SetParent(b.cmOrigParent)
    return
  end
  b:SetParent(UIParent)
  b:SetFrameStrata("LOW")
  b:ClearAllPoints()
  b:SetPoint("BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 4, 4)
  b:SetScale(0.85)
  b:Show()
end

function ns.InitSkin()
  if ns.db.tabIdleAlpha == nil then
    ns.db.tabIdleAlpha = (ns.db.fadeTabs == false) and 1 or 0
  end
  if ns.db.hideButtons then
    hideForever(_G.ChatFrameMenuButton)
    hideForever(_G.ChatFrameChannelButton)
    hideForever(_G.ChatFrameToggleVoiceDeafenButton)
    hideForever(_G.ChatFrameToggleVoiceMuteButton)
  end
  ns.PlaceFriendsButton()
  if FCF_UpdateButtonSide then
    hooksecurefunc("FCF_UpdateButtonSide", function() pcall(ns.PlaceFriendsButton) end)
  end

  ns.ApplyAll()
  ns.driver:SetScript("OnUpdate", onUpdate)

  ns.ApplyTabAlpha()

  -- New / temporary (whisper) windows get the same treatment.
  for _, fn in ipairs({ "FCF_OpenTemporaryWindow", "FCF_OpenNewWindow" }) do
    if _G[fn] then hooksecurefunc(fn, skinLater) end
  end
  -- Blizzard resets the font when you change the size from the tab menu.
  if FCF_SetChatWindowFontSize then
    hooksecurefunc("FCF_SetChatWindowFontSize", function()
      ns.ForEachChatFrame(function(cf) if skinned[cf] then styleFont(cf) end end)
    end)
  end
end
