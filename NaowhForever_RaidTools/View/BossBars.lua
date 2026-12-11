-- BossBars.lua: the game's boss timeline drawn as bars in raids, each bar moving to the emphasized bars in its last seconds, with the game's own timeline hidden while they show (RT.BossBars).
local ns = _G.NaowhForever

local GetEventState = C_EncounterTimeline.GetEventState
local GetEventTimeRemaining = C_EncounterTimeline.GetEventTimeRemaining

local T = ns.THEME
local RT = ns.RaidTools
local S = RT.Settings
local Display = RT.Display

local TICK = 0.1
local PAUSED_ALPHA = 0.5
local BACK_ALPHA = 0.9
local ICON_GAP, ICON_CROP = 2, 0.08
local PREFIX = { BossBar = "bossBar", BossEmph = "bossEmph" }
local LOOK = { "Width", "Height", "Spacing", "Font", "FontSize", "Outline", "Texture", "Color", "TextColor",
    "TextX", "TextY" }
local SAMPLES = {
    { kind = "BossBar", name = "Flame Wave", left = 24, fill = 0.55, icon = "Interface\\Icons\\Spell_Fire_FlameBolt" },
    { kind = "BossBar", name = "Shadow Bolt Volley", left = 37, fill = 0.75,
      icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
    { kind = "BossEmph", name = "Living Bomb", left = 6, fill = 0.2, icon = "Interface\\Icons\\Spell_Fire_SelfDestruct" },
}

local events
local bars, pool, samples = {}, {}, {}
local lists = { BossBar = {}, BossEmph = {} }
local styles = { BossBar = {}, BossEmph = {} }
local inRaid, testing, hidden = false, false, false
local sinceTick = 0

local BossBars = {}
RT.BossBars = BossBars

local function ReadStyles()
    for kind, style in pairs(styles) do
        for _, key in ipairs(LOOK) do style["bar" .. key] = S.Get(PREFIX[kind] .. key) end
    end
end

local function NewBar()
    local f = Display.NewBar(UIParent)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("RIGHT", f, "LEFT", -ICON_GAP, 0)
    f.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    return f
end

local function Style(f, kind)
    local style = styles[kind]
    local fill, ink, height = style.barColor, style.barTextColor, style.barHeight
    f:SetParent(Display.Anchor(kind))
    f:Style(style)
    f.icon:SetSize(height, height)
    f.back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, BACK_ALPHA)
    f.fill:SetStatusBarColor(fill.r, fill.g, fill.b)
    f.name:SetTextColor(ink.r, ink.g, ink.b)
    f.time:SetTextColor(ink.r, ink.g, ink.b)
    f.kind = kind
end

local function ByLeft(a, b)
    return a.left < b.left
end

local function Place(kind)
    local list, anchor = lists[kind], Display.Anchor(kind)
    local up = S.Get(PREFIX[kind] .. "Grow") == "up"
    table.sort(list, ByLeft)
    for i = 1, #list do
        local f = list[i]
        f:ClearAllPoints()
        if up then
            f:SetPoint("BOTTOM", anchor, "BOTTOM", 0, (i - 1) * f.stepY)
        else
            f:SetPoint("TOP", anchor, "TOP", 0, -(i - 1) * f.stepY)
        end
        f:Show()
    end
end

