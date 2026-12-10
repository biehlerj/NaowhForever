-- RaidListWindow.lua: the Raid List window (/nf raidlist): how many of each consumable on the list you carry, red at none; type or drop an item to add it, right-click a row to remove it.
local ns = _G.NaowhForever

local T = ns.THEME
local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style

local RT = ns.RaidTools
local S = RT.Settings
local RaidList = RT.RaidList

local WIDTH = 300
local HEADER, PAD, FOOTER, INSET = St.WINDOW_HEADER, St.WINDOW_PAD, St.WINDOW_FOOTER, St.CONTENT_INSET
local CARD_INSET = 6
local ROW_H, ICON, GAP = 24, 18, 6
local INPUT_H = St.SEARCH_H
local MAX_ROWS = 30
local LAST_BAG = 5
local QUESTION_ICON = 134400
local HOVER_ALPHA = 0.05
local GOOD, BAD = St.TIME_OK_RGB, St.RED_RGB
local EVENTS = { "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "BANKFRAME_OPENED" }
local TEXT_TITLE = "Raid List"
local TEXT_SUBTITLE = "The consumables you want for raid night."
local TEXT_ITEM = "Item %d"
local TEXT_EMPTY = "Nothing on the list. Type an item below or drop one here."
local TEXT_ROW_HELP = "Right-click to remove it from the list."
local TEXT_INPUT = "Item ID or name, then Enter"
local TEXT_NOT_FOUND = "Couldn't find an item \"%s\". Type its item ID, or carry one in your bags and type its name."
local TEXT_OFF = "Turn on the Raid List in Raid Tools first."

local window, rows, input, empty
local requested = {}

local function Name(entry)
    if entry.name then return entry.name end
    local name = C_Item.GetItemNameByID(entry.item)
    if name then return name end
    if not requested[entry.item] then
        requested[entry.item] = true
        C_Item.RequestLoadItemDataByID(entry.item)
    end
    return TEXT_ITEM:format(entry.item)
end

local function Refresh()
    if not (window and window:IsShown()) then return end
    local list = RaidList.Entries()
    for i = 1, MAX_ROWS do
        local row, entry = rows[i], list[i]
        row:SetShown(entry ~= nil)
        if entry then
            local have = RaidList.Count(entry)
            local colour = have > 0 and GOOD or BAD
            row.entry, row.index = entry, i
            row.icon:SetTexture(C_Item.GetItemIconByID(RaidList.Items(entry)[1]) or QUESTION_ICON)
            row.name:SetText(Name(entry))
            row.count:SetText(have)
            row.name:SetTextColor(colour.r, colour.g, colour.b)
            row.count:SetTextColor(colour.r, colour.g, colour.b)
        end
    end
    local shown = math.min(#list, MAX_ROWS)
    empty:SetShown(shown == 0)
    window:SetHeight(HEADER + PAD + math.max(shown, 1) * ROW_H + PAD + INPUT_H + PAD + FOOTER)
end

local function AddFromCursor()
    local kind, id = GetCursorInfo()
    if kind ~= "item" then return end
    ClearCursor()
    RaidList.Add(id)
end

local function FindItem(text)
    local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
    if id then return C_Item.DoesItemExistByID(id) and id end
    id = C_Item.GetItemInfoInstant(text)
    if id then return id end
    local wanted = text:lower()
    for bag = 0, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local found = C_Container.GetContainerItemID(bag, slot)
            local name = found and C_Item.GetItemNameByID(found)
            if name and name:lower() == wanted then return found end
        end
    end
end

local function AddTyped(box)
    local text = strtrim(box:GetText())
    box:SetText("")
    if text == "" then return end
    local id = FindItem(text)
    if id then RaidList.Add(id) else RT.Print(TEXT_NOT_FOUND:format(text)) end
end

local function RowEnter(row)
    row.hover:Show()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if row.entry.items then
        GameTooltip:SetText(Name(row.entry), T.fg.r, T.fg.g, T.fg.b)
    else
        GameTooltip:SetItemByID(row.entry.item)
    end
    GameTooltip:AddLine(TEXT_ROW_HELP, T.muted.r, T.muted.g, T.muted.b, true)
    GameTooltip:Show()
end

local function RowLeave(row)
    row.hover:Hide()
    GameTooltip:Hide()
end

local function RowClick(row)
    RaidList.Remove(row.index)
end

local function NewRow(i)
    local row = CreateFrame("Button", nil, window)
    row:SetPoint("TOPLEFT", INSET, -(HEADER + PAD + (i - 1) * ROW_H))
    row:SetPoint("RIGHT", -INSET, 0)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("RightButtonUp")
    row.hover = ns.Solid(row, "BACKGROUND", T.fg, HOVER_ALPHA)
    row.hover:SetAllPoints()
    row.hover:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT")
    row.icon:SetTexCoord(St.ICON_CROP, St.ICON_CROP_HIGH, St.ICON_CROP, St.ICON_CROP_HIGH)
    row.count = ns.Font(row, St.TEXT_SIZE)
    row.count:SetPoint("RIGHT")
    row.name = ns.Font(row, St.TEXT_SIZE)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -GAP, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnClick", RowClick)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    row:SetScript("OnReceiveDrag", AddFromCursor)
    return row
end

local function OnShow(self)
    wipe(requested)
    for _, event in ipairs(EVENTS) do self:RegisterEvent(event) end
    Refresh()
end

local function OnHide(self)
    self:UnregisterAllEvents()
end

local function Build()
    window = Parts.Window(WIDTH, HEADER + ROW_H + FOOTER, "raidListWindow")
    window.backdrop:Card(CARD_INSET, HEADER + CARD_INSET, CARD_INSET, FOOTER + CARD_INSET)
    Parts.TitleBar(window, TEXT_TITLE, TEXT_SUBTITLE, RT.LIST_PAGE)
    Parts.FooterBrand(window, RT.LIST_PAGE)
    window:SetScript("OnReceiveDrag", AddFromCursor)
    window:SetScript("OnMouseUp", AddFromCursor)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
    window:SetScript("OnEvent", Refresh)

    rows = {}
    for i = 1, MAX_ROWS do rows[i] = NewRow(i) end
    empty = ns.Font(window, St.SMALL_SIZE, nil, T.muted)
    empty:SetPoint("TOPLEFT", INSET, -(HEADER + PAD + GAP))
    empty:SetPoint("RIGHT", -INSET, 0)
    empty:SetJustifyH("LEFT")
    empty:SetText(TEXT_EMPTY)

    input = ns.NewEditBox(window)
    input:SetPoint("BOTTOMLEFT", INSET, FOOTER + PAD)
    input:SetPoint("BOTTOMRIGHT", -INSET, FOOTER + PAD)
    input:SetHeight(INPUT_H)
    local hint = ns.Font(input, St.SMALL_SIZE, nil, T.muted)
    hint:SetPoint("LEFT", GAP, 0)
    hint:SetText(TEXT_INPUT)
    input:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEnterPressed", AddTyped)
    input:SetScript("OnEscapePressed", input.ClearFocus)
end

function RaidList.Show()
    if not RaidList.On() then return RT.Print(TEXT_OFF) end
    if not window then Build() end
    window:SetScale(ns.UIScale())
    window:Show()
    window.backdrop:Paint(1)
    Refresh()
end

function ns.ToggleRaidList()
    if window and window:IsShown() then window:Hide() else RaidList.Show() end
end

local function OnSet(key)
    if window and (key == "enabled" or key == "raidList") and not RaidList.On() then window:Hide() end
end

RT.Listen("RaidListChanged", Refresh)
hooksecurefunc(S, "Set", OnSet)
