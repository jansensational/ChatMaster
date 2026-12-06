local ADDON, ns = ...
local S = ns.Style

local f            -- the window
local layout       -- layout being edited
local tabIndex = 1 -- tab being edited

---------------------------------------------------------------------------
-- small widget helpers
---------------------------------------------------------------------------
-- House-style checkbox, with the smaller label this dense window needs.
-- onClick gets the checkbox itself (self:GetChecked()).
local function checkbox(parent, label, onClick)
  local cb = S.Check(parent, label)
  cb:SetSize(22, 22)
  cb.label:SetFontObject(GameFontHighlightSmall)
  cb:SetScript("OnClick", onClick)
  return cb
end

local function button(parent, text, w, onClick, tip)
  return S.Button(parent, text, w, onClick, tip)
end

local function editbox(parent, w, onChange)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 20)
  e:SetAutoFocus(false)
  e:SetMaxLetters(24)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  e:SetScript("OnTextChanged", function(self, user)
    if user then onChange(self:GetText()) end
  end)
  return e
end

local function label(parent, text, font)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
  fs:SetText(text)
  return fs
end

local function changed()
  if layout then ns.TouchLayout(layout) end
  f:Refresh()
end

local function currentTab()
  return layout and layout.tabs[tabIndex]
end

---------------------------------------------------------------------------
-- channel list: what you've joined + what layouts use + the usual ones
---------------------------------------------------------------------------
local function channelChoices()
  local list, seen = {}, {}
  local function add(name)
    if type(name) ~= "string" or name == "" then return end
    name = name:gsub("%s+%-%s+.*$", "")
    local key = name:lower()
    if not seen[key] then seen[key] = true; list[#list + 1] = name end
  end
  for _, c in ipairs(ns.COMMON_CHANNELS) do add(c) end
  local joined = { GetChannelList() }
  for _, v in ipairs(joined) do
    if type(v) == "string" then add(v) end
  end
  if layout then
    for _, t in ipairs(layout.tabs) do
      for _, c in ipairs(t.channels) do add(c) end
    end
  end
  return list
end

local function tabHasChannel(t, name)
  for i, c in ipairs(t.channels) do
    if c:lower() == name:lower() then return i end
  end
end

---------------------------------------------------------------------------
-- build
---------------------------------------------------------------------------
local function build()
  ns.db.tabsWindow = ns.db.tabsWindow or {}
  f = S.Window("ChatMasterTabsFrame", "Chat Master - Tab Layouts", 660, 660, ns.db.tabsWindow)
  f:SetFrameStrata("DIALOG")

  -- Row 1: choose / name / create / delete layouts
  local l1 = label(f, "Layout:")
  l1:SetPoint("TOPLEFT", 14, -44)
  local prev = button(f, "<", 24, function() f:Step(-1) end)
  prev:SetPoint("LEFT", l1, "RIGHT", 8, 0)
  f.layoutName = editbox(f, 160, function(text)
    if layout then layout.name = text; ns.TouchLayout(layout); f:RefreshStatus() end
  end)
  f.layoutName:SetPoint("LEFT", prev, "RIGHT", 10, 0)
  local nxt = button(f, ">", 24, function() f:Step(1) end)
  nxt:SetPoint("LEFT", f.layoutName, "RIGHT", 4, 0)
  f.counter = label(f, "", "GameFontDisableSmall")
  f.counter:SetPoint("LEFT", nxt, "RIGHT", 6, 0)

  local new = button(f, "New", 60, function()
    layout = ns.NewLayout("Layout " .. (#ns.db.layouts + 1), ns.StarterTabs())
    layout.arrangement = "quad"
    tabIndex = 1
    f:Refresh()
  end)
  new:SetPoint("TOPLEFT", 400, -40)

  local copy = button(f, "Copy my chat", 100, function()
    layout = ns.NewLayout(UnitName("player") .. "'s chat", ns.CaptureCurrent())
    tabIndex = 1
    f:Refresh()
  end)
  copy:SetPoint("LEFT", new, "RIGHT", 4, 0)
  f.delete = button(f, "Delete", 64, function()
    if not layout then return end
    if not IsShiftKeyDown() then
      ns.Print("hold Shift and click Delete to remove \"" .. layout.name .. "\".")
      return
    end
    ns.DeleteLayout(layout)
    layout = ns.db.layouts[1]
    tabIndex = 1
    f:Refresh()
  end)
  f.delete:SetPoint("LEFT", copy, "RIGHT", 4, 0)

  -- Row 2: use on this character / apply
  f.use = checkbox(f, "", function(self)
    if not layout then return end
    if self:GetChecked() then
      ns.charDB.layoutId = layout.id
      ns.ApplyLayout(layout)
    else
      ns.charDB.layoutId = nil
    end
    f:Refresh()
  end)
  f.use:SetPoint("TOPLEFT", 12, -70)
  f.apply = button(f, "Apply now", 90, function()
    if layout and ns.charDB.layoutId == layout.id then ns.ApplyLayout(layout); f:Refresh() end
  end)
  f.apply:SetPoint("TOPRIGHT", -14, -70)
  f.status = label(f, "", "GameFontHighlightSmall")
  f.status:SetPoint("RIGHT", f.apply, "LEFT", -8, 0)

  local line = f:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.82, 0, 0.25)
  line:SetPoint("TOPLEFT", 10, -100)
  line:SetPoint("TOPRIGHT", -10, -100)
  line:SetHeight(1)

  f.empty = label(f, "No layouts yet. Click |cffffffffNew|r for a starter layout, or |cffffffffCopy my chat|r to save this character's current tabs.", "GameFontHighlight")
  f.empty:SetPoint("TOP", 0, -140)
  f.empty:SetWidth(520)

  -- Body (hidden when there is no layout)
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", 0, -104)
  body:SetPoint("BOTTOMRIGHT")
  f.body = body

  -- Left: tab list
  label(body, "Tabs (left to right)"):SetPoint("TOPLEFT", 14, -6)
  f.rows = {}
  for i = 1, ns.MAX_ROWS do
    local r = CreateFrame("Button", nil, body)
    r:SetSize(160, 22)
    r:SetPoint("TOPLEFT", 14, -6 - i * 24)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetColorTexture(1, 0.82, 0, 0.18)
    r.bg:SetAllPoints()
    r.text = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    r.text:SetPoint("LEFT", 6, 0)
    r.text:SetPoint("RIGHT", -6, 0)
    r.text:SetJustifyH("LEFT")
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r:SetScript("OnClick", function() tabIndex = i; f:Refresh() end)
    f.rows[i] = r
  end
  local listBottom = -6 - (ns.MAX_ROWS + 1) * 24
  f.add = button(body, "Add tab", 78, function()
    if ns.CountNormalTabs(layout) >= ns.MAX_TABS then return end
    tinsert(layout.tabs, { name = "Tab " .. (#layout.tabs + 1), groups = {}, channels = {} })
    tabIndex = #layout.tabs
    changed()
  end)
  f.add:SetPoint("TOPLEFT", 14, listBottom)
  f.remove = button(body, "Remove", 78, function()
    local t = currentTab()
    if not t or (not t.combat and ns.CountNormalTabs(layout) <= 1) then return end
    tremove(layout.tabs, tabIndex)
    -- The main window must stay first.
    if layout.tabs[1] and layout.tabs[1].combat and layout.tabs[2] then
      layout.tabs[1], layout.tabs[2] = layout.tabs[2], layout.tabs[1]
    end
    tabIndex = math.min(tabIndex, #layout.tabs)
    changed()
  end)
  f.remove:SetPoint("LEFT", f.add, "RIGHT", 4, 0)
  f.up = button(body, "Move up", 78, function()
    local t0 = layout.tabs
    if tabIndex > 1 and not (tabIndex == 2 and (t0[2].combat or t0[1].combat)) then
      local t = layout.tabs
      t[tabIndex], t[tabIndex - 1] = t[tabIndex - 1], t[tabIndex]
      tabIndex = tabIndex - 1
      changed()
    end
  end)
  f.up:SetPoint("TOPLEFT", f.add, "BOTTOMLEFT", 0, -4)
  f.down = button(body, "Move down", 78, function()
    local t0 = layout.tabs
    if tabIndex < #layout.tabs and not (tabIndex == 1 and t0[2].combat) then
      local t = layout.tabs
      t[tabIndex], t[tabIndex + 1] = t[tabIndex + 1], t[tabIndex]
      tabIndex = tabIndex + 1
      changed()
    end
  end)
  f.down:SetPoint("LEFT", f.up, "RIGHT", 4, 0)
  f.addCombat = button(body, "Add Combat Log", 160, function()
    tinsert(layout.tabs, ns.NewCombatTab())
    tabIndex = #layout.tabs
    changed()
  end)
  f.addCombat:SetPoint("TOPLEFT", f.up, "BOTTOMLEFT", 0, -4)
  local note = label(body, "The first tab is the main chat\nwindow. Remove the Combat Log\nrow to hide it.", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", f.addCombat, "BOTTOMLEFT", 0, -8)
  note:SetJustifyH("LEFT")

  -- Arrangement: docked tabs or a 2x2 quad
  local arr = label(body, "Arrangement")
  arr:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -14)
  local function setArrangement(mode)
    layout.arrangement = mode
    changed()
  end
  f.arrTabs = checkbox(body, "Tabs in one window", function() setArrangement(nil) end)
  f.arrTabs:SetPoint("TOPLEFT", arr, "BOTTOMLEFT", -4, -4)
  f.arrQuad = checkbox(body, "Quad (4 windows, 2x2)", function() setArrangement("quad") end)
  f.arrQuad:SetPoint("TOPLEFT", f.arrTabs, "BOTTOMLEFT", 0, -2)
  f.arrStack = checkbox(body, "Stacked", function() setArrangement("stacked") end)
  f.arrStack:SetPoint("TOPLEFT", f.arrQuad, "BOTTOMLEFT", 0, -2)
  -- How many windows in the stack (2-4)
  local function stepStack(d)
    layout.stackCount = math.max(2, math.min(4, (layout.stackCount or 2) + d))
    changed()
  end
  f.stackMinus = button(body, "-", 22, function() stepStack(-1) end)
  f.stackMinus:SetPoint("LEFT", f.arrStack.label, "RIGHT", 8, 0)
  f.stackCount = label(body, "", "GameFontHighlightSmall")
  f.stackCount:SetPoint("LEFT", f.stackMinus, "RIGHT", 4, 0)
  f.stackPlus = button(body, "+", 22, function() stepStack(1) end)
  f.stackPlus:SetPoint("LEFT", f.stackCount, "RIGHT", 4, 0)
  f.moveQuad = button(body, "Move / resize windows", 160, function() ns.ShowQuadMover(layout) end)
  f.moveQuad:SetPoint("TOPLEFT", f.arrStack, "BOTTOMLEFT", 4, -6)

  -- Right: tab editor
  local X = 200
  label(body, "Tab name"):SetPoint("TOPLEFT", X, -6)
  f.tabName = editbox(body, 170, function(text)
    local t = currentTab()
    if t then t.name = text; ns.TouchLayout(layout); f:RefreshRows(); f:RefreshStatus() end
  end)
  f.tabName:SetPoint("TOPLEFT", X + 6, -24)
  f.default = checkbox(body, "Show this tab when I log in", function(self)
    for k, t in ipairs(layout.tabs) do t.default = (k == tabIndex) and self:GetChecked() or nil end
    changed()
  end)
  f.default:SetPoint("TOPLEFT", X + 200, -22)

  local ed = CreateFrame("Frame", nil, body)
  ed:SetAllPoints()
  f.ed = ed
  f.combatNote = label(body, "The Combat Log's filters are set by the game\n(right-click its tab). Here you only choose where it goes:\nmove this row to pick its spot, or Remove it to hide it.", "GameFontHighlight")
  f.combatNote:SetPoint("TOPLEFT", X, -60)
  f.combatNote:SetJustifyH("LEFT")
  label(ed, "Messages shown in this tab"):SetPoint("TOPLEFT", X, -56)
  f.cats = {}
  for i, cat in ipairs(ns.TAB_CATEGORIES) do
    local cb = checkbox(ed, cat[1], function(self)
      local t = currentTab()
      for _, g in ipairs(cat[2]) do t.groups[g] = self:GetChecked() or nil end
      changed()
    end)
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    cb:SetPoint("TOPLEFT", X + col * 150, -74 - row * 22)
    f.cats[i] = cb
  end

  local catRows = math.ceil(#ns.TAB_CATEGORIES / 3)
  local chanTop = -74 - catRows * 22 - 14
  label(ed, "Channels shown in this tab"):SetPoint("TOPLEFT", X, chanTop)
  f.chanTop = chanTop - 18
  f.chans = {}
end

local function chanBox(i)
  local cb = f.chans[i]
  if not cb then
    cb = checkbox(f.ed, "", function(self)
      local t = currentTab()
      local idx = tabHasChannel(t, self.channel)
      if self:GetChecked() and not idx then
        t.channels[#t.channels + 1] = self.channel
      elseif not self:GetChecked() and idx then
        tremove(t.channels, idx)
      end
      changed()
    end)
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    cb:SetPoint("TOPLEFT", 200 + col * 150, f.chanTop - row * 22)
    f.chans[i] = cb
  end
  return cb
end

---------------------------------------------------------------------------
-- refresh
---------------------------------------------------------------------------
local function indexOfLayout()
  for i, l in ipairs(ns.db.layouts) do if l == layout then return i end end
end

function ns.TabsUIStep(delta)
  local n = #ns.db.layouts
  if n == 0 then return end
  local i = ((indexOfLayout() or 1) - 1 + delta) % n + 1
  layout = ns.db.layouts[i]
  tabIndex = 1
  f:Refresh()
end

local function refreshStatus()
  local active = ns.ActiveLayout()
  if not layout then f.status:SetText("") return end
  if active ~= layout then
    f.status:SetText(active and S.Color("This character uses \"" .. active.name .. "\"", "dim") or "")
  elseif ns.charDB.appliedRev ~= layout.rev or ns.charDB.appliedId ~= layout.id then
    f.status:SetText(S.Color("Changes not applied here yet", "gold"))
  else
    f.status:SetText(S.Color("Applied", "good"))
  end
  f.apply:SetEnabled(active == layout)
end

local function refreshRows()
  for i, r in ipairs(f.rows) do
    local t = layout and layout.tabs[i]
    if t then
      r:Show()
      local corner = ns.SlotLabel(layout, i)
      r.text:SetText((t.combat and S.Color(t.name, "muted") or t.name) .. (t.default and ("  " .. S.Color("(login)", "gold")) or "")
        .. (corner and ("  " .. S.Color(corner, "dim")) or ""))
      r.bg:SetShown(i == tabIndex)
    else
      r:Hide()
    end
  end
end

local function refresh()
  if not layout or not indexOfLayout() then layout = ns.db.layouts[1] end
  local has = layout ~= nil
  f.body:SetShown(has)
  f.empty:SetShown(not has)
  f.use:SetEnabled(has)
  f.delete:SetEnabled(has)
  f.layoutName:SetEnabled(has)
  f.use.label:SetText("Use this layout on " .. UnitName("player") .. "  " .. S.Color("(each character picks its own)", "dim"))
  if not has then
    f.layoutName:SetText("")
    f.counter:SetText("")
    f.use:SetChecked(false)
    refreshStatus()
    return
  end

  if not f.layoutName:HasFocus() then f.layoutName:SetText(layout.name) end
  f.counter:SetText(indexOfLayout() .. "/" .. #ns.db.layouts)
  f.use:SetChecked(ns.charDB.layoutId == layout.id)
  refreshStatus()

  ns.EnsureCombatTab(layout)
  tabIndex = math.max(1, math.min(tabIndex, #layout.tabs))
  refreshRows()
  local hasCombat = false
  for _, x in ipairs(layout.tabs) do if x.combat then hasCombat = true end end
  f.add:SetEnabled(ns.CountNormalTabs(layout) < ns.MAX_TABS)
  f.addCombat:SetEnabled(not hasCombat)
  local cur = currentTab()
  f.remove:SetEnabled(cur and (cur.combat or ns.CountNormalTabs(layout) > 1))
  local mode = layout.arrangement
  f.arrTabs:SetChecked(mode ~= "quad" and mode ~= "stacked")
  f.arrQuad:SetChecked(mode == "quad")
  f.arrStack:SetChecked(mode == "stacked")
  local stacked = mode == "stacked"
  f.stackCount:SetText((layout.stackCount or 2) .. " windows")
  f.stackMinus:SetEnabled(stacked and (layout.stackCount or 2) > 2)
  f.stackPlus:SetEnabled(stacked and (layout.stackCount or 2) < 4)
  f.moveQuad:SetEnabled(ns.SlotCount(layout) > 0 and ns.ActiveLayout() == layout)

  local t = currentTab()
  f.ed:SetShown(not t.combat)
  f.combatNote:SetShown(t.combat and true or false)
  f.tabName:SetEnabled(not t.combat)
  if not f.tabName:HasFocus() then f.tabName:SetText(t.name) end
  f.default:SetChecked(t.default and true or false)
  for i, cat in ipairs(ns.TAB_CATEGORIES) do
    local on = false
    for _, g in ipairs(cat[2]) do if t.groups[g] then on = true break end end
    f.cats[i]:SetChecked(on)
  end

  local choices = channelChoices()
  for i, name in ipairs(choices) do
    if i > 24 then break end
    local cb = chanBox(i)
    cb.channel = name
    cb.label:SetText(name)
    cb:SetChecked(tabHasChannel(t, name) ~= nil)
    cb:Show()
  end
  for i = #choices + 1, #f.chans do f.chans[i]:Hide() end
end

---------------------------------------------------------------------------
-- Quad mover: a box you drag / resize; the four windows follow on release.
---------------------------------------------------------------------------
local mover
function ns.ShowQuadMover(l)
  if not l then return end
  if InCombatLockdown() then ns.Print("can't move chat in combat.") return end
  if not mover then
    mover = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    mover:SetFrameStrata("FULLSCREEN_DIALOG")
    mover:SetMovable(true)
    mover:SetResizable(true)
    if mover.SetResizeBounds then mover:SetResizeBounds(360, 220)
    elseif mover.SetMinResize then mover:SetMinResize(360, 220) end
    mover:SetClampedToScreen(true)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    mover:SetBackdropColor(1, 0.82, 0, 0.12)
    mover:SetBackdropBorderColor(1, 0.82, 0, 0.9)
    local text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    text:SetPoint("CENTER", 0, 14)
    text:SetText("Drag to move - drag the corner to resize")
    local function save()
      local q = ns.QuadArea(mover.layout)
      local wasApplied = ns.charDB.layoutId == mover.layout.id
        and ns.charDB.appliedId == mover.layout.id and ns.charDB.appliedRev == mover.layout.rev
      q.x, q.y = math.floor(mover:GetLeft() + 0.5), math.floor(mover:GetBottom() + 0.5)
      q.w, q.h = math.floor(mover:GetWidth() + 0.5), math.floor(mover:GetHeight() + 0.5)
      ns.TouchLayout(mover.layout)
      if wasApplied then
        -- Only the position changed: move the windows, no full rebuild needed.
        ns.PositionQuad(mover.layout)
        ns.charDB.appliedRev = mover.layout.rev
      end
      if mover.layout.arrangement == "stacked" then
        -- Height is set by the line count: snap the box to the windows.
        if not wasApplied then pcall(ns.PositionQuad, mover.layout) end
        if q.h then mover:SetHeight(q.h) end
      end
      if f and f:IsShown() then f:Refresh() end
    end
    mover:SetScript("OnDragStart", mover.StartMoving)
    mover:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); save() end)
    local grip = CreateFrame("Button", nil, mover)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function() mover:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() mover:StopMovingOrSizing(); save() end)
    local done = S.Button(mover, "Done", 80, function() save(); mover:Hide() end)
    done:SetPoint("CENTER", 0, -16)
  end
  mover.layout = l
  local q = ns.QuadArea(l)
  if l.arrangement == "stacked" and not q.h then
    q.h = 6 * 20 * ns.SlotCount(l)
  end
  local minH = l.arrangement == "stacked" and 60 or 220
  if mover.SetResizeBounds then mover:SetResizeBounds(200, minH)
  elseif mover.SetMinResize then mover:SetMinResize(200, minH) end
  mover:ClearAllPoints()
  mover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", q.x, q.y)
  mover:SetSize(q.w, q.h)
  mover:Show()
end

function ns.OpenTabs()
  if not f then
    build()
    f.Refresh = refresh
    f.RefreshRows = refreshRows
    f.RefreshStatus = refreshStatus
    f.Step = function(_, d) ns.TabsUIStep(d) end
    layout = ns.ActiveLayout() or ns.db.layouts[1]
  end
  f:Show()
  f:Refresh()
end
