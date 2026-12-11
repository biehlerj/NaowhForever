-- Run with Lua 5.1 from the repository root: Highest Profit and Highest ROI also order the unlearned recipes inside their groups.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end
local function Noop() end
local EMPTY = {}

local LEARNED = { recipeID = 101, name = "Alpha", categoryID = 10, learned = true }
local NAMES = {
    [901] = "Kilo", [902] = "Lima", [903] = "Mike", [904] = "November", [907] = "Quebec", [908] = "Golf",
    [905] = "Oscar", [906] = "Papa",
}
local UNLEARNED = {
    { spell = 901, st = "ready" },
    { spell = 902, st = "ready" },
    { spell = 903, st = "ready" },
    { spell = 904, st = "ready" },
    { spell = 907, st = "ready", item = 9070 },
    { spell = 908, st = "ready" },
    { spell = 905, st = "later" },
    { spell = 906, st = "later" },
}
local PROFIT = { [101] = 10, [901] = 5, [902] = 20, [904] = -3, [9070] = 15, [905] = 50, [906] = 1 }
local ROI = { [101] = 12, [901] = 50, [902] = 10, [904] = -30, [905] = 5, [906] = 40 }

local db = { profUnlearnedLaterCollapsed = false }
local defaults = { favoritesOnTop = false, recipeFinder = true, skillUpChances = false, craftProfit = false,
    craftProfitList = false, craftROI = false, sortSkillUps = false, sortProfit = false, sortROI = false }
local S = {}
function S.DB() return db end
function S.Get(key)
    if db[key] == nil then return defaults[key] end
    return db[key]
end
function S.Set(key, value) db[key] = value end

local W = { query = "", linked = false }
local P = {
    Settings = S,
    State = W,
    Recipes = { OutputItem = function(id) return id, 1 end, Craftable = function() return 1 end, Request = Noop,
        Reagents = function() return EMPTY end, ItemName = Noop },
    Prices = {
        ProfitShown = function() return true end,
        RecipeProfit = function(_, output) return PROFIT[output] end,
        RecipeROI = function(_, output) return ROI[output] end,
    },
    SkillUps = {},
    Auctions = { Ready = function() return true end, Count = function() return 0 end },
    Favorites = { Is = function() return false end },
}
local RecipeFinder = {
    Unlearned = function() return UNLEARNED end,
    Status = function(r) return r.st end,
}
local env = setmetatable({
    NaowhForever = { L = function(text) return text end, Professions = P, RecipeFinder = RecipeFinder },
    C_Item = { GetItemInfo = Noop },
    C_Spell = { GetSpellName = function(id) return NAMES[id] end },
    C_TradeSkillUI = {
        GetAllRecipeIDs = function() return { LEARNED.recipeID } end,
        GetRecipeInfo = function() return LEARNED end,
        GetCategoryInfo = function() return { name = "Smelting", uiOrder = 1 } end,
    },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = env
Load({ "NaowhForever_Professions/Filters.lua", "NaowhForever_Professions/Entries.lua" }, env)
local Entries = P.Entries
local list = Entries.list

local function Listed()
    Entries.Build()
    local out = {}
    for i, e in ipairs(list) do
        if e.cat then
            out[i] = "#" .. e.cat.name
        elseif e.recipe then
            out[i] = e.recipe.name
        else
            out[i] = NAMES[e.unlearned.spell]
        end
    end
    return table.concat(out, ",")
end

Entries.Collect()

local GROUPS = "#Unlearned,#Learnable now,Kilo,Lima,Mike,November,Quebec,Golf,#Needs more skill,Oscar,Papa"
Check("by category, the unlearned groups keep the order they come in",
    Listed() == "#Learned,#Smelting,Alpha," .. GROUPS)

db.sortProfit = true
Check("Highest Profit chosen but Crafting Profit off, nothing is sorted",
    Listed() == "#Learned,#Smelting,Alpha," .. GROUPS)

db.craftProfit, db.craftProfitList = true, true
Check("Highest Profit orders each unlearned group by profit, the unknown ones after by name",
    Listed() == "#Highest Profit,Alpha,#Unlearned,#Learnable now,Lima,Quebec,Kilo,November,Golf,Mike,"
        .. "#Needs more skill,Oscar,Papa")
Check("the groups keep their counts", list[4].cat.count == 6)
Check("the finder's own list is left in its order", UNLEARNED[1].spell == 901 and UNLEARNED[5].spell == 907)

db.craftROI, db.sortROI = true, true
Check("Highest ROI orders them by ROI, a profit with no cost first, the unknown ones after by name",
    Listed() == "#Highest ROI,Alpha,#Unlearned,#Learnable now,Quebec,Kilo,Lima,November,Golf,Mike,"
        .. "#Needs more skill,Papa,Oscar")

db.sortROI, db.sortProfit = false, false
Check("back to categories, the unlearned groups are in their first order again",
    Listed() == "#Learned,#Smelting,Alpha," .. GROUPS)

print(("PASS profession unlearned sort: %d checks"):format(checks))
