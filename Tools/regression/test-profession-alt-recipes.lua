-- Run with Lua 5.1 from the repository root: Alts on Recipe Tooltips. Your Alts' Professions saves each
-- profession's skill, cap and learned recipes with its link, a list not ready yet is filled in on the next
-- update, and no tooltip hook is installed until this is on. With it on, a recipe item's tooltip lists each
-- alt on the realm and faction with that profession: known, can learn, at a later skill, or past its cap.
-- Other items, other professions and your own character add nothing.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local LINK = "|cffffd000|Htrade:Player-1-AAAA:3908:197|h[Tailoring]|h|r"
local TAILORING, ALCHEMY = 197, 171
local RECIPE_CLASS, OTHER_CLASS = 9, 7
local BOLT, SHIRT, ROBE, CLOAK, ELIXIR, BAG = 5001, 5002, 5003, 5004, 5005, 5006

local settings = { enabled = true, altProfessions = true, altRecipeTooltip = false }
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
local me = { guid = "Player-1-AAAA", name = "Mainalt", class = "MAGE", realm = "Realm", faction = "Alliance" }
local view = { base = { professionID = TAILORING, professionName = "Tailoring" }, link = LINK, ready = true,
    skill = 120, max = 150 }
local learned = { [101] = true, [102] = false, [103] = false, [104] = false }
local frames, applyHooks, postCalls = {}, {}, {}

local function Child(parent, key)
    parent[key] = parent[key] or {}
    return parent[key]
end

local ns = {
    L = function(text) return text end,
    THEME = { accent = { r = 0, g = 0.5, b = 1 }, muted = { r = 0.6, g = 0.6, b = 0.6 } },
    AccountSettings = function() return account end,
    GamepadStandDown = function() return false end,
    RealmName = function() return me.realm end,
    Shared = { CharacterData = function(key) return Child(Child(account, key), me.guid) end },
    RecipeData = {
        [TAILORING] = { recipes = {
            { spell = 101, recipe = BOLT, skill = 75 },
            { spell = 102, recipe = SHIRT, skill = 100 },
            { spell = 103, recipe = ROBE, skill = 140 },
            { spell = 104, recipe = CLOAK, skill = 175 },
            { spell = 105, skill = 1 },
        } },
        [ALCHEMY] = { recipes = { { spell = 201, recipe = ELIXIR, skill = 50 } } },
    },
    RecipeFinder = {
        Current = function() return TAILORING, view.skill, view.max end,
        Skill = function(r) return r.skill end,
    },
    Professions = {
        Settings = S,
        C = { SKILL_LINE_INDEX = 7 },
        Style = { READY_RGB = { r = 0, g = 1, b = 0 }, GOLD_RGB = { r = 1, g = 1, b = 0 },
            RANK_RGB = { r = 1, g = 0.5, b = 0 } },
        Links = {},
    },
}
local P = ns.Professions

local classOf = { [BOLT] = RECIPE_CLASS, [SHIRT] = RECIPE_CLASS, [ROBE] = RECIPE_CLASS, [CLOAK] = RECIPE_CLASS,
    [ELIXIR] = RECIPE_CLASS, [BAG] = OTHER_CLASS }

