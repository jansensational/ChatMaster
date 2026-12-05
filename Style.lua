-- JeanBob Eerste house style for WoW addons (shared UI kit), v5
-- Taken from the look of Tooltip Master and Macro Book: Blizzard-native
-- frames, gold section headers with a faint gold rule, dark tooltip-style
-- boxes with grey borders, gold-tinted selected rows.
--
-- Copy this file unchanged into each addon and list it first in the .toc.
-- It only writes to the addon's own namespace (ns.Style), never to globals,
-- so several of these addons can be installed together without clashing.
-- The master copy lives in ~/.claude/skills/jbe-addon-style/Style.lua.
local _, ns = ...
if ns.Style then return end

local S = { VERSION = 5, AUTHOR = "JeanBob Eerste" }
ns.Style = S

---------------------------------------------------------------------------
-- Colours (r, g, b)
---------------------------------------------------------------------------
S.C = {
  gold   = { 1, 0.82, 0 },      -- headers, accent, addon name in chat
  white  = { 1, 1, 1 },         -- tooltip titles, main text
  muted  = { 0.7, 0.7, 0.7 },   -- secondary text, row sub-lines
  note   = { 0.75, 0.75, 0.75 },-- footer note
  dim    = { 0.5, 0.5, 0.5 },   -- "(folder name)" style asides
  good   = { 0.3, 1, 0.3 },
  bad    = { 1, 0.3, 0.3 },
  warn   = { 1, 0.6, 0.2 },
  border = { 0.6, 0.6, 0.6 },
}

function S.Hex(name)
  local c = S.C[name] or S.C.white
  return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

-- S.Color("text", "gold") -> "|cffffd100text|r"
function S.Color(text, name)
  return "|cff" .. S.Hex(name) .. tostring(text) .. "|r"
end

-- Chat output: "Addon Name: message" with the name in gold.
function S.Print(addonTitle, msg)
  DEFAULT_CHAT_FRAME:AddMessage(S.Color(addonTitle .. ":", "gold") .. " " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Tooltips: white title, wrapped yellow-ish body (Blizzard default colour)
---------------------------------------------------------------------------
function S.Tooltip(widget, title, body, anchor)
  if widget.SetMotionScriptsWhileDisabled then widget:SetMotionScriptsWhileDisabled(true) end
  widget:SetScript("OnEnter", function(self)
    local t = type(title) == "function" and title(self) or title
    local b = type(body) == "function" and body(self) or body
    if not t and not b then return end
    GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
    if t then GameTooltip:AddLine(t, 1, 1, 1) end
    if b then GameTooltip:AddLine(b, nil, nil, nil, true) end
    GameTooltip:Show()
  end)
  widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
function S.Text(parent, font, text, color)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  if text then fs:SetText(text) end
  if color then fs:SetTextColor(unpack(S.C[color])) end
  fs:SetJustifyH("LEFT")
  return fs
end

-- Gold section header with a faint gold rule running to the right edge.
function S.Header(parent, text, x, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("TOPLEFT", x or 16, y)
  fs:SetText(text)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.82, 0, 0.25)
  line:SetHeight(1)
  line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
  line:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
  fs.line = line
  return fs
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------
-- Checkbox with a label on the right. onClick(checked)
function S.Check(parent, label, tip, onClick)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
  cb.label:SetText(label or "")
  cb:SetScript("OnClick", function(self)
    if onClick then onClick(self:GetChecked() and true or false) end
  end)
  if tip then S.Tooltip(cb, label, tip) end
  return cb
end

-- Standard red Blizzard button, 22 high.
function S.Button(parent, text, width, onClick, tip)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 120, 22)
  b:SetText(text)
  if onClick then b:SetScript("OnClick", onClick) end
  if tip then S.Tooltip(b, text, tip, "ANCHOR_TOP") end
  return b
end

-- Search/input box with a grey hint shown while empty. onChange(text)
function S.Input(parent, width, hint, onChange)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(width or 150, 20)
  e:SetAutoFocus(false)
  e.hint = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  e.hint:SetPoint("LEFT", 2, 0)
  e.hint:SetText(hint or "")
  e:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    self.hint:SetShown(t == "")
    if onChange then onChange((t:match("^%s*(.-)%s*$"))) end
  end)
  e:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return e
end

---------------------------------------------------------------------------
-- Boxes and lists
---------------------------------------------------------------------------
local BACKDROP = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

-- Dark inset box with a thin grey border. strong = darker, for text editors.
function S.Box(parent, strong)
  local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetBackdrop(BACKDROP)
  if strong then
    f:SetBackdropColor(0, 0, 0, 0.7)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  else
    f:SetBackdropColor(0, 0, 0, 0.4)
    f:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8)
  end
  return f
end

-- Scroll area inside `parent`; returns scroll, content. Position the scroll yourself.
function S.Scroll(parent, name)
  local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(200, 1)
  scroll:SetScrollChild(content)
  scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(math.max(50, w)) end)
  return scroll, content
end

