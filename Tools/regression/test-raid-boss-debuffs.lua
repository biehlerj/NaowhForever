-- Run with Lua 5.1 from the repository root: Raid Tools' boss debuff icons. Off, nothing is built or
-- listened to. On, nothing shows outside a raid instance; in one, the game's aura container shows the
-- player's boss debuffs. The tank row loads only for a tank, and puts the other tanks beside them, taken
-- from the raid's members with the tank role or the Main Tank assignment. Nothing is laid out in combat
-- or while auras are secret, and Size and Move shows a preview that goes when it ends.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local none = function() end

local function Frame(kind)
    local f = { kind = kind, shown = true, events = {}, groups = {} }
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(on) self.shown = on and true or false end
    function f:SetScript(k, fn) self[k] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetEnabled(on) self.enabled = on end
    function f:SetUnit(unit) self.unit = unit end
    function f:SetText(text) self.text = text end
    function f:CreateTexture() return Frame("Texture") end
    function f:CreateFontString() return Frame("FontString") end
    function f:AddAuraGroup(key, filter, opts)
        self.groups[key] = { filter = filter, candidates = opts.candidateFilters }
        local button = Frame("AuraButton")
        opts.initializeFrame(button)
        self.button = button
    end
    function f:SetAuraGroupMaxFrameCount(key, max) self.groups[key].max = max end
    return setmetatable(f, { __index = function(_, key)
        if type(key) == "string" and key:find("^%u") then return none end
    end })
end