local env = setmetatable({
    NaowhForever = ns,
    UnitGUID = function() return me.guid end,
    GetUnitName = function() return me.name end,
    UnitFactionGroup = function() return me.faction end,
    UnitClass = function() return me.class, me.class end,
    GetProfessions = function() return TAILORING end,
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
    Enum = { ItemClass = { Recipe = RECIPE_CLASS }, TooltipDataType = { Item = 0 } },
    C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, classOf[id] end },
    TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end },
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return false end,
        IsTradeSkillGuild = function() return false end,
        IsTradeSkillGuildMember = function() return false end,
        IsNPCCrafting = function() return false end,
        CanTradeSkillListLink = function() return true end,
        GetBaseProfessionInfo = function() return view.base end,
        GetTradeSkillListLink = function() return view.link end,
        IsTradeSkillReady = function() return view.ready end,
        GetAllRecipeIDs = function() return { 101, 102, 103, 104 } end,
        GetRecipeInfo = function(id) return { learned = learned[id] } end,
    },
}, { __index = _G })
function ns.OnApply(fn) applyHooks[#applyHooks + 1] = fn end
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

local function Tooltip(id)
    local tip = { lines = {} }
    function tip:IsForbidden() return false end
    function tip:AddLine(text) self.lines[#self.lines + 1] = { text } end
    function tip:AddDoubleLine(left, right, _, _, _, r, g, b)
        self.lines[#self.lines + 1] = { left, right, { r, g, b } }
    end
    for _, fn in ipairs(postCalls) do fn(tip, { id = id }) end
    return tip.lines
end

Load("NaowhForever_Professions/Alts.lua")
Load("NaowhForever_Professions/UI/AltRecipeTooltip.lua")
for _, fn in ipairs(applyHooks) do fn() end
local Alts = P.Alts

-- Off: the profession is saved with its skill, its recipes once the list is ready, and nothing hooks the tooltip.
view.ready = false
Fire("TRADE_SKILL_SHOW")
local saved = account.profLinks[me.guid].links[TAILORING]
check("a list not ready yet saves the link and skill, no recipes", saved.link == LINK and saved.known == nil
    and saved.skill == 120)
check("off, no tooltip hook", #postCalls == 0)
view.ready = true
Fire("TRADE_SKILL_LIST_UPDATE")
saved = account.profLinks[me.guid].links[TAILORING]
check("a saved link without recipes is filled in", saved.known and saved.known[101] and not saved.known[102])
check("with its skill line, skill and cap", saved.line == TAILORING and saved.skill == 120 and saved.max == 150)
Fire("TRADE_SKILL_LIST_UPDATE")
check("an unchanged update keeps the saved recipes", account.profLinks[me.guid].links[TAILORING] == saved)

-- On: the tooltip is hooked.
Set("altRecipeTooltip", true)
check("on, the tooltip is hooked once", #postCalls == 1)
Set("altRecipeTooltip", true)
check("and not twice", #postCalls == 1)

-- The link never changes, so a skill-up or a learned recipe still updates the save.
view.skill = 125
Fire("TRADE_SKILL_LIST_UPDATE")
saved = account.profLinks[me.guid].links[TAILORING]
check("a skill-up is saved on the same link", saved.skill == 125 and saved.known[101])
learned[102] = true
Fire("NEW_RECIPE_LEARNED")
saved = account.profLinks[me.guid].links[TAILORING]
check("a learned recipe is saved on the same link", saved.known[102])
learned[103] = true
Fire("TRADE_SKILL_SHOW")
check("opening the profession re-reads its recipes", account.profLinks[me.guid].links[TAILORING].known[103])
learned[102], learned[103], view.skill = false, false, 120
Fire("TRADE_SKILL_SHOW")

-- Your own character is not listed on its own tooltip.
check("your own recipes add nothing", #Tooltip(BOLT) == 0)

-- Another character on the realm and faction sees the first one's.
account.profLinks["Player-1-HHHH"] = { name = "Hordealt", class = "SHAMAN", realm = "Realm", faction = "Horde",
    links = { [TAILORING] = { link = LINK, name = "Tailoring", line = TAILORING, skill = 300, max = 300,
        known = {} } } }
account.profLinks["Player-1-OLD"] = { name = "Oldalt", class = "ROGUE", realm = "Realm", faction = "Alliance",
    links = { [TAILORING] = { link = LINK, name = "Tailoring" } } }
me = { guid = "Player-1-BBBB", name = "Bankalt", class = "PRIEST", realm = "Realm", faction = "Alliance" }

local lines = Tooltip(BOLT)
check("a known recipe: a title and one alt", #lines == 2 and lines[1][1] == "Your alts")
check("named, and Known", lines[2][1] == "Mainalt" and lines[2][2] == "Known")
lines = Tooltip(SHIRT)
check("at or under the skill: Can learn", lines[2][2] == "Can learn" and lines[2][3][2] == 1)
lines = Tooltip(ROBE)
check("over the skill, within the cap: the skill it needs", lines[2][2] == "At skill 140 (has 120)")
lines = Tooltip(CLOAK)
check("past the cap: the next rank first", lines[2][2] == "Next rank, skill 175 (has 120)")
check("the other faction and an alt saved without recipes are left out", #lines == 2)
check("another profession's recipe adds nothing", #Tooltip(ELIXIR) == 0)
check("an item that is not a recipe adds nothing", #Tooltip(BAG) == 0)
check("an unknown recipe item adds nothing", #Tooltip(9999) == 0)

-- A second alt is listed by name, and the rows are reused.
account.profLinks["Player-1-CCCC"] = { name = "Alchemist", class = "DRUID", realm = "Realm", faction = "Alliance",
    links = { [TAILORING] = { link = LINK, name = "Tailoring", line = TAILORING, skill = 50, max = 70,
        known = {} } } }
local first = Alts.ForRecipe(BOLT)[1]
lines = Tooltip(BOLT)
check("two alts, sorted by name", #lines == 3 and lines[2][1] == "Alchemist" and lines[3][1] == "Mainalt")
check("each with its own status", lines[2][2] == "Next rank, skill 75 (has 50)" and lines[3][2] == "Known")
check("the rows are reused", Alts.ForRecipe(BOLT)[1] == first)

-- Off again: the hook stays but adds nothing.
Set("altRecipeTooltip", false)
check("off, the tooltip adds nothing", #Tooltip(BOLT) == 0)
settings.altRecipeTooltip = true
Set("altProfessions", false)
check("with Your Alts' Professions off, nothing either", #Tooltip(BOLT) == 0)

print(("test-profession-alt-recipes: %d checks passed"):format(checks))