local function Release(id)
    local f = bars[id]
    bars[id] = nil
    f:Hide()
    f.fill:SetMinMaxValues(0, 0)
    pool[#pool + 1] = f
end

local function Clear()
    for id in pairs(bars) do Release(id) end
end

local function Ended(state)
    return state == nil or state == Enum.EncounterTimelineEventState.Finished
        or state == Enum.EncounterTimelineEventState.Canceled
end

local function Tick()
    local at = S.Get("bossEmphAt")
    wipe(lists.BossBar)
    wipe(lists.BossEmph)
    for id, f in pairs(bars) do
        local state = GetEventState(id)
        if Ended(state) then
            Release(id)
        else
            local left = GetEventTimeRemaining(id)
            local kind = left <= at and "BossEmph" or "BossBar"
            if f.kind ~= kind then Style(f, kind) end
            f.left = left
            f.time:SetText(Display.Remaining(left))
            f:SetAlpha(state == Enum.EncounterTimelineEventState.Paused and PAUSED_ALPHA or 1)
            lists[kind][#lists[kind] + 1] = f
        end
    end
    Place("BossBar")
    Place("BossEmph")
    return next(bars) ~= nil
end

local function OnUpdate(self, elapsed)
    sinceTick = sinceTick + elapsed
    if sinceTick < TICK then return end
    sinceTick = 0
    if not Tick() then self:SetScript("OnUpdate", nil) end
end

local function Start(id)
    local info = C_EncounterTimeline.GetEventInfo(id)
    local f = table.remove(pool) or NewBar()
    Style(f, "BossBar")
    f.name:SetText(info.spellName)
    f.icon:SetTexture(info.iconFileID)
    local timer = C_EncounterTimeline.GetEventTimer(id)
    if timer then
        f.fill:SetTimerDuration(timer, Enum.StatusBarInterpolation.Immediate,
            Enum.StatusBarTimerDirection.RemainingTime)
    end
    bars[id] = f
end

local function Sync()
    local ids = C_EncounterTimeline.GetEventList()
    for i = 1, #ids do
        local id = ids[i]
        if not bars[id] and not Ended(GetEventState(id)) then Start(id) end
    end
    if Tick() then events:SetScript("OnUpdate", OnUpdate) end
end

local function HideSamples()
    for i = 1, #samples do samples[i]:Hide() end
end

local function ShowSamples()
    ReadStyles()
    wipe(lists.BossBar)
    wipe(lists.BossEmph)
    for i, sample in ipairs(SAMPLES) do
        local f = samples[i] or NewBar()
        samples[i] = f
        Style(f, sample.kind)
        f.name:SetText(sample.name)
        f.icon:SetTexture(sample.icon)
        f.fill:SetMinMaxValues(0, 1)
        f.fill:SetValue(sample.fill)
        f.time:SetText(Display.Remaining(sample.left))
        f.left = sample.left
        f:SetShown(Display.KindShown(sample.kind))
        if f:IsShown() then lists[sample.kind][#lists[sample.kind] + 1] = f end
    end
    Place("BossBar")
    Place("BossEmph")
end

local function OnUnlocked(on)
    if on and S.Get("bossBars") then ShowSamples() else HideSamples() end
end

local function HideGame(on)
    if not EncounterTimeline or on == hidden then return end
    hidden = on
    EncounterTimeline:SetAttribute("overrideViewType", on and Enum.EncounterTimelineViewType.None or nil)
    EncounterTimeline:UpdateSystemSettingViewType()
end

local function Wanted()
    return RT.On() and S.Get("bossBars") == true
end

local function Apply()
    if not Wanted() then
        if events then
            events:UnregisterAllEvents()
            events:SetScript("OnUpdate", nil)
            Clear()
        end
        HideGame(false)
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_ENTERING_WORLD" then
                Apply()
            elseif event == "ENCOUNTER_END" then
                Clear()
            else
                Sync()
            end
        end)
    end
    ReadStyles()
    for _, f in pairs(bars) do Style(f, f.kind) end
    inRaid = RT.InRaidInstance()
    local active = inRaid or testing
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    if active then
        events:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
        events:RegisterEvent("ENCOUNTER_END")
    else
        events:UnregisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
        events:UnregisterEvent("ENCOUNTER_END")
    end
    HideGame(active and S.Get("bossBarsHideGame") == true)
    if active then
        Sync()
    else
        events:SetScript("OnUpdate", nil)
        Clear()
    end
end

local function EndTest()
    C_EncounterTimeline.CancelEditModeEvents()
    testing = false
    Apply()
end

function BossBars.Test()
    if testing or not Wanted() then return end
    testing = true
    Apply()
    C_Timer.After(C_EncounterTimeline.AddEditModeEvents(), EndTest)
end

local function OnSet(key)
    if key == "enabled" or key == "bossBars" or key == "bossBarsHideGame" then
        Apply()
    elseif key:find("^boss") then
        ReadStyles()
        for _, f in pairs(bars) do Style(f, f.kind) end
        if Display.IsUnlocked() then OnUnlocked(true) end
    end
end

hooksecurefunc(S, "Set", OnSet)
ns.OnApply(Apply)
RT.Listen("Unlocked", OnUnlocked)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Apply()
end)
