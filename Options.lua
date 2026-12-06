local ADDON, ns = ...
local S = ns.Style

local panel

-- key, label, live (true = applies without /reload)
local CHECKS = {
  { header = "Look" },
  { "hideButtons", "Hide the side buttons (scroll, menu, channels)" },
  { "fontOutline", "Outline chat text", true },
  { "editBoxTop",  "Put the typing box above the chat", true },
  { "copyButton",  "Show a copy button when hovering a chat window", true },
  { "showFriends", "Show the friends button", true },
  { header = "Text" },
  { "shortChannels", "Short channel names ([T], [G], [P] ...)", true },
  { "timestamps",    "Timestamps (off if Blizzard's timestamps are on)", true },
  { "urls",          "Make links (URLs) clickable to copy", true },
  { header = "Typing and history" },
  { "sticky",      "Remember the last channel you typed in (incl. whispers)" },
  { "arrowKeys",   "Up/Down arrows recall sent messages without Alt", true },
  { "saveHistory", "Keep sent messages across reloads", true },
  { "restoreChat", "Restore chat window text after a reload or relog", true },
  { header = "Filters" },
  { "hideOthersCrafting", "Hide other players' crafting messages", true },
  { "emoteBubbles", "Show emotes in a bubble above the player (needs their nameplate shown)", true },
}

local function build()
  panel = S.OptionsPanel("Chat Master",
    "A cleaner chat: short channel names, timestamps, clickable links, copy chat and history that survives reloads.")

  local tabsBtn = S.Button(panel, "Tab layouts...", 150, function() ns.OpenTabs() end,
    "Set up your chat tabs once and share them with all your characters.")
  tabsBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -14)

  local needsReload = S.Text(panel, "GameFontNormalSmall", "Reload to apply the changes marked (reload).", "bad")
  needsReload:Hide()

  local y = -64
  for _, opt in ipairs(CHECKS) do
    if opt.header then
      if y < -64 then y = y - 6 end
      S.Header(panel, opt.header, 16, y)
      y = y - 18
    else
      local key, label, live = opt[1], opt[2], opt[3]
      local cb = S.Check(panel, label .. (live and "" or ("  " .. S.Color("(reload)", "dim"))), nil, function(on)
        ns.db[key] = on
        if live then ns.ApplyAll() else needsReload:Show() end
      end)
      cb:SetPoint("TOPLEFT", 16, y)
      cb:SetScript("OnShow", function(self) self:SetChecked(ns.db[key]) end)
      y = y - 22
    end
  end

  -- Background darkness and tab visibility
  y = y - 6
  S.Header(panel, "Window", 16, y)
  y = y - 24
  local alphaText = S.Text(panel, "GameFontHighlight")
  alphaText:SetPoint("TOPLEFT", 20, y)
  local function refreshAlpha()
    alphaText:SetText(("Background darkness: %d%%"):format(ns.db.bgAlpha * 100 + 0.5))
  end
  local function step(delta)
    ns.db.bgAlpha = math.max(0, math.min(1, ns.db.bgAlpha + delta))
    refreshAlpha()
    ns.ApplyAll()
  end
  local minus = S.Button(panel, "-", 26, function() step(-0.05) end)
  minus:SetPoint("LEFT", alphaText, "RIGHT", 12, 0)
  local plus = S.Button(panel, "+", 26, function() step(0.05) end)
  plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
  panel:HookScript("OnShow", refreshAlpha)

  local TAB_MODES = { { 0, "Hidden" }, { 0.5, "Faint" }, { 1, "Always shown" } }
  local tabText = S.Text(panel, "GameFontHighlight", "Tabs when not hovering:")
  tabText:SetPoint("LEFT", plus, "RIGHT", 30, 0)
  local function tabMode()
    for i, m in ipairs(TAB_MODES) do
      if math.abs((ns.db.tabIdleAlpha or 0) - m[1]) < 0.01 then return i end
    end
    return 1
  end
  local tabBtn
  local function refreshTabs() tabBtn:SetText(TAB_MODES[tabMode()][2]) end
  tabBtn = S.Button(panel, "", 110, function()
    ns.db.tabIdleAlpha = TAB_MODES[tabMode() % #TAB_MODES + 1][1]
    ns.ApplyTabAlpha()
    refreshTabs()
  end, "Click to switch between Hidden, Faint and Always shown.")
  tabBtn:SetPoint("LEFT", tabText, "RIGHT", 8, 0)
  panel:HookScript("OnShow", refreshTabs)

  -- How fast tabs appear on hover
  y = y - 30
  local REVEAL = {
    { "instant", "Instantly" }, { "quick", "Quick" },
    { "default", "Blizzard default" }, { "slow", "Slow" },
  }
  local revealText = S.Text(panel, "GameFontHighlight", "Tabs appear on hover:")
  revealText:SetPoint("TOPLEFT", 20, y)
  local function revealMode()
    for i, m in ipairs(REVEAL) do
      if m[1] == (ns.db.tabReveal or "default") then return i end
    end
    return 3
  end
  local revealBtn
  local function refreshReveal() revealBtn:SetText(REVEAL[revealMode()][2]) end
  revealBtn = S.Button(panel, "", 130, function()
    ns.db.tabReveal = REVEAL[revealMode() % #REVEAL + 1][1]
    ns.ApplyTabAlpha()
    refreshReveal()
  end, "How fast the tabs show up when you move the mouse over a chat window.\n"
    .. "Instantly: no wait and no fade.  Quick: no wait, short fade.\n"
    .. "Blizzard default: a short wait.  Slow: a longer wait, so tabs don't flash when the mouse passes over.\n"
    .. "Does nothing if tabs are set to Always shown.")
  revealBtn:SetPoint("LEFT", revealText, "RIGHT", 8, 0)
  panel:HookScript("OnShow", refreshReveal)

  y = y - 32
  local reload = S.Button(panel, "Reload UI", 110, ReloadUI)
  reload:SetPoint("TOPLEFT", 20, y)
  needsReload:SetPoint("LEFT", reload, "RIGHT", 10, 0)

  local help = S.Text(panel, "GameFontDisableSmall",
    "Shift + mouse wheel jumps to the top/bottom of a chat window.\n"
    .. "/cm tabs opens tab layouts.  /cm copy copies the current window.  /cm clearhistory forgets sent messages.")
  help:SetPoint("TOPLEFT", reload, "BOTTOMLEFT", 0, -10)
end

function ns.BuildOptions()
  build()
  S.RegisterOptions(panel)
end

function ns.OpenOptions()
  S.OpenOptions(panel)
end
