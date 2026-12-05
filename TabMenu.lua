local ADDON, ns = ...

-- Chat Master entries in the right-click menu of every chat tab.

local function frameForTab(owner)
  local name = owner and owner.GetName and owner:GetName()
  local cf = name and _G[(name:gsub("Tab$", ""))]
  if cf and cf.AddMessage then return cf end
  if FCF_GetCurrentChatFrame then
    local ok, cur = pcall(FCF_GetCurrentChatFrame)
    if ok and cur then return cur end
  end
  return SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
end

local ENTRIES = {
  { "Chat Master options", function() ns.OpenOptions() end },
  { "Tab layouts", function() ns.OpenTabs() end },
  { "Copy this window", function(cf) ns.ShowCopy(cf) end },
  { "Friends", function() if ToggleFriendsFrame then ToggleFriendsFrame(1) end end },
}

-- Modern clients: the tab menu is built with the Menu API.
local function modern()
  if not (Menu and Menu.ModifyMenu) then return false end
  Menu.ModifyMenu("MENU_FCF_TAB", function(owner, root)
    local cf = frameForTab(owner)
    root:CreateDivider()
    root:CreateTitle("Chat Master")
    for _, e in ipairs(ENTRIES) do
      root:CreateButton(e[1], function() e[2](cf) end)
    end
  end)
  return true
end

-- Older clients: the tab menu is a UIDropDownMenu.
local function legacy()
  if not (FCFOptionsDropDown_Initialize and UIDropDownMenu_AddButton) then return end
  hooksecurefunc("FCFOptionsDropDown_Initialize", function(dropDown)
    if UIDROPDOWNMENU_MENU_LEVEL and UIDROPDOWNMENU_MENU_LEVEL ~= 1 then return end
    local cf = (dropDown and dropDown.chatFrame) or frameForTab(nil)
    local info = UIDropDownMenu_CreateInfo()
    info.text, info.isTitle, info.notCheckable = "Chat Master", true, true
    UIDropDownMenu_AddButton(info)
    for _, e in ipairs(ENTRIES) do
      info = UIDropDownMenu_CreateInfo()
      info.text, info.notCheckable = e[1], true
      info.func = function() e[2](cf) end
      UIDropDownMenu_AddButton(info)
    end
  end)
end

function ns.InitTabMenu()
  local ok, done = pcall(modern)
  if not (ok and done) then pcall(legacy) end
end
