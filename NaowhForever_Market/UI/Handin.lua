-- Handin.lua: the Writs to Hand In panel: the writs you carry by zone with what each still needs and its quest's time left, your reputation with what they add, Open Next and Route.
local ns = _G.NaowhForever

local T = ns.THEME
local Market = ns.Market
local S = Market.Settings
local St = Market.Style
local Parts = ns.Shared.Parts
local Items = ns.Shared.Items
local Writs, Plan, Route = Market.Writs, Market.Plan, Market.Route

local SETTINGS_PAGE, SETTINGS_CARD = "The Market/Settings", "orders"
local PLACE = { "RIGHT", "RIGHT", -260, 0 }
local EVENTS = { "BAG_UPDATE_DELAYED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "UPDATE_FACTION",
    "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_REGEN_ENABLED" }
local REFRESH_DELAY = 0.2
local TICK = 1
local OPEN_BUTTON = "NaowhForeverOpenWrit"
local OPEN_W, ROUTE_W, BUTTON_H, BUTTON_GAP, GLOW_ALPHA, GAIN_ALPHA = 96, 70, 22, 6, 0.15, 0.35
local WARN_LEFT, DANGER_LEFT = 900, 300
local MINUTE, HOUR = 60, 3600
local TEXT_TITLE = ns.L("WRITS TO HAND IN")
local TEXT_NAME = "Writs to Hand In"
local TEXT_OPEN = ns.L("Open Next")
local TEXT_OPEN_TIP = ns.L("Opens the next writ in your bags, which takes its quest.")
local TEXT_ROUTE = ns.L("Route")
local TEXT_REP = "%s  %d / %d  +%d"
local TEXT_REP_FULL = "%s  +%d"
local TEXT_RANK_UP = "%s  -> %s"
local TEXT_OPEN_IT = ns.L("open the writ")
local TEXT_GOODS = { bags = ns.L("ready"), bank = ns.L("goods in the bank"), mail = ns.L("goods in the mailbox"),
    none = ns.L("no goods") }
local TEXT_SUB = "%s, %s: %s"
local TEXT_TIMED = "%s  %s"
local TEXT_HOURS, TEXT_MINUTES = "%d:%02d:%02d", "%d:%02d"
local TEXT_SETTINGS = ns.L("Crates & Writs settings")
local TEXT_SETTINGS_HINT = ns.L("Opens the Writs to Hand In panel's settings.")
local TEXT_TITLE_HINT = ns.L("Click to open the Writs page.")

local panel, events, ticker, openButton, routeButton, queued, dismissed, pending
local held, entries = {}, {}

local Panel = {}
Market.HandinPanel = Panel

local function On()
    return Market.Orders.On() and S.Get("writPanel") == true
end

local function LoadPosition()
    local pos = S.Get("writPanelPos")
    if type(pos) == "table" then return pos.point, pos.relPoint, pos.x, pos.y end
end

local function SavePosition(point, relPoint, x, y)
    S.Set("writPanelPos", { point = point, relPoint = relPoint, x = x, y = y })
end

local function Mover(frame, onMoved)
    return ns.UI.AttachMover(frame, TEXT_NAME, onMoved, SETTINGS_PAGE, SETTINGS_PAGE .. ":" .. SETTINGS_CARD)
end

local function Close()
    dismissed = #held
    if InCombatLockdown() then
        pending = true
    else
        panel:Hide()
    end
end

local function OpenPage()
    Market.Window.Open("writs")
end

local function RouteClicked()
    local plan = { kind = "writs", orders = {} }
    for i, writ in ipairs(held) do plan.orders[i] = { who = Plan.Customer(writ) } end
    Route.Start(plan)
end

local function Clock(seconds)
    seconds = math.floor(seconds)
    if seconds >= HOUR then
        return TEXT_HOURS:format(seconds / HOUR, seconds % HOUR / MINUTE, seconds % MINUTE)
    end
    return TEXT_MINUTES:format(seconds / MINUTE, seconds % MINUTE)
end

local function Spot(writ)
    local who = Plan.Customer(writ)
    return who and Market.ORDER_NPCS[who]
end

local function Waypoint(entry)
    local spot = Spot(entry.writ)
    if spot then ns.PlaceWaypoint(spot[4], spot[1], spot[2], spot[3]) end
end

local function Tip(row)
    GameTooltip:SetItemByID(row.entry.writ)
end

local function Fill(i, writ)
    local entry = entries[i] or {}
    entries[i] = entry
    local taken, goods = Writs.State(writ)
    local spot = Spot(writ)
    local state = TEXT_GOODS[goods]
    if goods == "bags" and not taken then state = TEXT_OPEN_IT end
    entry.writ, entry.text = writ, Items.Name(writ) or ""
    entry.sub = spot and TEXT_SUB:format(spot[4], Writs.MapName(spot[1]), state) or state
    local left = Writs.TimeLeft(writ)
    if left then entry.sub = TEXT_TIMED:format(entry.sub, Clock(left)) end
    entry.color = (left and left < DANGER_LEFT or goods == "none") and St.RED_RGB
        or (left and left < WARN_LEFT or goods == "bank" or goods == "mail") and St.WARN_RGB or nil
    entry.waypoint = spot and Waypoint or nil
    entry.tip = Tip
    return left ~= nil
end

