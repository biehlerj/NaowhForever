-- Engine.lua: fires a boss's reminders from BigWigs and DBM: on an ability's message, or when its bar has a set number of seconds left; cancels them when the bar stops or pauses, or the fight ends.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }
local MIN_SHOW = 1
local EARLY = 5

local fightID
local bars, messages
local counts, fired, waiting, early = {}, {}, {}, {}
local events

local Engine = {}
RT.Engine = Engine

function Engine.Me()
    local _, classFile = UnitClass("player")
    local role = UnitGroupRolesAssigned("player")
    local spec = C_SpecializationInfo.GetSpecialization()
    local specID = spec and C_SpecializationInfo.GetSpecializationInfo(spec)
    local range = "melee"
    if role == "HEALER" or RANGED_CLASS[classFile] or (role ~= "TANK" and RANGED_SPEC[classFile] == spec) then
        range = "ranged"
    end
    return {
        name = UnitName("player"):lower(),
        role = role and role ~= "NONE" and role:lower() or nil,
        range = range,
        specID = specID and tostring(specID) or nil,
        class = classFile,
    }
end

local function Cancel(list)
    for i = 1, #list do list[i]:Cancel() end
    wipe(list)
end

local function Count(key)
    counts[key] = (counts[key] or 0) + 1
    return counts[key]
end

local function Fire(alert, delay, timers)
    local reminder = RT.Alerts.Reminder(alert)
    local duration = math.max(MIN_SHOW, alert.lead + math.min(delay, 0))
    if delay <= 0 then
        RT.Display.Show(reminder, duration)
        return
    end
    timers[#timers + 1] = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, duration) end)
end

-- A restarted bar replaces what its reminder still has waiting; stopping or pausing the bar takes that with it.
local function StartBar(bar)
    if bar.module and fightID ~= 0 and not bar.module:IsEncounterID(fightID) then return end
    local elapsed = GetTime() - bar.at
    local n = Count("bar:" .. bar.count)
    for _, key in ipairs(bar.keys) do
        for _, alert in ipairs(bars[key] or {}) do
            if RT.Alerts.CastMatches(alert.casts, n) then
                if fired[alert] then Cancel(fired[alert]) end
                local timers = {}
                fired[alert] = timers
                waiting[bar.stop] = waiting[bar.stop] or {}
                table.insert(waiting[bar.stop], timers)
                local wait = alert.barLeft and math.max(bar.length - alert.barLeft, 0) or 0
                Fire(alert, wait - elapsed, timers)
            end
        end
    end
end

-- Boss mods can start a fight's first bars before this addon sees ENCOUNTER_START (the same event, or an engage
-- from a yell or combat), so bars wait a frame, and ones from before the fight are kept a few seconds for its start.
local function OnModBar(keys, count, stop, length, module)
    local bar = { keys = keys, count = count, stop = stop, length = length, module = module, at = GetTime() }
    C_Timer.After(0, function()
        if bars then return StartBar(bar) end
        while early[1] and bar.at - early[1].at > EARLY do table.remove(early, 1) end
        early[#early + 1] = bar
    end)
end

local function ReplayEarly()
    if not early[1] then return end
    local now = GetTime()
    for _, bar in ipairs(early) do
        if now - bar.at <= EARLY then StartBar(bar) end
    end
    wipe(early)
end

local function OnModBarStop(stop)
    C_Timer.After(0, function()
        for _, timers in ipairs(waiting[stop] or {}) do Cancel(timers) end
        waiting[stop] = nil
    end)
end

local function OnModMessage(key, module)
    C_Timer.After(0, function()
        if not messages then return end
        if module and fightID ~= 0 and not module:IsEncounterID(fightID) then return end
        key = key:lower()
        local list = messages[key]
        if not list then return end
        local n = Count("message:" .. key)
        for _, alert in ipairs(list) do
            if RT.Alerts.CastMatches(alert.casts, n) then Fire(alert, 0) end
        end
    end)
end

local function Readable(value)
    return value ~= nil and not issecretvalue(value)
end

-- BigWigs_Timer comes for every bar, shown in BigWigs or not. A BigWigs bar counts by its key (its text carries the
-- cast count), a DBM bar by its timer ID, so a spell's cast and cooldown timers count apart.
local function OnBigWigsTimer(_, module, key, length, _, text)
    if not (Readable(key) and Readable(length)) then return end
    key = tostring(key):lower()
    OnModBar({ key }, "bw:" .. key, "bw:" .. (Readable(text) and text or key), length, module)
end

local function OnBigWigsStop(_, _, text)
    if Readable(text) then OnModBarStop("bw:" .. text) end
end

local function OnBigWigsStopAll()
    C_Timer.After(0, function()
        for _, list in pairs(waiting) do
            for _, timers in ipairs(list) do Cancel(timers) end
        end
        wipe(waiting)
    end)
end

local function OnBigWigsMessage(_, module, key)
    if Readable(key) then OnModMessage(tostring(key), module) end
end

local function OnDBMTimer(_, id, _, length, _, _, spellID)
    if not (Readable(id) and Readable(length)) then return end
    local keys = { tostring(id):lower() }
    if Readable(spellID) then keys[2] = tostring(spellID) end
    OnModBar(keys, "dbm:" .. id, "dbm:" .. id, length)
end

local function OnDBMStop(_, id)
    if Readable(id) then OnModBarStop("dbm:" .. id) end
end

local function OnDBMAnnounce(_, _, _, _, spellID)
    if Readable(spellID) then OnModMessage(tostring(spellID)) end
end

function Engine.Stop()
    for _, timers in pairs(fired) do Cancel(timers) end
    bars, messages = nil, nil
    wipe(counts)
    wipe(fired)
    wipe(waiting)
    RT.Display.Clear()
end

local function OnEvent(_, event, ...)
    if event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...
        RT.Display.Lock(true)
        Engine.Stop()
        if RT.InRaidInstance() then
            fightID = encounterID
            bars, messages = RT.Alerts.Watches(encounterID, encounterName, Engine.Me())
            ReplayEarly()
        end
    elseif event == "ENCOUNTER_END" then
        Engine.Stop()
    end
end

local function Apply()
    if not RT.On() then
        if events then
            events:UnregisterAllEvents()
            Engine.Stop()
        end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end

local function OnSet(key)
    if key == "enabled" then Apply() end
end

hooksecurefunc(S, "Set", OnSet)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function()
    if BigWigsLoader then
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_Timer", OnBigWigsTimer)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_StopBar", OnBigWigsStop)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_PauseBar", OnBigWigsStop)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_StopBars", OnBigWigsStopAll)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_Message", OnBigWigsMessage)
    end
    if DBM then
        DBM:RegisterCallback("DBM_TimerBegin", OnDBMTimer)
        DBM:RegisterCallback("DBM_TimerStop", OnDBMStop)
        DBM:RegisterCallback("DBM_Announce", OnDBMAnnounce)
    end
    Apply()
end)