local function Fixture(values, instance)
    local saved, frames = {}, {}
    local env = setmetatable({}, { __index = _G })
    env.CreateFrame = function(kind, _, parent)
        local f = Frame(kind)
        f.parent = parent
        frames[#frames + 1] = f
        return f
    end
    env.Containers = function()
        local list = {}
        for _, f in ipairs(frames) do
            if f.kind == "AuraContainer" then list[#list + 1] = f end
        end
        return list
    end
    env.Fire = function(event, ...)
        for _, f in ipairs(frames) do
            if f.events[event] and f.OnEvent then f.OnEvent(f, event, ...) end
        end
    end
    env.Listening = function()
        for _, f in ipairs(frames) do
            if next(f.events) and not f.events.PLAYER_LOGIN then return true end
        end
        return false
    end
    env.C_AddOns = { DoesAddOnExist = function() return false end, GetAddOnEnableState = function() return 0 end }
    env.hooksecurefunc = function(t, key, fn)
        local orig = t[key]
        t[key] = function(...) orig(...); fn(...) end
    end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.issecretvalue = function(v) return v == "secret" end
    env.combat, env.secret, env.instance = false, false, instance or "raid"
    env.InCombatLockdown = function() return env.combat end
    env.C_Secrets = { ShouldAurasBeSecret = function() return env.secret end }
    env.GetInstanceInfo = function() return "Raid", env.instance end
    env.roster = { { unit = "raid1", role = "TANK", me = true }, { unit = "raid2", role = "HEALER" },
        { unit = "raid3", role = "TANK" }, { unit = "raid4", role = "DAMAGER", mainTank = true },
        { unit = "raid5", role = "TANK" } }
    local function Member(unit)
        if unit == "player" then return env.roster[1] end
        for _, m in ipairs(env.roster) do
            if m.unit == unit then return m end
        end
    end
    env.IsInRaid = function() return true end
    env.GetNumGroupMembers = function() return #env.roster end
    env.UnitIsUnit = function(a, b) return a == b or (b == "player" and Member(a) == env.roster[1]) end
    env.UnitGroupRolesAssigned = function(unit) return Member(unit).role end
    env.GetPartyAssignment = function(kind, unit) return kind == "MAINTANK" and Member(unit).mainTank or false end
    env.UnitName = function(unit) return unit end
    env.UIParent = Frame("Frame")
    env.AnchorUtil = { FlowLayoutAxis = { Horizontal = 1, Vertical = 2 },
        FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
    local applies = {}
    local ns = { Print = none, AccountSettings = function() return {} end, L = function(s) return s end,
        Border = none }
    function ns.OnApply(fn) applies[#applies + 1] = fn end
    ns.Shared = { Parts = { HudFont = none } }
    ns.UI = { ModuleSettings = function(key, defaults)
        assert(key == "raidTools", "the icons' settings are Raid Tools' own")
        for k, v in pairs(defaults) do
            if saved[k] == nil then saved[k] = v end
        end
        for k, v in pairs(values) do saved[k] = v end
        return { Get = function(k) return saved[k] end, Set = function(k, v) saved[k] = v end }
    end }
    env.NaowhForever = ns
    env._G = env
    Load({ "Core/Features.lua", "NaowhForever_RaidTools/RaidTools.lua" }, env)
    local RT = ns.RaidTools
    env.hidden = {}
    env.movers = {}
    RT.Display = { KindShown = function(kind) return not env.hidden[kind] end,
        AddMover = function(kind, prefix, _, anchor, page)
            anchor.handle = Frame("Handle")
            anchor.handle:Hide()
            env.movers[kind] = { prefix = prefix, anchor = anchor, page = page }
        end }
    Load({ "NaowhForever_RaidTools/View/BossDebuffs.lua" }, env)
    env.Fire("PLAYER_LOGIN")
    return env, RT
end

local function Units(env)
    local units = {}
    for _, c in ipairs(env.Containers()) do
        if c.enabled then units[#units + 1] = c.unit end
    end
    return table.concat(units, ",")
end

-- Off: nothing is made or listened to.
do
    local env, RT = Fixture({})
    Check(RT.Settings.Get("bossDebuffs") == false and RT.Settings.Get("tankDebuffs") == false, "both off by default")
    Check(#env.Containers() == 0, "off, no aura container is built")
    Check(not env.Listening(), "off, it listens to nothing")
    RT.Settings.Set("iconSize", 50)
    Check(#env.Containers() == 0 and not env.Listening(), "a look change while off builds nothing")
end

-- On outside a raid: nothing shows until the player enters one.
do
    local env, RT = Fixture({ bossDebuffs = true }, "none")
    RT.Settings.Set("bossDebuffSize", 40)
    Check(#env.Containers() == 0, "outside a raid instance nothing is built")
    env.instance = "party"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(#env.Containers() == 0, "nor in a dungeon")
    env.instance = "raid"
    env.Fire("ZONE_CHANGED_NEW_AREA")
    local c = env.Containers()[1]
    Check(c and c.enabled and c.unit == "player", "entering a raid shows the player's debuffs")
    Check(c.groups.boss.filter == "HARMFUL" and c.groups.boss.candidates.isBossAura == true,
        "only boss debuffs, picked by the game's own filter")
    Check(c.groups.boss.max == 6, "up to Max Icons of them")
    Check(env.movers.BossDebuffs.page == RT.DEBUFFS_PAGE and env.movers.BossDebuffs.prefix == "bossDebuff",
        "placed through Size and Move, edited on its own page")
    Check(c.button.kind == "AuraButton", "its buttons are drawn in the reminders' icon look")
    env.instance = "none"
    env.Fire("ZONE_CHANGED_NEW_AREA")
    Check(not c.enabled and not env.movers.BossDebuffs.anchor.shown, "leaving the raid hides it")
end

-- The tank row: only for a tank, beside the raid's other tanks.
do
    local env = Fixture({ tankDebuffs = true })
    Check(Units(env) == "player,raid3,raid4", "a tank sees themselves, then up to two other tanks from the raid")
    env.roster[3].role = "DAMAGER"
    env.Fire("GROUP_ROSTER_UPDATE")
    Check(Units(env) == "player,raid4,raid5", "a roster change picks the tanks again")
    env.roster[4].mainTank = false
    env.roster[5].role = "secret"
    env.Fire("PLAYER_ROLES_ASSIGNED")
    Check(Units(env) == "player", "a healer, a damage dealer and a role the game hides are not tanks")
    env.roster[1].role = "DAMAGER"
    env.Fire("PLAYER_ROLES_ASSIGNED")
    Check(Units(env) == "", "the row does not load for a player who is not a tank")

    local dps = Fixture({ tankDebuffs = true })
    dps.roster[1].role = "HEALER"
    dps.Fire("PLAYER_ROLES_ASSIGNED")
    Check(Units(dps) == "", "a healer gets no tank row")
end

-- Combat and secret auras: changes wait until both end.
do
    local env, RT = Fixture({})
    env.secret = true
    RT.Settings.Set("bossDebuffs", true)
    Check(#env.Containers() == 0, "while auras are secret nothing is built")
    env.secret = false
    env.Fire("ADDON_RESTRICTION_STATE_CHANGED")
    Check(Units(env) == "player", "it is built once the restriction lifts")
    env.combat = true
    RT.Settings.Set("bossDebuffMax", 3)
    Check(env.Containers()[1].groups.boss.max == 6, "a change made in combat waits")
    env.combat = false
    env.Fire("PLAYER_REGEN_ENABLED")
    Check(env.Containers()[1].groups.boss.max == 3, "and lands when combat ends")
    RT.Settings.Set("bossDebuffs", false)
    Check(Units(env) == "" and not env.Listening(), "turned off, it hides and stops listening")
end

-- Size and Move: a preview to place, outside a raid too, gone when it ends.
do
    local env, RT = Fixture({ bossDebuffs = true }, "none")
    RT.Fire("Unlocked", true)
    local mover = env.movers.BossDebuffs
    Check(mover and mover.anchor.shown and mover.anchor.handle.shown, "Size and Move shows the row to place")
    Check(Units(env) == "", "with a preview, not the game's container, outside a raid")
    Check(env.movers.TankDebuffs == nil, "a row that is off is not shown to place")
    env.hidden.BossDebuffs = true
    RT.Fire("Unlocked", true)
    Check(not mover.anchor.shown, "hiding it on the bar hides it")
    env.hidden.BossDebuffs = nil
    RT.Fire("Unlocked", true)
    env.combat = true
    RT.Fire("Unlocked", false)
    Check(not mover.anchor.handle.shown, "ending Size and Move drops the handle even in combat")
end

-- A pull ends Size and Move while the layout waits: the preview's names go, the live rows stay.
do
    local env, RT = Fixture({ tankDebuffs = true })
    env.roster[1].role = "HEALER"
    env.Fire("PLAYER_ROLES_ASSIGNED")
    RT.Fire("Unlocked", true)
    local holder = env.movers.TankDebuffs.anchor
    env.combat, env.secret = true, true
    RT.Fire("Unlocked", false)
    local named = 0
    for _, c in ipairs(env.Containers()) do
        if c.parent.parent == holder and c.parent.name.shown then named = named + 1 end
    end
    Check(named == 0, "a non-tank's preview names do not stay on screen through the pull")
    env.roster[1].role = "TANK"
    env.combat, env.secret = false, false
    env.Fire("PLAYER_REGEN_ENABLED")
    RT.Fire("Unlocked", true)
    env.combat, env.secret = true, true
    RT.Fire("Unlocked", false)
    named = 0
    for _, c in ipairs(env.Containers()) do
        if c.parent.parent == holder and c.enabled and c.parent.name.shown then named = named + 1 end
    end
    Check(named == 3, "a tank's live rows keep their names")
end

print(("test-raid-boss-debuffs: %d checks passed"):format(checks))
