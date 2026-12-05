local ADDON, ns = ...

local frame

local function build()
  -- House-style window; it always opens in the middle, so no saved position.
  frame = ns.Style.Window("ChatMasterCopyFrame", "", 560, 360)
  frame:SetFrameStrata("DIALOG")

  local sf = CreateFrame("ScrollFrame", "ChatMasterCopyScroll", frame, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 12, -32)
  sf:SetPoint("BOTTOMRIGHT", -32, 10)
  frame.scroll = sf

  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  eb:SetFontObject(ChatFontNormal)
  eb:SetWidth(510)
  eb:SetScript("OnEscapePressed", function() frame:Hide() end)
  -- Read-only: put the original text back if the user types.
  eb:SetScript("OnTextChanged", function(self, user)
    if user and frame.text then self:SetText(frame.text); self:HighlightText() end
  end)
  sf:SetScrollChild(eb)
  frame.edit = eb
end

local function show(title, text, toBottom)
  if not frame then build() end
  frame.title:SetText(title)
  frame.text = text
  frame.edit:SetText(text)
  frame:Show()
  frame.edit:SetFocus()
  frame.edit:HighlightText()
  C_Timer.After(0, function()
    local sf = frame.scroll
    sf:SetVerticalScroll(toBottom and sf:GetVerticalScrollRange() or 0)
  end)
end

function ns.ShowURL(url)
  show("Press Ctrl+C to copy the link", url, false)
  frame:SetHeight(96)
end

local function plain(text)
  text = text:gsub("|T.-|t", "")
  text = text:gsub("|A.-|a", "")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|cn.-:", "")
  text = text:gsub("|r", "")
  return text
end

function ns.ShowCopy(cf)
  if not (cf and cf.GetNumMessages and cf.GetMessageInfo) then
    ns.Print("this chat window can't be read.")
    return
  end
  local lines = {}
  for i = 1, cf:GetNumMessages() do
    local text = cf:GetMessageInfo(i)
    if ns.IsSecret(text) then
      lines[#lines + 1] = "<hidden by the game>"
    elseif type(text) == "string" then
      lines[#lines + 1] = plain(text)
    end
  end
  show("Chat copy - Ctrl+A then Ctrl+C", table.concat(lines, "\n"), true)
  frame:SetHeight(360)
end
