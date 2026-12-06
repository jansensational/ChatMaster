local ADDON, ns = ...

local STICKY = {
  "SAY", "PARTY", "RAID", "GUILD", "OFFICER", "WHISPER", "BN_WHISPER",
  "CHANNEL", "INSTANCE_CHAT",
}

local skinned = {}

local function getEditBox(cf)
  return cf.editBox or _G[(cf:GetName() or "") .. "EditBox"]
end

local function makeBorder(eb)
  local border = {}
  local function line(p1, p2, horiz)
    local t = eb:CreateTexture(nil, "BACKGROUND", nil, -7)
    t:SetColorTexture(1, 1, 1, 1)
    t:SetPoint(p1, eb.cmBG, p1)
    t:SetPoint(p2, eb.cmBG, p2)
    if horiz then t:SetHeight(1) else t:SetWidth(1) end
    border[#border + 1] = t
  end
  line("TOPLEFT", "TOPRIGHT", true)
  line("BOTTOMLEFT", "BOTTOMRIGHT", true)
  line("TOPLEFT", "BOTTOMLEFT", false)
  line("TOPRIGHT", "BOTTOMRIGHT", false)
  eb.cmBorder = border
end

local function colorBorder(eb)
  if not eb.cmBorder then return end
  local r, g, b = 0.35, 0.35, 0.4
  local chatType = eb:GetAttribute("chatType")
  local info = chatType and ChatTypeInfo[chatType]
  if chatType == "CHANNEL" then
    local target = eb:GetAttribute("channelTarget")
    info = (target and ChatTypeInfo["CHANNEL" .. target]) or info
  end
  if info and info.r and eb:HasFocus() then r, g, b = info.r, info.g, info.b end
  for _, t in ipairs(eb.cmBorder) do t:SetVertexColor(r, g, b, 1) end
end

local function place(eb, cf)
  eb:ClearAllPoints()
  -- Quad: one typing box spanning the whole grid (below the bottom row,
  -- or above the top row's tabs).
  local tl, tr, bl, br
  if ns.EdgeFrames then tl, tr, bl, br = ns.EdgeFrames() end
  if tl then
    if ns.db.editBoxTop then
      eb:SetPoint("BOTTOMLEFT", tl, "TOPLEFT", -4, 28)
      eb:SetPoint("BOTTOMRIGHT", tr, "TOPRIGHT", 4, 28)
    else
      eb:SetPoint("TOPLEFT", bl, "BOTTOMLEFT", -4, -6)
      eb:SetPoint("TOPRIGHT", br, "BOTTOMRIGHT", 4, -6)
    end
    eb:SetHeight(22)
    return
  end
  if ns.db.editBoxTop then
    eb:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -4, 28)
    eb:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", 4, 28)
  else
    eb:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", -4, -6)
    eb:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", 4, -6)
  end
  eb:SetHeight(22)
end

-- Arrow-key mode. With "arrows without Alt" on, plain Up/Down recall sent
-- messages, but WoW then ignores Alt+Up/Down. So while Alt is held we switch
-- the box back to Alt mode and both ways work.
local function arrowMode(eb)
  if not eb.SetAltArrowKeyMode then return end
  local alt = IsAltKeyDown and IsAltKeyDown()
  eb:SetAltArrowKeyMode((not ns.db.arrowKeys) or alt and true or false)
end

local function skin(eb, cf)
  if not skinned[eb] then
    skinned[eb] = cf
    for _, region in ipairs({ eb:GetRegions() }) do
      if region:GetObjectType() == "Texture" then
        region:SetTexture(nil)
        region:SetAlpha(0)
      end
    end
    eb.cmBG = eb:CreateTexture(nil, "BACKGROUND", nil, -8)
    eb.cmBG:SetPoint("TOPLEFT", 0, 0)
    eb.cmBG:SetPoint("BOTTOMRIGHT", 0, 0)
    eb.cmBG:SetColorTexture(0, 0, 0, 0.6)
    makeBorder(eb)
    eb:HookScript("OnEditFocusGained", colorBorder)
    eb:HookScript("OnEditFocusLost", colorBorder)
    if eb.SetHistoryLines then eb:SetHistoryLines(50) end
    if ns.HookHistory then ns.HookHistory(eb) end
  end
  pcall(place, eb, cf)
  arrowMode(eb)
  colorBorder(eb)
end

function ns.SkinEditBoxes()
  ns.ForEachChatFrame(function(cf)
    local eb = getEditBox(cf)
    if eb then skin(eb, cf) end
  end)
end

function ns.InitEditBox()
  if ns.db.sticky and ChatTypeInfo then
    for _, t in ipairs(STICKY) do
      if ChatTypeInfo[t] then ChatTypeInfo[t].sticky = 1 end
    end
  end
  ns.SkinEditBoxes()

  if ChatEdit_UpdateHeader then
    hooksecurefunc("ChatEdit_UpdateHeader", function(eb)
      if skinned[eb] then colorBorder(eb) end
    end)
  end
  -- Blizzard can re-anchor the box or reset arrow-key mode when chat opens.
  if ChatEdit_ActivateChat then
    hooksecurefunc("ChatEdit_ActivateChat", function(eb)
      local cf = skinned[eb]
      if cf then
        pcall(place, eb, cf)
        arrowMode(eb)
      end
    end)
  end

  local mods = CreateFrame("Frame")
  local ok = pcall(mods.RegisterEvent, mods, "MODIFIER_STATE_CHANGED")
  if ok then
    mods:SetScript("OnEvent", function(_, _, key)
      if key ~= "LALT" and key ~= "RALT" then return end
      for eb in pairs(skinned) do pcall(arrowMode, eb) end
    end)
  end
end
