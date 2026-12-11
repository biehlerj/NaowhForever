-- Run with Lua 5.1 from the repository root: Raid Tools' Boss Bars. Off, they listen to nothing; on in a raid,
-- they hide the game's timeline and draw a bar per timeline event, its name and icon passed on untouched (they
-- can be secret), a bar moves to the emphasized bars under the threshold, a finished event's bar goes, the
-- fight's end clears them, and leaving the raid or turning them off gives the game its timeline back.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local function Widget(fields)
    local w = fields or {}
    w.shown = true
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(on) self.shown = on and true or false end
    function w:IsShown() return self.shown end
    function w:SetParent(parent) self.parent = parent end
    function w:SetText(text) self.text = text end
    function w:SetTexture(texture) self.texture = texture end
    function w:SetAlpha(alpha) self.alpha = alpha end
    function w:SetTimerDuration(timer) self.timer = timer end
    function w:CreateTexture() return Widget() end
    return setmetatable(w, { __index = function() return function() end end })
end

local timeline, view = {}, {}
local instance = "raid"
local frames = {}
local env = setmetatable({}, { __index = _G })
env.C_AddOns = { DoesAddOnExist = function() return false end, GetAddOnEnableState = function() return 0 end }
env.CreateFrame = function()
    local frame = Widget({ events = {} })
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetScript(name, fn) self[name] = fn end
    frames[#frames + 1] = frame
    return frame
end
env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
env.hooksecurefunc = function(t, key, hook)
    local original = t[key]
    t[key] = function(...)
        original(...)
        hook(...)
    end
end
env.GetInstanceInfo = function() return "Hyjal Summit", instance end
env.UIParent = Widget()
env.Enum = {
    EncounterTimelineEventState = { Active = 0, Paused = 1, Finished = 2, Canceled = 3 },
    EncounterTimelineViewType = { None = 0, Timeline = 1 },
    StatusBarInterpolation = { Immediate = 0 },
    StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
}
local SECRET_NAME, SECRET_ICON = {}, {}
env.C_EncounterTimeline = {
    GetEventList = function()
        local ids = {}
        for id in pairs(timeline) do ids[#ids + 1] = id end
        return ids
    end,
    GetEventState = function(id) return timeline[id] and (timeline[id].state or 0) end,
    GetEventTimeRemaining = function(id) return timeline[id] and timeline[id].left end,
    GetEventInfo = function(id) return { id = id, spellName = timeline[id].name, iconFileID = SECRET_ICON } end,
    GetEventTimer = function(id) return { id = id } end,
}
env.EncounterTimeline = {
    attributes = {},
    SetAttribute = function(self, key, value) self.attributes[key] = value end,
    GetAttribute = function(self, key) return self.attributes[key] end,
    UpdateSystemSettingViewType = function(self)
        view.type = self.attributes.overrideViewType or env.Enum.EncounterTimelineViewType.Timeline
    end,
}

local applied
local ns = { Print = function() end, THEME = { bg = { r = 0, g = 0, b = 0 } }, OnApply = function(fn) applied = fn end }
local saved = {}
ns.UI = { ModuleSettings = function(_, defaults)
    for k, v in pairs(defaults) do
        if saved[k] == nil then saved[k] = v end
    end
    return { Get = function(k) return saved[k] end, Set = function(k, v) saved[k] = v end }
end }
env.NaowhForever = ns
env._G = env
Load({ "Core/Features.lua", "NaowhForever_RaidTools/RaidTools.lua" }, env)
local RT = ns.RaidTools
local S = RT.Settings

local anchors = { BossBar = Widget(), BossEmph = Widget() }
local unlocked = false
RT.Display = {
    Anchor = function(kind) return anchors[kind] end,
    IsUnlocked = function() return unlocked end,
    KindShown = function() return true end,
    Remaining = function(left) return tostring(math.ceil(left)) end,
    NewBar = function()
        local f = Widget({ back = Widget(), fill = Widget(), name = Widget(), time = Widget() })
        function f:Style(style) self.stepY = style.barHeight + style.barSpacing end
        frames[#frames + 1] = f
        return f
    end,
}
local made = #frames
Load({ "NaowhForever_RaidTools/View/BossBars.lua" }, env)
local boot = frames[#frames]
boot.OnEvent(boot, "PLAYER_LOGIN")

local function Events()
    for i = made + 1, #frames do
        local frame = frames[i]
        if frame ~= boot and rawget(frame, "events") then return frame end
    end
end

local function Bars(kind)
    local names = {}
    for _, f in ipairs(frames) do
        if rawget(f, "parent") == anchors[kind] and f.shown and rawget(f, "name") then names[#names + 1] = f.name.text end
    end
    table.sort(names)
    return table.concat(names, ",")
end

local function Tick(events)
    events.OnUpdate(events, 1)
end

Check(saved.bossBars == false, "Boss Bars are off by default")
Check(Events() == nil and next(boot.events) == nil, "and, off, listen to no event and build nothing")
Check(env.EncounterTimeline.attributes.overrideViewType == nil, "and leave the game's timeline alone")

timeline[1] = { name = "Cleave", left = 40 }
timeline[2] = { name = "Bomb", left = 8 }
S.Set("bossBars", true)
local events = Events()
Check(events and events.events.ENCOUNTER_TIMELINE_EVENT_ADDED and events.events.ENCOUNTER_END,
    "turned on in a raid, they listen to the timeline and the fight's end")
Check(env.EncounterTimeline.attributes.overrideViewType == env.Enum.EncounterTimelineViewType.None
    and view.type == env.Enum.EncounterTimelineViewType.None, "and hide the game's own timeline")
Check(Bars("BossBar") == "Cleave", "an event far off is drawn on the boss bars")
Check(Bars("BossEmph") == "Bomb", "and one under 10 seconds on the emphasized bars")

timeline[3] = { name = SECRET_NAME, left = 30 }
events.OnEvent(events, "ENCOUNTER_TIMELINE_EVENT_ADDED")
local secret
for _, f in ipairs(frames) do
    if rawget(f, "name") and f.name.text == SECRET_NAME then secret = f end
end
Check(secret and secret.icon.texture == SECRET_ICON and secret.fill.timer.id == 3,
    "a new event gets a bar, its name, icon and timer handed over as the game gave them")

timeline[3] = nil
timeline[1].left = 9.5
Tick(events)
Check(Bars("BossEmph") == "Bomb,Cleave" and Bars("BossBar") == "", "a bar moves to the emphasized bars under the threshold")

S.Set("bossEmphAt", 5)
Tick(events)
Check(Bars("BossEmph") == "" and Bars("BossBar") == "Bomb,Cleave", "and the threshold is the player's")
S.Set("bossEmphAt", 10)

timeline[2].state = env.Enum.EncounterTimelineEventState.Finished
Tick(events)
Check(Bars("BossEmph") == "Cleave", "a finished event's bar goes")
timeline[1].state = env.Enum.EncounterTimelineEventState.Paused
Tick(events)
Check(Bars("BossEmph") == "Cleave", "a paused one stays")

timeline[2] = nil
events.OnEvent(events, "ENCOUNTER_END")
Check(Bars("BossBar") == "" and Bars("BossEmph") == "", "the fight's end clears every bar")

instance = "none"
events.OnEvent(events, "PLAYER_ENTERING_WORLD")
Check(not events.events.ENCOUNTER_TIMELINE_EVENT_ADDED and events.events.PLAYER_ENTERING_WORLD,
    "outside a raid they wait for the next one")
Check(env.EncounterTimeline.attributes.overrideViewType == nil and view.type == env.Enum.EncounterTimelineViewType.Timeline,
    "and give the game its timeline back")

instance = "raid"
events.OnEvent(events, "PLAYER_ENTERING_WORLD")
S.Set("bossBarsHideGame", false)
Check(env.EncounterTimeline.attributes.overrideViewType == nil, "with Hide the Game's Timeline off it stays")
S.Set("bossBars", false)
Check(next(events.events) == nil and rawget(events, "OnUpdate") == nil, "turned off, they listen to nothing again")

saved.bossBars = true
applied()
Check(events.events.ENCOUNTER_TIMELINE_EVENT_ADDED, "a profile with them on turns them on without a setting change")
saved.bossBars = false
applied()
Check(next(events.events) == nil, "and one with them off turns them off")

print(("test-raid-boss-bars: %d checks passed"):format(checks))
