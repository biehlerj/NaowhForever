-- Alts.lua: Your Alts' Professions: each character's professions and learned recipes, saved when it opens its own, and an alt's recipes by what it knows and can learn (P.Alts).
local ns = _G.NaowhForever

local P = ns.Professions
local S = P.Settings

local STORE = "profLinks"
local SKILL_LINE_INDEX = P.C.SKILL_LINE_INDEX
local NAME = "^[^-]+"
local REALM_JOIN = "-"
local LIST_UPDATE = "TRADE_SKILL_LIST_UPDATE"
local EVENTS = { "TRADE_SKILL_SHOW", "TRADE_SKILL_DATA_SOURCE_CHANGED", LIST_UPDATE, "NEW_RECIPE_LEARNED" }
-- The trade link carries no skill or recipes, so these re-read the learned list.
local REREAD = { TRADE_SKILL_SHOW = true, NEW_RECIPE_LEARNED = true }
local GROUPS = { "known", "ready", "later", "rank" }

local list, rows, pool, EMPTY = {}, {}, {}, {}
local groups, entries, seen, unlisted, where = {}, {}, {}, {}, {}
for _, key in ipairs(GROUPS) do groups[key] = {} end
local recipeOf, recipeLine
local events
local used = 0
local query = ""

local Alts = { GROUPS = GROUPS }
P.Alts = Alts

local function All()
    local all = ns.AccountSettings()[STORE]
    if type(all) == "table" then return all end
end

local function OwnList()
    if C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild()
        or C_TradeSkillUI.IsTradeSkillGuildMember() or C_TradeSkillUI.IsNPCCrafting() then
        return false
    end
    return C_TradeSkillUI.CanTradeSkillListLink()
end

local function Forget(links)
    local have = {}
    for _, index in pairs({ GetProfessions() }) do
        local line = select(SKILL_LINE_INDEX, GetProfessionInfo(index))
        if line then have[line] = true end
    end
    for id in pairs(links) do
        if not have[id] then links[id] = nil end
    end
end

local function Known()
    if not C_TradeSkillUI.IsTradeSkillReady() then return end
    local known = {}
    for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or EMPTY) do
        local info = C_TradeSkillUI.GetRecipeInfo(id)
        if info and info.learned then known[id] = true end
    end
    return known
end

local function Save(event)
    if not OwnList() then return end
    local base = C_TradeSkillUI.GetBaseProfessionInfo()
    local id = base and base.professionID
    if not (id and id > 0) then return end
    local link = C_TradeSkillUI.GetTradeSkillListLink()
    local mine = link and ns.Shared.CharacterData(STORE, true)
    if not mine then return end
    mine.name, mine.class = GetUnitName("player", true):match(NAME), select(2, UnitClass("player"))
    mine.realm, mine.faction = ns.RealmName(), UnitFactionGroup("player")
    mine.links = mine.links or {}
    local saved = mine.links[id]
    local line, skill, max = ns.RecipeFinder.Current()
    if saved and saved.link == link and saved.known and saved.skill == skill and saved.max == max
        and not REREAD[event] then
        return
    end
    saved = { link = link, name = base.professionName, line = line, skill = skill, max = max }
    saved.known = line and Known()
    mine.links[id] = saved
    Forget(mine.links)
end

local function OnEvent(_, event)
    Save(event)
end

local function Theirs(guid, alt, me, realm, faction)
    return guid ~= me and alt.realm == realm and alt.faction == faction and alt.links ~= nil
end

local function Before(a, b)
    if a.who ~= b.who then return a.who < b.who end
    return a.prof < b.prof
end

function Alts.On()
    return S.Get("enabled") and S.Get("altProfessions") and not ns.GamepadStandDown()
end

function Alts.Is(guid)
    local all = All()
    return guid ~= nil and all ~= nil and all[guid] ~= nil
end

function Alts.Any()
    local all = All()
    if not all then return false end
    local me, realm, faction = UnitGUID("player"), ns.RealmName(), UnitFactionGroup("player")
    for guid, alt in pairs(all) do
        if Theirs(guid, alt, me, realm, faction) and next(alt.links) then return true end
    end
    return false
end

