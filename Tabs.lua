local ADDON, ns = ...

-- Tab layouts: account-wide lists of chat tabs that any character can load.
-- layout = { id, name, rev, tabs = { { name, default, groups = {GROUP=true}, channels = {"Trade", ...} } } }

ns.TAB_CATEGORIES = {
  { "Say / Yell / Emote",   { "SAY", "YELL", "EMOTE" } },
  { "Whispers",             { "WHISPER", "BN_WHISPER", "AFK", "DND", "IGNORED" } },
  { "Guild",                { "GUILD", "GUILD_ACHIEVEMENT" } },
  { "Officer",              { "OFFICER" } },
  { "Party",                { "PARTY", "PARTY_LEADER" } },
  { "Raid",                 { "RAID", "RAID_LEADER", "RAID_WARNING" } },
  { "Instance / BG",        { "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "BATTLEGROUND",
                              "BATTLEGROUND_LEADER", "BG_HORDE", "BG_ALLIANCE", "BG_NEUTRAL" } },
  { "NPC speech",           { "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER",
                              "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER" } },
  { "System & errors",      { "SYSTEM", "ERRORS", "CHANNEL", "TARGETICONS", "BN_INLINE_TOAST_ALERT" } },
  { "Loot & money",         { "LOOT", "MONEY", "CURRENCY", "OPENING" } },
  { "XP / Rep / Honor",     { "COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_MISC_INFO" } },
  { "Skills & professions", { "SKILL", "TRADESKILLS", "PET_INFO" } },
  { "Achievements",         { "ACHIEVEMENT" } },
}

ns.COMMON_CHANNELS = { "General", "Trade", "LocalDefense", "LookingForGroup", "WorldDefense" }

local NUM = NUM_CHAT_WINDOWS or 10
ns.MAX_TABS = NUM - 1 -- normal tabs; one window is the combat log
ns.MAX_ROWS = NUM     -- normal tabs + the Combat Log row

---------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------
local function frameCall(method, cf, ...)
  local g = _G["ChatFrame_" .. method]
  if g then return pcall(g, cf, ...) end
  if cf[method] then return pcall(cf[method], cf, ...) end
end

local function baseChannel(name)
  return (tostring(name):gsub("%s+%-%s+.*$", ""))
end

local function windowInfo(i)
  local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
  return name, shown, docked
end

local function isCombatWindow(cf, i)
  if ns.IsCombatLog(cf) then return true end
  return i == 2 and windowInfo(2) == (COMBAT_LOG or "Combat Log")
end

local function findFrameByName(name)
  for i = 1, NUM do
    local n, shown, docked = windowInfo(i)
    local cf = _G["ChatFrame" .. i]
    if cf and n == name and (shown or docked or i == 1) and not isCombatWindow(cf, i) then
      return cf
    end
  end
end

local function combatFrame()
  return _G.COMBATLOG or _G.ChatFrame2
end

function ns.NewCombatTab()
  return { combat = true, name = COMBAT_LOG or "Combat Log", groups = {}, channels = {} }
end

-- Older layouts didn't list the Combat Log; it sat docked with the first tab.
function ns.EnsureCombatTab(l)
  if l.combatV then return end
  l.combatV = true
  for _, t in ipairs(l.tabs) do if t.combat then return end end
  tinsert(l.tabs, ns.NewCombatTab())
end

local function firstNormal(l)
  for k, t in ipairs(l.tabs) do if not t.combat then return k end end
end

function ns.CountNormalTabs(l)
  local n = 0
  for _, t in ipairs(l.tabs) do if not t.combat then n = n + 1 end end
  return n
end

-- The chat frame that shows layout tab k.
local function frameFor(l, k)
  local t = l.tabs[k]
  if not t then return end
  if t.combat then return combatFrame() end
  if k == firstNormal(l) then return ChatFrame1 end
  return findFrameByName(t.name)
end
ns.FrameFor = frameFor

