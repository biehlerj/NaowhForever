-- Run with Lua 5.1 from the repository root: Raid Tools' boss reminders. A reminder survives Export and
-- Import, pasted lines are added beside the ones already there, a boss with an encounter ID matches by
-- it, a boss without one matches by the name the fight starts under, the old addon being enabled
-- keeps the module off, the fight probe stays off until turned on, then logs a fight timed from its pull, and the
-- Raid List stays off until turned on, starts from a preset per character and opens once per raid or city.
-- Reminders set off by a boss cast count its casts once each and fire on the ones picked, emote reminders fire
-- on their words, and the leader's reminders sent to the raid arrive whole, only from a leader or assistant,
-- and again for a raider who asks. Shipped presets are added once, stay deleted once deleted, update only
-- an unchanged copy, and leave with the file. Every shipped line reads back as itself and names its boss. A long cast
-- reminder fires when a hostile boss or target is still casting at its length, and a blank emote on any emote.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local none = function() end

local function Fixture(standalone, extra, shared)
    local saved, account, frames = {}, shared or {}, {}
    local env = setmetatable({}, { __index = _G })
    env.C_AddOns = {
        DoesAddOnExist = function(name) return standalone and name == "ForeverRaidTools" end,
        GetAddOnEnableState = function() return standalone and 2 or 0 end,
    }
    env.CreateFrame = function()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:UnregisterAllEvents() self.events = {} end
        function frame:SetScript(_, fn) self.script = fn end
        frames[#frames + 1] = frame
        return frame
    end
    env.C_SpellBook = { IsSpellKnown = function() return false end }
    local ns = { Print = none, AccountSettings = function() return account end, OnApply = none,
        CharKey = function() return "Tester-Realm" end, UsesMana = function() return true end }
    ns.UI = { ModuleSettings = function(key, defaults)
        assert(key == "raidTools", "Raid Tools' settings are its own")
        for k, v in pairs(defaults) do
            if saved[k] == nil then saved[k] = v end
        end
        return { Get = function(k) return saved[k] end, Set = function(k, v) saved[k] = v end }
    end }
    env.hooksecurefunc = function(t, key, hook)
        local original = t[key]
        t[key] = function(...)
            original(...)
            hook(...)
        end
    end
    env.NaowhForever = ns
    env._G = env
    local files = { "Core/Features.lua", "NaowhForever_RaidTools/RaidTools.lua", "NaowhForever_RaidTools/Data/Raids.lua",
        "NaowhForever_RaidTools/Alerts.lua" }
    for _, file in ipairs(extra or {}) do files[#files + 1] = file end
    Load(files, env)
    return ns.RaidTools, env, frames
end

local ME = { name = "tester", role = "dps", range = "ranged", class = "MAGE" }

local function Named(raids, key)
    for _, raid in ipairs(raids) do
        if raid.key == key then return raid end
    end
end

-- Export and Import
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local alert = Alerts.New()
    alert.name, alert.boss, alert.type, alert.text = "Breath", "Onyxia", "Bar", "Dodge {skull}"
    alert.times, alert.lead, alert.spellID, alert.classes = { 18, 68 }, 5, 18435, { MAGE = true }
    Alerts.Add(alert)
    local text = Alerts.Export(Alerts.List())
    Check(text:find("^alert:"), "an exported reminder is one alert: line")
    local count, last = Alerts.Import(text .. "\nnot a reminder\n" .. text)
    Check(count == 2 and #Alerts.List() == 3, "pasted lines are added beside the ones already there; others are skipped")
    Check(last.name == "Breath" and last.boss == "Onyxia" and last.type == "Bar" and last.text == "Dodge {skull}"
        and last.lead == 5 and last.spellID == 18435 and last.classes.MAGE, "an imported reminder keeps its settings")
    Check(table.concat(last.times, ",") == "18,68", "and its times")
    Check(last.id ~= alert.id, "with an id of its own")
end

-- Matching a boss
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local onyxia = Named(RT.Raids, "OnyxiasLair").bosses[1]
    local barrow = Named(RT.Raids, "BarrowDeeps").bosses
    Check(onyxia.encounter == 1084, "Onyxia has her encounter ID")
    Check(barrow[3].encounter == 3489 and barrow[4].encounter == 3483, "the Barrow Deeps bosses have their encounter IDs")
    Check(#barrow[1].abilities > 0 and #barrow[4].abilities > 0 and #barrow[6].abilities == 0,
        "the Barrow Deeps bosses with logged pulls list their abilities")
    local function Add(boss, encounterID, time)
        local alert = Alerts.New()
        alert.boss, alert.encounterID, alert.times = boss, encounterID, { time }
        return Alerts.Add(alert)
    end
    Add(onyxia.name, 1084, 10)
    Add(barrow[4].name, 0, 20)
    Add(barrow[3].name, 0, 30)
    local off = Add(barrow[4].name, 0, 40)
    off.enabled = false
    local function Times(list)
        local out = {}
        for _, r in ipairs(list) do out[#out + 1] = r.time end
        table.sort(out)
        return table.concat(out, ",")
    end
    Check(Times(Alerts.For(1084, "Onyxia", ME)) == "10", "a boss with an encounter ID matches by it")
    Check(Times(Alerts.For(1084, "Someone Else", ME)) == "10", "whatever name the fight starts under")
    Check(Times(Alerts.For(9999, barrow[4].name, ME)) == "20", "a boss without one matches by name, and only its own")
    Check(Times(Alerts.For(0, nil, ME)) == "", "an encounter with no ID or name matches nothing")
    local healer = { name = "tester", role = "healer", range = "ranged", class = "PRIEST" }
    local mage = Add(onyxia.name, 1084, 50)
    mage.classes = { MAGE = true }
    Check(Times(Alerts.For(1084, "Onyxia", healer)) == "10", "a reminder for another class does not load")
end

-- A boss renamed in the raid data
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local saved = Alerts.New()
    saved.boss, saved.times = "Anara Chillwind", { 15 }
    table.insert(RT.Data().alerts, saved)
    Alerts.List()
    Check(saved.boss == "Priestess of the Eclipse", "a saved reminder moves to the boss's new name")
    Check(Alerts.Encounter(saved) == 3341, "and fights under its encounter")
    local _, imported = Alerts.Import("alert:Marks;boss:Elder Minderel;times:20;")
    Check(imported.boss == "The Restoration of Ala'ro", "so does one imported under the old name")
end

-- The old addon
do
    Check(Fixture(false).On(), "on by default")
    local RT = Fixture(true)
    Check(not RT.On() and RT.STANDALONE_ON, "with the old addon enabled, it stays off")
end

-- Phases from BigWigs' stages
do
    local stageFn
    local pending, shown = {}, {}
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Engine.lua" })
    local Alerts = RT.Alerts
    env.BigWigsLoader = { RegisterMessage = function(_, message, fn)
        assert(message == "BigWigs_SetStage")
        stageFn = fn
    end }
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn }
        function timer:Cancel() self.cancelled = true end
        pending[#pending + 1] = timer
        return timer
    end }
    env.GetInstanceInfo = function() return "Onyxia's Lair", "raid" end
    env.UnitClass = function() return "Mage", "MAGE" end
    env.UnitName = function() return "Tester" end
    env.UnitGroupRolesAssigned = function() return "DAMAGER" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return 64 end }
    RT.Display = { Show = function(r) shown[#shown + 1] = r end, Clear = none, Lock = none }
    local function Add(phases, time)
        local alert = Alerts.New()
        alert.boss, alert.encounterID, alert.phases, alert.times, alert.lead = "Onyxia", 1084, phases, { time }, 5
        return Alerts.Add(alert)
    end
    Add({ 1 }, 30)
    Add({ 2 }, 10)
    Add({ 2, 3 }, 20)
    local function Live()
        local delays = {}
        for _, timer in ipairs(pending) do
            if not timer.cancelled then delays[#delays + 1] = timer.delay end
        end
        table.sort(delays)
        return table.concat(delays, ",")
    end
    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    RT.Settings.Set("enabled", true)
    local events = frames[#frames]
    Check(stageFn, "with BigWigs loaded, it listens for stage changes")
    local onyxia = { IsEncounterID = function(_, id) return id == 1084 end }
    local other = { IsEncounterID = function() return false end }
    stageFn("BigWigs_SetStage", onyxia, 2)
    Check(#pending == 0, "a stage change outside a fight schedules nothing")
    events.script(events, "ENCOUNTER_START", 1084, "Onyxia")
    Check(Live() == "25", "the pull schedules phase 1 only")
    stageFn("BigWigs_SetStage", onyxia, 1)
    Check(Live() == "25", "the stage the fight is already in changes nothing")
    stageFn("BigWigs_SetStage", other, 2)
    Check(Live() == "25", "another boss's stage changes nothing")
    stageFn("BigWigs_SetStage", onyxia, 2)
    Check(Live() == "5,15,25", "stage 2 schedules phase 2 from its start, and phase 1 keeps running")
    stageFn("BigWigs_SetStage", onyxia, 1.5)
    Check(Live() == "25", "leaving it cancels phase 2's timers")
    stageFn("BigWigs_SetStage", onyxia, 3)
    Check(Live() == "15,25", "stage 3 schedules phase 3's")
    events.script(events, "ENCOUNTER_END", 1084, "Onyxia")
    stageFn("BigWigs_SetStage", onyxia, 2)
    Check(Live() == "", "the fight's end cancels everything, and a stage after it schedules nothing")

    for i = #pending, 1, -1 do pending[i] = nil end
    Check(RT.Engine.TestPull({ encounter = 1084, name = "Onyxia" }), "a test pull with reminders starts")
    Check(Live() == "25,36,46,67,73", "and plays each later phase after the one before it, then stops")
    RT.Engine.Stop()

    Check(table.concat(Alerts.Phases("2, 2, 1, x"), ",") == "1,2", "a phase typed twice counts once")
    local own = Alerts.New()
    own.ownTimes, own.phaseTimes = true, { [1] = { 30, 60 } }
    Alerts.SetPhases(own, { 1, 2 })
    Check(table.concat(own.phaseTimes[2], ",") == "30,60", "a phase added to a reminder with its own times takes phase 1's")
    Alerts.SetTimes(own, { 45 })
    Check(table.concat(own.phaseTimes[1], ",") == "45" and table.concat(own.phaseTimes[2], ",") == "30,60",
        "and editing the times changes the first phase's only")
end

-- The fight probe
do
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Probe.lua" })
    local now = 100
    env.GetTime = function() return now end
    env.date = os.date
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.GetInstanceInfo = function() return "Onyxia's Lair", "raid", 3, nil, nil, nil, nil, 249 end
    env.GetBuildInfo = function() return "1.16.1", "70800" end
    env.issecretvalue = function(v) return v == "secret" end
    env.issecrettable = function() return false end
    env.UnitExists = function(unit) return unit == "boss1" end
    env.UnitName = function(unit) return unit == "boss1" and "Onyxia" or "Someone" end
    env.UnitHealth = function() return 6500 end
    env.UnitHealthMax = function() return 10000 end
    env.C_Spell = { GetSpellName = function(id) return id == 18435 and "Flame Breath" or "?" end }
    local boot, events = frames[#frames], nil
    boot.script(boot, "PLAYER_LOGIN")
    local made = #frames
    local function Fire(...) events.script(events, ...) end
    Check(RT.Settings.Get("probe") == false and #frames == made, "the probe is off by default and listens to nothing")
    RT.Settings.Set("probe", true)
    events = frames[made + 1]
    Check(events.events.ENCOUNTER_START and not events.events.CHAT_MSG_MONSTER_YELL,
        "turned on, it waits for a pull")
    Fire("CHAT_MSG_MONSTER_YELL", "too early", "Onyxia")
    Fire("ENCOUNTER_START", 1084, "Onyxia", 9, 40)
    Check(events.events.CHAT_MSG_MONSTER_YELL, "and listens to the fight once it starts")
    now = 112.5
    Fire("CHAT_MSG_MONSTER_YELL", "Learn your place, mortals!", "Onyxia")
    Fire("UNIT_SPELLCAST_SUCCEEDED", "boss1", "guid", 18435)
    Fire("UNIT_SPELLCAST_SUCCEEDED", "raid3", "guid", 740)
    Fire("UNIT_SPELLCAST_START", "boss1", "guid", "secret")
    now = 160
    Fire("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 0)
    local lines = {}
    for line in (RT.Probe.Text() .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    Check(#lines == 6 and lines[1]:find("ENCOUNTER_START id=1084 name=Onyxia difficulty=9 size=40 zone=Onyxia's Lair "
        .. "instance=249 client=1.16.1.70800", 1, true), "a fight starts with its encounter ID, name and zone: " .. lines[1])
    Check(lines[2] == "+0.0 boss boss1 Onyxia 65%" and lines[3] == "+12.5 yell Onyxia Learn your place, mortals! boss1 65%",
        "the bosses at the pull, then each yell timed from it")
    Check(lines[4] == "+12.5 cast boss1 Onyxia 18435 Flame Breath 65%"
        and lines[5] == "+12.5 cast start boss1 Onyxia <secret> <secret> 65%",
        "boss casts with their spell, a hidden one marked, and no one else's")
    Check(lines[6] == "+60.0 ENCOUNTER_END 1084 Onyxia wipe" and not events.events.CHAT_MSG_MONSTER_YELL,
        "the end, and nothing more is heard")
    RT.Settings.Set("probe", false)
    Check(next(events.events) == nil, "turned off, it listens to nothing")
    RT.Probe.Clear()
    Check(RT.Probe.Text() == "", "and Clear empties the log")
end

do
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/RaidList.lua" })
    local List, S = RT.RaidList, RT.Settings
    local raid, shown = false, 0
    env.UnitClass = function() return "Mage", "MAGE" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return nil, nil, nil, nil, "DAMAGER" end }
    env.IsInRaid = function() return raid end
    local resting = false
    env.IsResting = function() return resting end
    List.Show = function() shown = shown + 1 end
    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    local made = #frames
    Check(S.Get("raidList") == false and #frames == made, "the Raid List is off by default and listens to nothing")
    S.Set("raidList", true)
    local events = frames[made + 1]
    Check(events.events.GROUP_ROSTER_UPDATE, "turned on, it waits to join a raid")
    raid = true
    events.script(events, "GROUP_ROSTER_UPDATE")
    events.script(events, "GROUP_ROSTER_UPDATE")
    Check(shown == 1, "and opens once on joining one")
    local entries = List.Entries()
    Check(entries[3].name == "Major Mana Potion" and entries[8].name == "Fire Power Elixir",
        "a fire mage's preset has mana potions and its school's elixir")
    local count = #entries
    List.Add(13457)
    Check(#List.Entries() == count, "an item already on the list is not added twice")
    List.Add(12345)
    Check(#List.Entries() == count + 1 and RT.Data().raidLists["Tester-Realm"].entries == List.Entries(),
        "a new one is, saved for this character")
    List.ResetToPreset()
    Check(#List.Entries() == count, "and Reset puts the preset back")
    S.Set("raidListOpen", "city")
    Check(events.events.PLAYER_UPDATE_RESTING and not events.events.GROUP_ROSTER_UPDATE,
        "in a city or town, it waits to start resting instead of for a raid")
    resting = true
    events.script(events, "PLAYER_UPDATE_RESTING")
    events.script(events, "PLAYER_ENTERING_WORLD")
    Check(shown == 2, "and opens once on arriving")
    resting = false
    events.script(events, "PLAYER_UPDATE_RESTING")
    resting = true
    events.script(events, "PLAYER_UPDATE_RESTING")
    Check(shown == 3, "and again on the next arrival")
    S.Set("raidListOpen", "time")
    Check(S.Get("raidListOpen") == "raid" and events.events.GROUP_ROSTER_UPDATE and shown == 3,
        "a saved day-and-time choice goes back to joining a raid")
    S.Set("raidList", false)
    Check(next(events.events) == nil, "turned off, it listens to nothing")
end

-- Boss casts and emotes
do
    local pending, shown = {}, {}
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Engine.lua" })
    local Alerts = RT.Alerts
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.issecretvalue = function(v) return v == "secret" end
    env.C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn }
        function timer:Cancel() self.cancelled = true end
        pending[#pending + 1] = timer
        return timer
    end }
    env.GetInstanceInfo = function() return "Onyxia's Lair", "raid" end
    env.UnitClass = function() return "Mage", "MAGE" end
    env.UnitName = function() return "Tester" end
    env.UnitGroupRolesAssigned = function() return "DAMAGER" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return 64 end }
    RT.Display = { Show = function(r) shown[#shown + 1] = r end, Clear = none, Lock = none }

    local alert = Alerts.New()
    alert.boss, alert.encounterID, alert.trigger, alert.castID, alert.casts = "Onyxia", 1084, "cast", 18435, "2+"
    alert.text, alert.times, alert.lead, alert.auraSound, alert.emote = "Dodge", { 3 }, 4, "applied", "deep breath"
    local copy = Alerts.Parse(Alerts.Line(alert))
    Check(copy.trigger == "cast" and copy.castID == 18435 and copy.casts == "2+" and copy.auraSound == "applied"
        and copy.emote == "deep breath", "a cast reminder keeps its trigger, casts and debuff sound through Export")
    Check(Alerts.Parse("alert:Old;enc:1084;").trigger == "pull", "an older line is a pull reminder")
    Check(Alerts.CastMatches("", 5) and Alerts.CastMatches("1, 3", 3) and not Alerts.CastMatches("1,3", 2)
        and Alerts.CastMatches("2-4", 4) and not Alerts.CastMatches("2-4", 5) and Alerts.CastMatches("3+", 7)
        and Alerts.CastMatches("odd", 1) and not Alerts.CastMatches("even", 1), "which casts reads lists, ranges and odd or even")

    Alerts.Add(alert)
    local emote = Alerts.New()
    emote.boss, emote.encounterID, emote.trigger, emote.emote = "Onyxia", 1084, "emote", "Deep Breath"
    Alerts.Add(emote)
    local pulled = Alerts.New()
    pulled.boss, pulled.encounterID, pulled.times = "Onyxia", 1084, { 30 }
    Alerts.Add(pulled)
    Check(#Alerts.For(1084, "Onyxia", ME) == 1, "cast and emote reminders are not timed from the pull")

    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    local events = frames[#frames]
    local function Fire(...) events.script(events, ...) end
    Check(not events.events.UNIT_SPELLCAST_START, "boss casts are not listened to outside a fight")
    Fire("ENCOUNTER_START", 1084, "Onyxia")
    Check(events.events.UNIT_SPELLCAST_START and events.events.CHAT_MSG_RAID_BOSS_EMOTE,
        "a fight with cast and emote reminders listens for them")
    local function Delays()
        local out = {}
        for _, timer in ipairs(pending) do
            if not timer.cancelled then out[#out + 1] = timer.delay end
        end
        table.sort(out)
        return table.concat(out, ",")
    end
    Check(Delays() == "22", "only the pull reminder is timed at the pull")
    Fire("UNIT_SPELLCAST_START", "boss1", "cast-1", 18435)
    Fire("UNIT_SPELLCAST_SUCCEEDED", "boss1", "cast-1", 18435)
    Check(Delays() == "22", "the first cast, counted once, is not one picked")
    Fire("UNIT_SPELLCAST_START", "raid4", "cast-2", 18435)
    Fire("UNIT_SPELLCAST_START", "boss1", "secret", "secret")
    Check(Delays() == "22", "a player's cast and a hidden one count for nothing")
    Fire("UNIT_SPELLCAST_START", "boss1", "cast-3", 18435)
    Check(Delays() == "3,22", "the second cast fires it, its trigger time after the cast")
    Fire("CHAT_MSG_RAID_BOSS_EMOTE", "Onyxia takes in a DEEP BREATH...", "Onyxia")
    Check(#shown == 1 and shown[1].text == "New reminder", "an emote with the words fires at once")
    Fire("ENCOUNTER_END", 1084, "Onyxia")
    Check(Delays() == "" and not events.events.UNIT_SPELLCAST_START, "the fight's end cancels them and stops listening")
end

-- Long casts and any emote
do
    local pending, shown = {}, {}
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Engine.lua" })
    local Alerts = RT.Alerts
    local now = 100
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.issecretvalue = function(v) return v == "secret" end
    env.GetTime = function() return now end
    env.UnitCanAttack = function(_, unit) return unit ~= "focus" end
    local sameMob = true
    env.UnitIsUnit = function() return sameMob end
    env.C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn }
        function timer:Cancel() self.cancelled = true end
        pending[#pending + 1] = timer
        return timer
    end }
    env.GetInstanceInfo = function() return "Hyjal Summit", "raid" end
    env.UnitClass = function() return "Mage", "MAGE" end
    env.UnitName = function() return "Tester" end
    env.UnitGroupRolesAssigned = function() return "DAMAGER" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return 64 end }
    RT.Display = { Show = function(r, duration) shown[#shown + 1] = { r = r, duration = duration } end,
        Clear = none, Lock = none }

    local long = Alerts.New()
    long.boss, long.encounterID, long.trigger, long.castLen = "The Wild King", 3349, "long", 10
    long.times, long.lead, long.casts = { 7, 30 }, 5, "1"
    local copy = Alerts.Parse(Alerts.Line(long))
    Check(copy.trigger == "long" and copy.castLen == 10, "a long cast reminder keeps its cast length through Export")
    Alerts.Add(long)
    local yell = Alerts.New()
    yell.boss, yell.encounterID, yell.trigger, yell.casts, yell.times = "The Wild King", 3349, "emote", "2", { 4 }
    Alerts.Add(yell)

    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    local events = frames[#frames]
    local function Fire(...) events.script(events, ...) end
    local function Due(delay)
        for _, timer in ipairs(pending) do
            if not timer.cancelled and timer.delay == delay then timer.cancelled = true; timer.fn() return true end
        end
    end
    local function Waiting(delay)
        for _, timer in ipairs(pending) do
            if not timer.cancelled and timer.delay == delay then return true end
        end
    end
    Fire("ENCOUNTER_START", 3349, "The Wild King")
    Check(events.events.UNIT_SPELLCAST_START and events.events.UNIT_SPELLCAST_STOP, "a fight with long cast reminders watches casts start and stop")
    Fire("UNIT_SPELLCAST_START", "target", "secret", "secret")
    now = 100.1
    Fire("UNIT_SPELLCAST_START", "boss1", "secret", "secret")
    Fire("UNIT_SPELLCAST_STOP", "target", "secret", "secret")
    Due(10)
    Check(not Waiting(20), "a cast that stops before its length does not count")
    now = 130
    Fire("UNIT_SPELLCAST_START", "focus", "secret", "secret")
    Check(not Waiting(10), "a friendly unit's cast is not watched")
    Fire("UNIT_SPELLCAST_START", "target", "secret", "secret")
    Check(Due(10), "a hostile target's cast is checked at the length")
    Check(#shown == 1 and shown[1].duration == 2, "a reminder already due comes up at once for the time it has left")
    Check(Waiting(20), "the rest are timed from the cast's start, whatever the spell")
    now = 160
    Fire("UNIT_SPELLCAST_START", "boss1", "secret", "secret")
    Due(10)
    Check(Waiting(20), "a cast that is not one picked leaves the last one's reminders alone")
    long.casts = ""
    local before = #shown
    now = 170
    Fire("UNIT_SPELLCAST_START", "target", "secret", "secret")
    now = 170.1
    Fire("UNIT_SPELLCAST_START", "boss1", "secret", "secret")
    Fire("PLAYER_TARGET_CHANGED")
    Fire("UNIT_SPELLCAST_STOP", "boss1", "secret", "secret")
    Due(10)
    Check(#shown == before, "a cast seen on two units ends when either stops, even after a target change")
    now = 180
    sameMob = false
    Fire("UNIT_SPELLCAST_START", "boss1", "secret", "secret")
    now = 180.1
    Fire("UNIT_SPELLCAST_CHANNEL_START", "boss2", "secret", "secret")
    Fire("UNIT_SPELLCAST_SUCCEEDED", "boss2", "secret", "secret")
    Fire("UNIT_SPELLCAST_STOP", "boss1", "secret", "secret")
    sameMob = true
    Due(10)
    Due(10)
    Check(#shown == before + 1, "another boss's cast at the same moment counts, and a channel outlasts its succeeded event")

    Fire("CHAT_MSG_MONSTER_YELL", "secret", "secret")
    Check(not Waiting(4), "the first emote is not one picked")
    Fire("CHAT_MSG_MONSTER_YELL", "secret", "secret")
    Check(Waiting(4), "a blank emote text fires on any emote, even a hidden one")
    Fire("ENCOUNTER_END", 3349, "The Wild King")
    Check(not Waiting(20) and not events.events.UNIT_SPELLCAST_STOP, "the fight's end cancels them and stops listening")
end

-- Shipped presets
do
    local function Seeded(presets, account)
        local RT = Fixture(false, nil, account)
        RT.Presets = presets
        return RT.Alerts, RT
    end
    local function Mine(Alerts, key)
        for _, alert in ipairs(Alerts.List()) do
            if alert.preset == key then return alert end
        end
    end

    local robin = {}
    local Alerts = Seeded(nil, robin)
    local made = Alerts.New()
    made.name, made.boss, made.times = "Breath", "Onyxia", { 18, 68 }
    Alerts.Add(made)
    local v1 = Alerts.Export(Alerts.List())
    local key = made.preset
    Check(key and v1:find("pre:" .. key, 1, true), "an export gives each reminder a preset key")
    Check(Alerts.Export(Alerts.List()) == v1, "and keeps it the next time")
    Alerts = Seeded(v1, robin)
    Check(#Alerts.List() == 1, "the account it came from does not get it twice")

    local player = {}
    Alerts = Seeded(v1, player)
    Check(#Alerts.List() == 1 and Mine(Alerts, key).name == "Breath", "a player gets the preset")
    Alerts = Seeded(v1, player)
    Check(#Alerts.List() == 1, "only once")

    Mine(Alerts, key).enabled = false
    local v2 = v1:gsub("times:18,68", "times:20,70")
    Alerts = Seeded(v2, player)
    local copy = Mine(Alerts, key)
    Check(table.concat(copy.times, ",") == "20,70", "a new version updates a copy the player left as it was")
    Check(copy.enabled == false, "and keeps it turned off")

    copy.text = "My words"
    local v3 = v1:gsub("times:18,68", "times:30")
    Alerts = Seeded(v3, player)
    copy = Mine(Alerts, key)
    Check(copy.text == "My words" and table.concat(copy.times, ",") == "20,70", "a changed copy is left alone")

    Alerts.Remove(copy)
    Alerts = Seeded(v3, player)
    Check(Mine(Alerts, key) == nil, "a deleted preset stays deleted")
    Check(Alerts.RestorePresets() == 1 and Mine(Alerts, key) and Alerts.RestorePresets() == 0,
        "until it is put back, once")

    local cleared
    Alerts, cleared = Seeded("", player)
    Check(Mine(Alerts, key) == nil and next(cleared.Data().presets) == nil, "an unchanged preset leaves with the file")
    local kept = {}
    Alerts = Seeded(v1, kept)
    Mine(Alerts, key).text = "Mine now"
    Alerts = Seeded("", kept)
    Check(Mine(Alerts, key) ~= nil, "a changed one stays")

    local maker = {}
    local B = Seeded(nil, maker)
    local function Make(name, spell)
        local alert = B.New()
        alert.name, alert.boss, alert.encounterID, alert.spellID, alert.times = name, "Onyxia", 1084, spell, { 300 }
        return B.Add(alert)
    end
    local berserk = Make("Berserk", 26662)
    local w1 = B.Export(B.List())
    local call, other = Make("Berserk in 30", 26662), Make("Deep Breath", 17086)
    local w2 = B.Export(B.List())
    local function Upgrade(change)
        local account = {}
        local A = Seeded(w1, account)
        change(A, Mine(A, berserk.preset))
        return Seeded(w2, account)
    end
    B = Upgrade(function() end)
    Check(Mine(B, call.preset).enabled and Mine(B, other.preset).enabled,
        "a new preset arrives on beside one the player kept")
    B = Upgrade(function(_, mine) mine.enabled = false end)
    Check(not Mine(B, call.preset).enabled, "and off when the player turned off that ability on that boss")
    Check(Mine(B, other.preset).enabled, "another ability's new preset still arrives on")
    B = Upgrade(function(A, mine) A.Remove(mine) end)
    Check(not Mine(B, call.preset).enabled and Mine(B, other.preset).enabled,
        "a deleted one counts as turned off")

    local _, imported = Alerts.Import(v1)
    Check(imported.preset == nil, "an imported reminder is the player's own, not a preset")
    Check(Alerts.Duplicate(Mine(Alerts, key)).preset == nil, "and so is a copy")
end

-- The presets in test builds (Tools/raid-presets), checked as they would ship
do
    local RT = Fixture(false, { "Tools/raid-presets/Presets.lua" })
    local Alerts = RT.Alerts
    local bosses = {}
    for _, raid in ipairs(RT.Raids) do
        for _, boss in ipairs(raid.bosses) do bosses[boss.name] = boss end
    end
    local keys, count = {}, 0
    for line in (RT.Presets .. "\n"):gmatch("(.-)\r?\n") do
        local alert = Alerts.Parse(line)
        if alert then
            count = count + 1
            Check(Alerts.Line(alert) == line, "a shipped line reads back as itself: " .. alert.name)
            Check(alert.preset and not keys[alert.preset], "each shipped line has a key of its own: " .. alert.name)
            keys[alert.preset] = true
            local boss = bosses[alert.boss]
            Check(boss and boss.encounter == alert.encounterID, "a shipped line names its boss and encounter: " .. alert.name)
            Check(alert.spellID and (#alert.times > 0) ~= (alert.auraSound ~= ""),
                "a shipped line is a timer or a debuff sound: " .. alert.name)
        end
    end
    Check(count > 0, "presets ship")
    Check(#Alerts.List() == count, "every shipped preset is seeded")
    local reminders = RT.Alerts.For(3337, "Bandalar", ME)
    Check(#reminders > 0 and reminders[1].display == "Bar", "a Hyjal pull schedules the shipped bars")
end

print(("test-raid-tools: %d checks passed"):format(checks))