function Alts.List()
    wipe(list)
    local all = All()
    if not all then return list end
    local me, realm, faction = UnitGUID("player"), ns.RealmName(), UnitFactionGroup("player")
    for guid, alt in pairs(all) do
        if Theirs(guid, alt, me, realm, faction) then
            for id, saved in pairs(alt.links) do
                list[#list + 1] = { guid = guid, id = id, who = alt.name, class = alt.class, prof = saved.name }
            end
        end
    end
    table.sort(list, Before)
    return list
end

function Alts.Find(guid, id)
    local all = All()
    local alt = all and all[guid]
    local saved = alt and alt.links and alt.links[id]
    if saved then return alt, saved end
end

local function IndexRecipes()
    recipeOf, recipeLine = {}, {}
    for line, data in pairs(ns.RecipeData) do
        for _, r in ipairs(data.recipes) do
            if r.recipe then recipeOf[r.recipe], recipeLine[r.recipe] = r, line end
        end
    end
end

local function Status(saved, r)
    if saved.known[r.spell] then return "known" end
    local need = ns.RecipeFinder.Skill(r)
    if saved.skill >= need then return "ready" end
    if saved.max >= need then return "later" end
    return "rank"
end

local function ByWho(a, b)
    return a.who < b.who
end

function Alts.ForRecipe(itemID)
    wipe(rows)
    if not recipeOf then IndexRecipes() end
    local r, all = recipeOf[itemID], All()
    if not (r and all) then return rows end
    local line = recipeLine[itemID]
    local me, realm, faction = UnitGUID("player"), ns.RealmName(), UnitFactionGroup("player")
    for guid, alt in pairs(all) do
        if Theirs(guid, alt, me, realm, faction) then
            for _, saved in pairs(alt.links) do
                if saved.line == line and saved.known then
                    local n = #rows + 1
                    local row = pool[n] or {}
                    pool[n], rows[n] = row, row
                    row.who, row.class, row.status = alt.name, alt.class, Status(saved, r)
                    row.need, row.skill = ns.RecipeFinder.Skill(r), saved.skill
                end
            end
        end
    end
    table.sort(rows, ByWho)
    return rows
end

function Alts.Search(text)
    query = ns.Lower(strtrim(text or ""))
end

local function Matches(r)
    if query == "" then return true end
    local name = P.Learnable.Name(r)
    return name ~= nil and ns.Lower(name):find(query, 1, true) ~= nil
end

local function Add(r, group)
    used = used + 1
    local e = entries[used] or {}
    entries[used] = e
    e.r, e.group, e.need = r, group, ns.RecipeFinder.Skill(r) or 0
    local into = groups[group]
    into[#into + 1] = e
end

local function ByNeed(a, b)
    if a.need ~= b.need then return a.need < b.need end
    return a.r.spell < b.r.spell
end

function Alts.Collect(saved)
    for _, key in ipairs(GROUPS) do wipe(groups[key]) end
    used = 0
    local data = saved.line and saved.known and ns.RecipeData[saved.line]
    if not data then return groups, false end
    wipe(seen)
    for _, r in ipairs(data.recipes) do
        seen[r.spell] = true
        local status = Status(saved, r)
        if (status == "known" or not (r.spec or P.Learnable.OtherFaction(r))) and Matches(r) then Add(r, status) end
    end
    for spell in pairs(saved.known) do
        if not seen[spell] then
            unlisted[spell] = unlisted[spell] or { spell = spell }
            if Matches(unlisted[spell]) then Add(unlisted[spell], "known") end
        end
    end
    for _, key in ipairs(GROUPS) do table.sort(groups[key], ByNeed) end
    return groups, true
end

function Alts.Where(saved, e)
    where.data, where.skill, where.max = ns.RecipeData[saved.line], saved.skill, saved.max
    return ns.RecipeFinder.Describe(e.r, where)
end

function ns.ForgetAltProfessions(realmKey, name)
    local all = All()
    if not all then return end
    for guid, alt in pairs(all) do
        if alt.name == name and alt.realm .. REALM_JOIN .. (alt.faction or "") == realmKey then all[guid] = nil end
    end
end

local function Apply()
    if not Alts.On() then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
end

S.OnChange(function(key)
    if key == "enabled" or key == "altProfessions" then Apply() end
end)
ns.OnApply(Apply)