local function PaintRep()
    local bar, data, gain = panel.bar, Writs.Standing(), Writs.Rep(held)
    bar:SetShown(data ~= nil)
    if not data then return end
    local rank = _G["FACTION_STANDING_LABEL" .. data.reaction] or ""
    local span = data.nextReactionThreshold - data.currentReactionThreshold
    local into = data.currentStanding - data.currentReactionThreshold
    local width = bar:GetWidth()
    bar:SetMinMaxValues(0, math.max(span, 1))
    bar:SetValue(span > 0 and into or 1)
    bar:SetStatusBarColor(T.accent.r, T.accent.g, T.accent.b)
    bar.gain:SetWidth(math.max(1, span > 0 and width * math.min(1, (into + gain) / span) or width))
    bar.gain:SetShown(gain > 0)
    local text = span > 0 and TEXT_REP:format(rank, into, span, gain) or TEXT_REP_FULL:format(rank, gain)
    local after = Writs.RankAfter(data, gain)
    if after > data.reaction then text = TEXT_RANK_UP:format(text, _G["FACTION_STANDING_LABEL" .. after] or "") end
    bar.text:SetText(text)
end

local function PaintOpen()
    if InCombatLockdown() then return end
    local writ = Writs.NextToOpen(held)
    openButton.secure:SetAttribute("item", writ and ("item:" .. writ) or nil)
    St.Enable(openButton, writ ~= nil)
end

local function Render()
    local timed = false
    for i, writ in ipairs(held) do timed = Fill(i, writ) or timed end
    for i = #held + 1, #entries do entries[i] = nil end
    PaintRep()
    PaintOpen()
    local height = panel:SetRows(entries)
    if not InCombatLockdown() then panel:Fit(height) end
    return timed
end

local function StopTicker()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function OpenButton()
    local look = ns.Button(panel, TEXT_OPEN, OPEN_W, BUTTON_H)
    look:SetPoint("BOTTOMLEFT", St.PANEL_PAD, St.PANEL_PAD)
    local secure = CreateFrame("Button", OPEN_BUTTON, look, "SecureActionButtonTemplate")
    secure:SetAllPoints()
    secure:RegisterForClicks("AnyUp", "AnyDown")
    secure:SetAttribute("type", "item")
    local glow = secure:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 1, 1, GLOW_ALPHA)
    ns.Tooltip(secure, TEXT_OPEN, TEXT_OPEN_TIP)
    look.secure = secure
    return look
end

local function Build()
    panel = Parts.TrackerPanel(TEXT_TITLE, {
        onTitle = OpenPage, titleTip = TEXT_NAME, titleHint = TEXT_TITLE_HINT,
        onClose = Close,
        bar = true,
        settings = { page = SETTINGS_PAGE, card = SETTINGS_CARD, tip = TEXT_SETTINGS, hint = TEXT_SETTINGS_HINT },
        locked = InCombatLockdown,
        load = LoadPosition, save = SavePosition, place = PLACE,
        mover = Mover,
    })
    panel.bar.gain = ns.Solid(panel.bar, "BORDER", T.accent, GAIN_ALPHA)
    panel.bar.gain:SetPoint("TOPLEFT")
    panel.bar.gain:SetPoint("BOTTOMLEFT")
    openButton = OpenButton()
    routeButton = ns.Button(panel, TEXT_ROUTE, ROUTE_W, BUTTON_H, RouteClicked)
    routeButton:SetPoint("LEFT", openButton, "RIGHT", BUTTON_GAP, 0)
    panel:Place()
    panel:Paint()
    panel:Hide()
end

local function Tick()
    if not (panel and panel:IsShown() and Render()) then StopTicker() end
end

local function Refresh()
    if InCombatLockdown() then
        pending = true
        if panel and panel:IsShown() then Render() end
        return
    end
    pending = false
    Writs.Held(held)
    if dismissed and #held > dismissed then dismissed = nil end
    if On() and #held > 0 and not panel then Build() end
    local show = On() and #held > 0 and not dismissed and not ns.AuctionHouseShown()
    if not show then
        if panel then
            if On() then PaintOpen() end
            panel:Hide()
        end
        return StopTicker()
    end
    local timed = Render()
    panel:Show()
    if timed and not ticker then ticker = C_Timer.NewTicker(TICK, Tick) end
end

local function Queued()
    queued = false
    Refresh()
end

local function OnEvent(_, event)
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    if queued then return end
    queued = true
    C_Timer.After(REFRESH_DELAY, Queued)
end

function Panel.Apply()
    if On() then
        if not events then
            events = CreateFrame("Frame")
            events:SetScript("OnEvent", OnEvent)
        end
        for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    elseif events then
        events:UnregisterAllEvents()
    end
    Refresh()
    if pending and events then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
end

local function ShowMover()
    if not On() or InCombatLockdown() then return end
    if not panel then Build() end
    Writs.Held(held)
    Render()
    panel.mover:Show()
    panel:Show()
end

local function HideMover()
    if not panel then return end
    panel.mover:Hide()
    Refresh()
end

S.OnChange(function(key)
    if key == "writPanel" then dismissed = nil end
    if key == "enabled" or key == "cratesWrits" or key == "writPanel" then Panel.Apply() end
end)
ns.OnApply(Panel.Apply)
hooksecurefunc(ns, "ShowUnlockMode", ShowMover)
hooksecurefunc(ns, "HideUnlockMode", HideMover)
