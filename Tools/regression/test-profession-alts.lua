-- Run with Lua 5.1 from the repository root: Your Alts' Professions. With it off nothing is built or
-- saved. With it on, opening your own profession saves its trade link, skill, cap and learned recipes for
-- this character (never a linked or guild view), a dropped profession's link goes, and another character
-- on the same realm and faction lists the first one's professions and reads one's recipes from what was
-- saved: known, learnable now, needs more skill, needs next rank, searched by name. A profession saved
-- before its recipes were says so, and QoL's Forget a character drops its links. Recipes.lua treats only
-- a saved character's link as an alt's.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local LINK_TAILORING = "|cffffd000|Htrade:Player-1-AAAA:3908:197|h[Tailoring]|h|r"
local LINK_ALCHEMY = "|cffffd000|Htrade:Player-1-AAAA:2259:171|h[Alchemy]|h|r"
local TAILORING, ALCHEMY = 197, 171
local BOLT, SHIRT, ROBE, CLOAK, SPEC, UNLISTED, GLOVES, HORDE = 101, 102, 103, 104, 105, 106, 107, 108

local settings = { enabled = true, altProfessions = false, craftOrders = false }
local listeners = {}
local S = {
    Get = function(key) return settings[key] end,
    OnChange = function(fn) listeners[#listeners + 1] = fn end,
}
local function Set(key, value)
    settings[key] = value
    for _, fn in ipairs(listeners) do fn(key, value) end
end

local account = {}
local me = { guid = "Player-1-AAAA", name = "Mainalt Stone", class = "MAGE", realm = "Realm", faction = "Alliance" }
local professions = { TAILORING, ALCHEMY }
local view = { linked = false, guild = false, base = { professionID = TAILORING, professionName = "Tailoring" },
    link = LINK_TAILORING }
local learned = { [BOLT] = true, [SHIRT] = true, [ROBE] = false, [CLOAK] = false, [SPEC] = false, [UNLISTED] = true }
local spellNames = { [BOLT] = "Bolt of Linen", [SHIRT] = "Linen Shirt", [ROBE] = "Red Robe", [CLOAK] = "Silk Cloak",
    [SPEC] = "Mooncloth Bag", [UNLISTED] = "Forever Scarf" }
local frames = {}
local applyHook
local viewing, viewedGUID = false, nil

local function Child(parent, key)
    parent[key] = parent[key] or {}
    return parent[key]
end

local ns = {
    L = function(text) return text end,
    Lower = string.lower,
    AccountSettings = function() return account end,
    GamepadStandDown = function() return false end,
    RealmName = function() return me.realm end,
    Shared = { CharacterData = function(key) return Child(Child(account, key), me.guid) end },
    Apply = function() end,
    RecipeData = {
        [TAILORING] = { recipes = {
            { spell = BOLT, item = 2996, skill = 1 },
            { spell = SHIRT, item = 2576, skill = 40 },
            { spell = ROBE, item = 2572, skill = 110 },
            { spell = CLOAK, item = 4326, skill = 175 },
            { spell = SPEC, item = 21340, skill = 140, spec = 26798 },
            { spell = GLOVES, item = 4307, skill = 135 },
            { spell = HORDE, item = 4308, skill = 100, side = "H" },
        } },
    },
    RecipeFinder = {
        Current = function() return TAILORING, 120, 150 end,
        Skill = function(r) return r.skill end,
        Describe = function(r, st) return { { text = r.spell .. ":" .. st.skill .. "/" .. st.max } } end,
    },
    Professions = {
        Settings = S,
        State = {},
        C = { SKILL_LINE_INDEX = 7 },
        Learnable = {
            Name = function(r) return spellNames[r.spell] end,
            OtherFaction = function(r) return r.side == "H" end,
        },
        Links = {
            Viewing = function() return viewing end,
            GUID = function() return viewedGUID end,
        },
    },
}
local P = ns.Professions

local env = setmetatable({
    NaowhForever = ns,
    UnitGUID = function() return me.guid end,
    GetUnitName = function() return me.name end,
    UnitFactionGroup = function() return me.faction end,
    strtrim = function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end,
    UnitClass = function() return me.class, me.class end,
    GetRealmName = function() return me.realm end,
    GetProfessions = function() return professions[1], professions[2] end,
    GetProfessionInfo = function(line) return "Profession", nil, 1, 300, 0, 0, line end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local frame = { events = {} }
        function frame:SetScript(_, fn) self.onEvent = fn end
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterAllEvents() self.events = {} end
        frames[#frames + 1] = frame
        return frame
    end,
    hooksecurefunc = function(owner, name, fn)
        if owner == ns and name == "Apply" then applyHook = fn end
    end,
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return view.linked end,
        IsTradeSkillGuild = function() return view.guild end,
        IsTradeSkillGuildMember = function() return false end,
        IsNPCCrafting = function() return false end,
        CanTradeSkillListLink = function() return not view.linked and not view.guild end,
        GetBaseProfessionInfo = function() return view.base end,
        GetTradeSkillListLink = function() return view.link end,
        GetChildProfessionInfo = function() return view.base end,
        IsTradeSkillReady = function() return true end,
        GetAllRecipeIDs = function() return { BOLT, SHIRT, ROBE, CLOAK, SPEC, UNLISTED } end,
        GetRecipeInfo = function(id) return { learned = learned[id] } end,
    },
}, { __index = _G })
function ns.OnApply(fn) env.hooksecurefunc(ns, "Apply", fn) end
env._G = env

local function Load(path)
    local f = assert(io.open(path, "rb"))
    local source = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    local chunk = assert(loadstring(source, path))
    setfenv(chunk, env)
    chunk()
end

local function Fire(event)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame.onEvent(frame, event) end
    end
end

Load("NaowhForever_Professions/Alts.lua")
local Alts = P.Alts

-- Off: nothing is built, nothing is saved.
applyHook()
check("off, no event frame is built", #frames == 0)
check("off, no link is saved", account.profLinks == nil)

-- On: your own profession's link is saved when it opens.
Set("altProfessions", true)
check("on, one event frame listens", #frames == 1 and frames[1].events.TRADE_SKILL_SHOW)
Fire("TRADE_SKILL_SHOW")
local mine = account.profLinks and account.profLinks[me.guid]
check("opening your own profession saves its link", mine and mine.links[TAILORING].link == LINK_TAILORING)
check("with your full name, class, realm and faction", mine.name == "Mainalt Stone" and mine.class == "MAGE"
    and mine.realm == "Realm" and mine.faction == "Alliance")
check("and the profession's name", mine.links[TAILORING].name == "Tailoring")
check("and its skill line, skill and cap", mine.links[TAILORING].line == TAILORING and mine.links[TAILORING].skill == 120
    and mine.links[TAILORING].max == 150)
check("and the recipes it has learned", mine.links[TAILORING].known[BOLT] and mine.links[TAILORING].known[UNLISTED]
    and not mine.links[TAILORING].known[ROBE])
view.link = LINK_TAILORING .. "skillup"
Fire("TRADE_SKILL_LIST_UPDATE")
check("a list update with the window open saves a newer link, after a skill-up or a new recipe",
    mine.links[TAILORING].link == LINK_TAILORING .. "skillup")
view.link = LINK_TAILORING
Fire("TRADE_SKILL_LIST_UPDATE")

-- Linked and guild views are someone else's: nothing of theirs is saved.
view.linked, view.base = true, { professionID = ALCHEMY, professionName = "Alchemy" }
view.link = "|cffffd000|Htrade:Player-1-ZZZZ:2259:171|h[Alchemy]|h|r"
Fire("TRADE_SKILL_SHOW")
check("a linked view is not saved", mine.links[ALCHEMY] == nil)
view.linked, view.guild = false, true
Fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
check("nor a guild view", mine.links[ALCHEMY] == nil)
view.guild, view.link = false, LINK_ALCHEMY
Fire("TRADE_SKILL_LIST_UPDATE")
check("your own list after them is saved on its next update", mine.links[ALCHEMY].link == LINK_ALCHEMY)

-- A dropped profession's link goes the next time a profession is saved.
professions = { ALCHEMY }
view.link = LINK_ALCHEMY .. "x"
Fire("TRADE_SKILL_SHOW")
check("a profession you dropped is forgotten", mine.links[TAILORING] == nil and mine.links[ALCHEMY] ~= nil)
professions = { TAILORING, ALCHEMY }
view.base, view.link = { professionID = TAILORING, professionName = "Tailoring" }, LINK_TAILORING
Fire("TRADE_SKILL_SHOW")

-- Your own character is not an alt of itself.
check("no other character yet: no Alts button", not Alts.Any() and #Alts.List() == 0)

-- Another character on the same realm lists the first one's professions, by name.
account.profLinks["Player-1-CCCC"] = { name = "Elsewhere", class = "ROGUE", realm = "Other Realm", faction = "Alliance",
    links = { [TAILORING] = { link = LINK_TAILORING, name = "Tailoring" } } }
account.profLinks["Player-1-DDDD"] = { name = "Hordealt", class = "SHAMAN", realm = "Realm", faction = "Horde",
    links = { [ALCHEMY] = { link = LINK_ALCHEMY, name = "Alchemy" } } }
me = { guid = "Player-1-BBBB", name = "Bankalt", class = "PRIEST", realm = "Realm", faction = "Alliance" }
check("the first character is an alt here", Alts.Any())
local list = Alts.List()
check("its two professions are listed, sorted", #list == 2 and list[1].prof == "Alchemy"
    and list[2].prof == "Tailoring" and list[1].who == "Mainalt Stone")
check("with its GUID and class for the menu", list[1].guid == "Player-1-AAAA" and list[1].class == "MAGE")
check("a character on another realm is not listed", list[1].who ~= "Elsewhere" and list[2].who ~= "Elsewhere")
check("nor one of the other faction on the same realm", list[1].who ~= "Hordealt" and list[2].who ~= "Hordealt")
check("a saved character is known as yours", Alts.Is("Player-1-AAAA") and Alts.Is("Player-1-CCCC"))
check("a stranger is not", not Alts.Is("Player-1-ZZZZ") and not Alts.Is(nil))

-- An alt's profession lists its recipes from what it saved, never by clicking its link.
check("each listed profession says which saved profession it is", list[2].id == TAILORING and list[1].id == ALCHEMY)
local alt, saved = Alts.Find("Player-1-AAAA", TAILORING)
check("a listed profession is found by GUID and profession", alt and alt.name == "Mainalt Stone" and saved.skill == 120)
check("one never saved is not", Alts.Find("Player-1-AAAA", 999) == nil and Alts.Find("Player-1-ZZZZ", TAILORING) == nil)
local groups, listed = Alts.Collect(saved)
local function Spells(group)
    local out = {}
    for i, e in ipairs(groups[group]) do out[i] = e.r.spell end
    return table.concat(out, ",")
end
check("its recipes are read", listed)
check("known recipes, by skill, with one the data does not have", Spells("known") == "106,101,102")
check("learnable now at its skill", Spells("ready") == "103")
check("past its skill but within its cap", Spells("later") == "107")
check("past its cap", Spells("rank") == "104")
check("a recipe that needs a specialization it may not have is left out", not Spells("rank"):find("105"))
check("and one only the other faction can get", not Spells("ready"):find("108"))
check("each with the skill it needs", groups.ready[1].need == 110 and groups.known[1].need == 0)
check("where to learn one is described at the alt's skill and cap",
    Alts.Where(saved, groups.ready[1])[1].text == "103:120/150")
Alts.Search("  LINEN ")
groups = Alts.Collect(saved)
check("search matches names in any case", Spells("known") == "101,102" and #groups.ready == 0 and #groups.rank == 0)
Alts.Search("")
local _, alchemy = Alts.Find("Player-1-DDDD", ALCHEMY)
groups, listed = Alts.Collect(alchemy)
check("a profession saved without its recipes lists none", not listed and #groups.known == 0)

-- QoL's Forget a character drops that character's links, by name and realm-faction.
ns.ForgetAltProfessions("Realm-Horde", "Mainalt Stone")
check("forgetting a name on another faction leaves the alt", Alts.Is("Player-1-AAAA"))
ns.ForgetAltProfessions("Realm-Alliance", "Mainalt Stone")
check("forgetting the alt drops its links", not Alts.Is("Player-1-AAAA") and Alts.Is("Player-1-DDDD"))
check("and no alt is left to list here", not Alts.Any())

-- Recipes.lua shows a saved character's link in the window as an alt's, a stranger's only for orders.
Load("NaowhForever_Professions/Recipes.lua")
local R = P.Recipes
account.profLinks["Player-1-AAAA"] = { name = "Mainalt Stone", realm = "Realm", faction = "Alliance", links = {} }
view.linked, viewing, viewedGUID = true, true, "Player-1-AAAA"
check("your alt's link is shown in the window", R.Alt() and R.Linked())
viewedGUID = "Player-1-ZZZZ"
check("a stranger's link is not, without Craft Orders", not R.Alt() and not R.Linked())
settings.craftOrders = true
check("with Craft Orders a stranger's link is", not R.Alt() and R.Linked())
settings.craftOrders = false
viewedGUID = "Player-1-AAAA"
Set("altProfessions", false)
check("with Your Alts' Professions off your alt's link is a stranger's", not R.Alt() and not R.Linked())
check("and nothing listens any more", next(frames[1].events) == nil)

print(("test-profession-alts: %d checks passed"):format(checks))