-- Clickable list row: gold tint when selected, quest-log glow on hover.
-- row.name (gold) and row.sub (grey small) are ready to fill; icon optional.
function S.Row(parent, height, withIcon)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(height or 34)
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetAllPoints()
  r.sel:SetColorTexture(1, 0.82, 0, 0.18)
  r.sel:Hide()
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  local left = r
  if withIcon then
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize((height or 34) - 6, (height or 34) - 6)
    r.icon:SetPoint("LEFT", 4, 0)
    left = r.icon
  end
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.sub:SetTextColor(unpack(S.C.muted))
  for _, fs in ipairs({ r.name, r.sub }) do
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetPoint("RIGHT", -4, 0)
  end
  if withIcon then
    r.name:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, -1)
    r.sub:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 6, 1)
  else
    r.name:SetPoint("TOPLEFT", 6, -3)
    r.sub:SetPoint("BOTTOMLEFT", 6, 3)
  end
  function r:SetSelected(on) self.sel:SetShown(on and true or false) end
  return r
end

---------------------------------------------------------------------------
-- Status line: gold info, green ok, red error
---------------------------------------------------------------------------
function S.Status(parent)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  local function set(msg, c) fs:SetText(msg or "") fs:SetTextColor(unpack(c)) end
  function fs:Info(msg) set(msg, S.C.gold) end
  function fs:Ok(msg) set(msg, S.C.good) end
  function fs:Err(msg) set(msg, S.C.bad) end
  return fs
end

---------------------------------------------------------------------------
-- Feedback note, required at the bottom of every options panel
---------------------------------------------------------------------------
function S.Feedback(parent, addonTitle, bottom)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("BOTTOMLEFT", 16, bottom or 12)
  fs:SetPoint("BOTTOMRIGHT", -16, bottom or 12)
  fs:SetJustifyH("LEFT")
  fs:SetTextColor(unpack(S.C.note))
  -- No download sites named: Wago's Developer Agreement forbids promoting another
  -- brand or service inside an addon.
  fs:SetText("Enjoying " .. addonTitle .. "? Please leave a constructive comment for "
    .. S.Color(S.AUTHOR, "gold") .. " on the page you downloaded it from - it helps make it better.")
  return fs
end

---------------------------------------------------------------------------
-- Standalone window: Blizzard frame with inset, title, drag to move
-- (position saved in db.pos), Esc closes. `globalName` must be unique,
-- e.g. "MacroBookFrame". DIALOG strata puts it in front of the Settings
-- screen, so a launcher page can open it while Settings stays open.
---------------------------------------------------------------------------
function S.Window(globalName, title, width, height, db)
  local f = CreateFrame("Frame", globalName, UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(width, height)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if db then
      local p, _, rp, x, y = self:GetPoint()
      db.pos = { p, rp, x, y }
    end
  end)
  if db and db.pos then
    f:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
  else
    f:SetPoint("CENTER")
  end
  if globalName then tinsert(UISpecialFrames, globalName) end
  local t = f.TitleText
  if not t then
    t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("TOP", 0, -5)
  end
  t:SetText(title)
  f.title = t
  f:Hide()
  return f
end

---------------------------------------------------------------------------
-- Options panel (Esc > Options > AddOns): large gold title, grey subtitle,
-- feedback note at the bottom. Build your controls from y = -64 down and
-- keep the bottom 40 px free for the note. Then call S.RegisterOptions.
---------------------------------------------------------------------------
function S.OptionsPanel(addonTitle, subtitle)
  local p = CreateFrame("Frame")
  p.name = addonTitle
  p:Hide()
  p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  p.title:SetPoint("TOPLEFT", 16, -16)
  p.title:SetText(addonTitle)
  if subtitle then
    p.sub = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.sub:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -6)
    p.sub:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    p.sub:SetJustifyH("LEFT")
    p.sub:SetText(subtitle)
  end
  p.feedback = S.Feedback(p, addonTitle)
  return p
end

function S.RegisterOptions(panel)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    local cat = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(cat)
    panel.category = cat
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
  return panel.category
end

function S.OpenOptions(panel)
  if panel.category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(panel.category:GetID())
    return true
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
    return true
  end
  return false
end

---------------------------------------------------------------------------
-- Launcher page: for addons whose real UI is their own window. Shows in
-- Esc > Options > AddOns with a big button that opens the window in front
-- of the Settings screen (give the window DIALOG strata, as S.Window does),
-- the addon's chat commands and the feedback note. Registers itself.
--   commands = { { "/cmd", "what it does" }, ... }   (keep each line short)
---------------------------------------------------------------------------
function S.LauncherPanel(addonTitle, subtitle, buttonText, onOpen, commands)
  local p = S.OptionsPanel(addonTitle, subtitle)

  local open = S.Button(p, buttonText, 220, function() onOpen() end)
  open:SetHeight(28)
  open:SetPoint("TOPLEFT", 16, -72)
  p.openButton = open

  if commands and #commands > 0 then
    local y = -124
    S.Header(p, "Chat commands", 16, y)
    y = y - 24
    for _, c in ipairs(commands) do
      local cmd = S.Text(p, "GameFontNormal", c[1])
      cmd:SetPoint("TOPLEFT", 24, y)
      local what = S.Text(p, "GameFontHighlight", c[2])
      what:SetPoint("TOPLEFT", 180, y)
      what:SetPoint("RIGHT", p, "RIGHT", -16, 0)
      y = y - 22
    end
  end

  S.RegisterOptions(p)
  return p
end