function ns.CopyTab(t)
  local c = { name = t.name, default = t.default, groups = {}, channels = {} }
  for g in pairs(t.groups) do c.groups[g] = true end
  for _, ch in ipairs(t.channels) do c.channels[#c.channels + 1] = ch end
  return c
end

---------------------------------------------------------------------------
-- layouts
---------------------------------------------------------------------------
function ns.GetLayout(id)
  for _, l in ipairs(ns.db.layouts) do
    if l.id == id then return l end
  end
end

function ns.ActiveLayout()
  return ns.charDB.layoutId and ns.GetLayout(ns.charDB.layoutId)
end

function ns.TouchLayout(l)
  l.rev = (l.rev or 0) + 1
end

function ns.NewLayout(name, tabs)
  ns.db.nextLayoutId = (ns.db.nextLayoutId or 1)
  local l = { id = ns.db.nextLayoutId, name = name, rev = 1, tabs = tabs or {}, combatV = true }
  ns.db.nextLayoutId = ns.db.nextLayoutId + 1
  tinsert(ns.db.layouts, l)
  return l
end

function ns.DeleteLayout(l)
  for i, x in ipairs(ns.db.layouts) do
    if x == l then tremove(ns.db.layouts, i) break end
  end
  if ns.charDB.layoutId == l.id then ns.charDB.layoutId = nil end
end

local function groupsOf(list)
  local set = {}
  for _, cat in ipairs(ns.TAB_CATEGORIES) do
    for _, label in ipairs(list) do
      if cat[1] == label then
        for _, g in ipairs(cat[2]) do set[g] = true end
      end
    end
  end
  return set
end

function ns.StarterTabs()
  return {
    { name = "Chat", default = true, channels = {},
      groups = groupsOf({ "Say / Yell / Emote", "NPC speech", "System & errors", "Achievements" }) },
    { name = "Social", channels = {},
      groups = groupsOf({ "Whispers", "Guild", "Officer", "Party", "Raid", "Instance / BG" }) },
    { name = "World", channels = { "General", "Trade", "LocalDefense", "LookingForGroup", "WorldDefense" },
      groups = {} },
    { name = "Loot", channels = {},
      groups = groupsOf({ "Loot & money", "XP / Rep / Honor", "Skills & professions" }) },
    ns.NewCombatTab(),
  }
end

-- Snapshot this character's current chat tabs.
function ns.CaptureCurrent()
  local tabs, seen = {}, {}
  local function add(cf)
    if not cf or seen[cf] or cf.isTemporary then return end
    seen[cf] = true
    local i = cf:GetID()
    if not i or i < 1 or i > NUM then return end
    local name, shown, docked = windowInfo(i)
    if not (shown or docked or i == 1) or not name or name == "" then return end
    if isCombatWindow(cf, i) then
      if i ~= 1 then tabs[#tabs + 1] = ns.NewCombatTab() end
      return
    end
    local t = { name = name, groups = {}, channels = {}, default = (cf == SELECTED_CHAT_FRAME) }
    for _, g in ipairs({ GetChatWindowMessages(i) }) do
      if type(g) == "string" then t.groups[g] = true end
    end
    local ch = { GetChatWindowChannels(i) }
    for k = 1, #ch, 2 do
      if type(ch[k]) == "string" then t.channels[#t.channels + 1] = baseChannel(ch[k]) end
    end
    tabs[#tabs + 1] = t
  end
  add(ChatFrame1) -- tab 1 is always ChatFrame1
  if FCFDock_GetChatFrames and GENERAL_CHAT_DOCK then
    for _, cf in ipairs(FCFDock_GetChatFrames(GENERAL_CHAT_DOCK)) do add(cf) end
  end
  for i = 1, NUM do add(_G["ChatFrame" .. i]) end
  return tabs
end

---------------------------------------------------------------------------
-- applying
---------------------------------------------------------------------------
local function syncChannels(cf, tab)
  local want = {}
  for _, c in ipairs(tab.channels) do want[c:lower()] = c end
  local have = {}
  local list = { GetChatWindowChannels(cf:GetID()) }
  for k = 1, #list, 2 do
    local name = list[k]
    if type(name) == "string" then
      local base = baseChannel(name)
      have[base:lower()] = true
      if not want[base:lower()] then
        frameCall("RemoveChannel", cf, name)
        if base ~= name then frameCall("RemoveChannel", cf, base) end
      end
    end
  end
  for key, c in pairs(want) do
    if not have[key] then frameCall("AddChannel", cf, c) end
  end
end

local function setupTab(cf, tab)
  if FCF_SetWindowName then pcall(FCF_SetWindowName, cf, tab.name) end
  frameCall("RemoveAllMessageGroups", cf)
  for g in pairs(tab.groups) do
    if not ChatTypeGroup or ChatTypeGroup[g] then frameCall("AddMessageGroup", cf, g) end
  end
  syncChannels(cf, tab)
end

local function selectDefault(l)
  for k, tab in ipairs(l.tabs) do
    if tab.default then
      local cf = frameFor(l, k)
      if cf and FCF_SelectDockFrame and cf.isDocked then pcall(FCF_SelectDockFrame, cf) end
      return
    end
  end
end

---------------------------------------------------------------------------
-- Quad: tabs 1-4 become four windows in a 2x2 grid.
---------------------------------------------------------------------------
local TAB_H, GAP = 26, 10
ns.QUAD_CORNERS = { "top-left", "top-right", "bottom-left", "bottom-right" }

-- How many separate windows the arrangement uses (0 = everything docked).
function ns.SlotCount(l)
  if not l then return 0 end
  if l.arrangement == "quad" then return 4 end
  if l.arrangement == "stacked" then return math.max(2, math.min(4, l.stackCount or 2)) end
  return 0
end

-- Where layout row k ends up, for the tab list.
function ns.SlotLabel(l, k)
  local n = ns.SlotCount(l)
  if n == 0 then return nil end
  if l.arrangement == "quad" then
    return ns.QUAD_CORNERS[k] or "docked top-left"
  end
  if k > n then return "docked top" end
  if k == 1 then return "top" elseif k == n then return "bottom" end
  return "middle"
end

local STACK_LINES = 6

-- Height of a chat window that shows `lines` lines of its current font.
local function linesHeight(cf, lines)
  local _, size = cf:GetFont()
  size = tonumber(size) or 14
  local spacing = (cf.GetSpacing and tonumber(cf:GetSpacing())) or 0
  return math.ceil(lines * (size + spacing) + 6)
end

-- Stacked windows have their own spot: narrower than the quad (2/3 of its
-- width) and as tall as STACK_LINES lines each, so only x, y, w are kept.
local function stackArea(l)
  if not l.stack then
    local q = l.quad
    l.stack = q and { x = q.x, y = q.y, w = math.floor(q.w * 2 / 3 + 0.5) }
      or { x = 20, y = 40, w = math.floor(UIParent:GetWidth() * 0.3) }
  end
  return l.stack
end

function ns.QuadArea(l)
  if l.arrangement == "stacked" then return stackArea(l) end
  if not l.quad then
    l.quad = {
      x = 20, y = 40,
      w = math.floor(UIParent:GetWidth() * 0.45),
      h = math.floor(UIParent:GetHeight() * 0.42),
    }
  end
  return l.quad
end

-- The separate windows of the active layout (quad corners or stacked
-- windows, top first), or nil when everything is docked.
function ns.QuadFrames()
  local l = ns.ActiveLayout()
  local n = ns.SlotCount(l)
  if n == 0 then return end
  local q = { n = math.min(n, #l.tabs), stacked = l.arrangement == "stacked" }
  for k = 1, q.n do
    q[k] = frameFor(l, k)
  end
  return q
end

-- Frames to hang the typing box from: top-left, top-right, bottom-left, bottom-right.
function ns.EdgeFrames()
  local q = ns.QuadFrames()
  if not (q and q[1]) then return end
  if q.stacked then
    local last = q[q.n] or q[1]
    return q[1], q[1], last, last
  end
  return q[1], q[2] or q[1], q[3] or q[1], q[4] or q[3] or q[2] or q[1]
end

local positioning = false
-- Where each separate window belongs (frame -> {x, y, w, h}), so we can put
-- it back if the game nudges it (its own save/restore of chat positions
-- drifts a little each time).
local spotsByFrame = {}

local function doPosition(l)
  wipe(spotsByFrame)
  local a = ns.QuadArea(l)
  local n = ns.SlotCount(l)
  local cw, ch, spots
  if l.arrangement == "stacked" then
    cw = a.w
    ch = 0
    for k = 1, math.min(n, #l.tabs) do
      local cf = frameFor(l, k)
      if cf then ch = math.max(ch, linesHeight(cf, STACK_LINES)) end
    end
    if ch == 0 then ch = linesHeight(ChatFrame1, STACK_LINES) end
    a.h = n * ch + n * TAB_H + (n - 1) * GAP -- for the mover box
    spots = {}
    for k = 1, n do spots[k] = { a.x, a.y + (n - k) * (ch + TAB_H + GAP) } end
  else
    cw = (a.w - GAP) / 2
    ch = (a.h - 2 * TAB_H - GAP) / 2
    spots = { -- x, y (bottom-left of each window)
      { a.x,            a.y + ch + TAB_H + GAP },
      { a.x + cw + GAP, a.y + ch + TAB_H + GAP },
      { a.x,            a.y },
      { a.x + cw + GAP, a.y },
    }
  end
  for k = 1, math.min(n, #l.tabs) do
    local cf = frameFor(l, k)
    if cf then
      if cf ~= ChatFrame1 and cf.isDocked and FCF_UnDockFrame then pcall(FCF_UnDockFrame, cf) end
      -- Without this Blizzard keeps snapping the main window back to its
      -- default spot (bottom-left above the action bars).
      if cf.SetUserPlaced then pcall(cf.SetUserPlaced, cf, true) end
      cf:ClearAllPoints()
      cf:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", spots[k][1], spots[k][2])
      cf:SetSize(cw, ch)
      spotsByFrame[cf] = { spots[k][1], spots[k][2], cw, ch }
      cf:Show()
      if FCF_SavePositionAndDimensions then pcall(FCF_SavePositionAndDimensions, cf) end
    end
  end
  if FCF_DockUpdate then pcall(FCF_DockUpdate) end
  ns.AnchorQuadTabs()
  if ns.SkinEditBoxes then ns.SkinEditBoxes() end
end

function ns.PositionQuad(l)
  if InCombatLockdown() or positioning then return end
  positioning = true
  local ok, err = pcall(doPosition, l)
  positioning = false
  if not ok then geterrorhandler()(err) end
end

-- Undocked quad windows keep their tab sitting right on top of them.
local anchoring = false
function ns.AnchorQuadTabs()
  if anchoring then return end
  local q = ns.QuadFrames()
  if not q then return end
  anchoring = true
  for k = 1, q.n do
    local cf = q[k]
    local tab = cf and cf ~= ChatFrame1 and _G[cf:GetName() .. "Tab"]
    if tab and not cf.isDocked then
      tab:ClearAllPoints()
      tab:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", 2, 2)
      tab:Show()
      if FCFTab_UpdateAlpha then pcall(FCFTab_UpdateAlpha, cf) end
    end
  end
  anchoring = false
end

local function hookDock()
  for _, fn in ipairs({ "FCF_DockUpdate", "FCFDock_UpdateTabs" }) do
    if _G[fn] then hooksecurefunc(fn, function() pcall(ns.AnchorQuadTabs) end) end
  end
  -- Stacked windows are sized in lines: follow font size changes.
  if FCF_SetChatWindowFontSize then
    hooksecurefunc("FCF_SetChatWindowFontSize", function()
      local l = ns.ActiveLayout()
      if l and l.arrangement == "stacked" then
        C_Timer.After(0, function() pcall(ns.PositionQuad, l) end)
      end
    end)
  end
  -- Blizzard re-places the main chat window from time to time; put it back.
  if FCF_UpdateDockPosition then
    hooksecurefunc("FCF_UpdateDockPosition", function()
      local l = ns.ActiveLayout()
      if ns.SlotCount(l) > 0 then pcall(ns.PositionQuad, l) end
    end)
  end
end

local pending
function ns.ApplyLayout(l)
  if not l or #l.tabs == 0 then return end
  if InCombatLockdown() then
    pending = l
    ns.Print("chat tabs will update when combat ends.")
    return
  end
  -- Close every extra window (not ChatFrame1, not the combat log).
  for i = 2, NUM do
    local cf = _G["ChatFrame" .. i]
    local _, shown, docked = windowInfo(i)
    if cf and (shown or docked) and not isCombatWindow(cf, i) and FCF_Close then
      pcall(FCF_Close, cf)
    end
  end
  ns.EnsureCombatTab(l)
  local first = firstNormal(l)
  if not first then return end
  setupTab(ChatFrame1, l.tabs[first])
  local opened = 1
  for k, tab in ipairs(l.tabs) do
    if k ~= first and not tab.combat and opened < ns.MAX_TABS then
      opened = opened + 1
      local ok, cf = pcall(FCF_OpenNewWindow, tab.name, true)
      if not (ok and type(cf) == "table" and cf.GetID) then cf = findFrameByName(tab.name) end
      if cf then setupTab(cf, tab) end
    end
  end
  ns.ApplyCombatState(l)
  ns.RedockInOrder(l)
  if ns.SlotCount(l) > 0 then ns.PositionQuad(l) end
  selectDefault(l)
  ns.charDB.appliedId, ns.charDB.appliedRev = l.id, l.rev
end

-- Show or hide the Combat Log depending on whether the layout lists it.
function ns.ApplyCombatState(l)
  local cf = combatFrame()
  if not cf or InCombatLockdown() then return end
  local listed = false
  for _, t in ipairs(l.tabs) do if t.combat then listed = true end end
  local tab = _G[cf:GetName() .. "Tab"]
  if listed then
    if SetChatWindowShown then pcall(SetChatWindowShown, cf:GetID(), true) end
    if not cf.isDocked and ns.SlotCount(l) == 0 and FCF_DockFrame then
      pcall(FCF_DockFrame, cf, #(FCFDock_GetChatFrames and FCFDock_GetChatFrames(GENERAL_CHAT_DOCK) or {}) + 1, false)
    end
    if tab then tab:Show() end
  else
    if cf.isDocked and FCF_UnDockFrame then pcall(FCF_UnDockFrame, cf) end
    if SetChatWindowShown then pcall(SetChatWindowShown, cf:GetID(), false) end
    cf:Hide()
    if tab then tab:Hide() end
    if FCF_DockUpdate then pcall(FCF_DockUpdate) end
  end
end

-- Put the docked tabs (all of them, or the ones past the 4 quad corners)
-- into the first window's tab bar in layout order.
function ns.RedockInOrder(l)
  if not (FCF_DockFrame and FCF_UnDockFrame) then return end
  local slots = ns.SlotCount(l)
  local list = {}
  for k, t in ipairs(l.tabs) do
    local cf = frameFor(l, k)
    if cf and cf ~= ChatFrame1 and k > slots then list[#list + 1] = cf end
  end
  for _, cf in ipairs(list) do
    if cf.isDocked then pcall(FCF_UnDockFrame, cf) end
  end
  for i, cf in ipairs(list) do
    cf:Show()
    pcall(FCF_DockFrame, cf, i + 1, false)
  end
end

-- Keep channels where the layout says (Blizzard re-adds Trade to the first
-- tab when you enter a city).
function ns.EnforceLayout()
  local l = ns.ActiveLayout()
  if not l or InCombatLockdown() then return end
  for k, tab in ipairs(l.tabs) do
    local cf = not tab.combat and frameFor(l, k)
    if cf then syncChannels(cf, tab) end
  end
end

-- Twice a second, snap any separate window that moved back into place.
local guard = CreateFrame("Frame")
local guardElapsed = 0
guard:SetScript("OnUpdate", function(_, dt)
  guardElapsed = guardElapsed + dt
  if guardElapsed < 0.5 then return end
  guardElapsed = 0
  local l = ns.db and ns.ActiveLayout()
  if not l or ns.SlotCount(l) == 0 then wipe(spotsByFrame) return end
  for cf, s in pairs(spotsByFrame) do
    local left, bottom = cf:GetLeft(), cf:GetBottom()
    if left and bottom and not (IsMouseButtonDown("LeftButton") and cf:IsMouseOver()) then
      if math.abs(left - s[1]) > 1 or math.abs(bottom - s[2]) > 1
        or math.abs(cf:GetWidth() - s[3]) > 1 or math.abs(cf:GetHeight() - s[4]) > 1 then
        cf:ClearAllPoints()
        cf:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", s[1], s[2])
        cf:SetSize(s[3], s[4])
      end
    end
  end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_CHANNEL_NOTICE")
local enforceQueued = false
ev:SetScript("OnEvent", function(_, event, isLogin, isReload)
  if not ns.db then return end
  if event == "PLAYER_ENTERING_WORLD" then
    local first = isLogin or isReload
    if first and not ev.hooked then ev.hooked = true; hookDock() end
    C_Timer.After(first and 1.5 or 1, function()
      local l = ns.ActiveLayout()
      if not l then return end
      if ns.charDB.appliedId ~= l.id or ns.charDB.appliedRev ~= l.rev then
        ns.ApplyLayout(l)
      else
        ns.EnforceLayout()
        pcall(ns.ApplyCombatState, l)
        if ns.SlotCount(l) > 0 then pcall(ns.PositionQuad, l) end
        pcall(ns.AnchorQuadTabs)
        if first then selectDefault(l) end
      end
    end)
  elseif event == "PLAYER_REGEN_ENABLED" then
    if pending then local l = pending; pending = nil; ns.ApplyLayout(l) end
  elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
    if not enforceQueued and ns.ActiveLayout() then
      enforceQueued = true
      C_Timer.After(0.5, function() enforceQueued = false; ns.EnforceLayout() end)
    end
  end
end)
