-- Run with Lua 5.1 from the repository root: while the separate Progress Raid Tools addon is enabled, each Raid
-- Cooldowns page shows one card saying why it is off, instead of standing empty; turned on here, the pages'
-- warnings and the one Cooldowns to Track card.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local pages = {}
local Settings = { Page = function(key, store)
    local page = { key = key, store = store, infos = {}, cards = 0 }
    function page:Info(spec) self.infos[#self.infos + 1] = spec end
    function page:Card() self.cards = self.cards + 1 end
    pages[key] = page
    return page
end }
local CD = {
    STANDALONE_ON = true,
    COOLDOWNS_PAGE = "Raid Tools/Raid Cooldowns", REQUESTS_PAGE = "Raid Tools/Requests",
    TAUNT_PAGE = "Raid Tools/Taunt Alerts", INTERRUPT_PAGE = "Raid Tools/Interrupts",
    SettingsStore = function(name) return { name = name } end,
}
local ns = { THEME = {}, Shared = { Settings = Settings }, RaidTools = { Cooldowns = CD, UI = {} } }
local env = setmetatable({ NaowhForever = ns }, { __index = _G })
env._G = env
Load({ "NaowhForever_RaidTools/UI/CooldownsPage.lua" }, env)

for _, key in ipairs({ CD.COOLDOWNS_PAGE, CD.REQUESTS_PAGE, CD.TAUNT_PAGE, CD.INTERRUPT_PAGE }) do
    local page = pages[key]
    Check(page and #page.infos == 1 and page.cards == 0, key .. ": one notice and none of its settings")
    Check(page.infos[1].open and page.infos[1].lines[1].text:find("Disable Progress Raid Tools", 1, true),
        key .. ": the notice is open and says how to turn it back on")
end
Check(pages["Raid Tools/Spells to Track"] == nil, "Spells to Track gets no notice of its own")

-- Turned on here: the pages' red warnings, and every class's spells in one card under class headings,
-- on the same keys as before.
pages = {}
local RED = { r = 1, g = 0, b = 0 }
Settings.Group = function(title) return { group = title } end
Settings.Page = function(key, store)
    local page = { key = key, store = store, items = {} }
    function page:Info(spec) spec.info = true; self.items[#self.items + 1] = spec end
    function page:Card(spec) self.items[#self.items + 1] = spec end
    pages[key] = page
    return page
end
CD.STANDALONE_ON = false
CD.SPELLS_PAGE = "Raid Tools/Spells to Track"
CD.Media = { SOUND_NAMES = {} }
CD.CDPicker = { store = {}, classes = {
    { token = "DRUID", spells = { { key = "1484:29166", name = "Innervate", icon = 1 } } },
    { token = "WARRIOR", spells = { { key = "1491:871", name = "Shield Wall", icon = 2 },
        { key = "1491:12975", name = "Last Stand", icon = 3 } } },
} }
ns.Shared.Style = { RED_RGB = RED }
ns.RaidTools.UI = { PAD = 1, GAP = 1 }
env.CreateTextureMarkup = function() return "|T|t" end
env.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", WARRIOR = "Warrior" }
Load({ "NaowhForever_RaidTools/UI/CooldownsPage.lua" }, env)

local function First(key) return pages[key].items[1] end
local function Named(key, name)
    for _, item in ipairs(pages[key].items) do
        if item.name == name then return item end
    end
end
for key, text in pairs({ [CD.COOLDOWNS_PAGE] = "Other players in your group need this feature turned on",
    [CD.REQUESTS_PAGE] = "any whisper brings up the popup" }) do
    local warning = First(key)
    Check(warning.info and warning.order < 10 and warning.open and warning.lines[1].colour == RED
        and warning.lines[1].text:find(text, 1, true), key .. ": an open red warning leads the page")
end
local shared = First(CD.COOLDOWNS_PAGE).lines[2]
Check(shared and not shared.colour and shared.text:find("can't be tied to who cast them", 1, true),
    "the shared-buff note follows the warning, in the usual colour")
Check(not Named(CD.COOLDOWNS_PAGE, "Timer Check"), "no Timer Check card")
local spells = pages[CD.SPELLS_PAGE].items
Check(#spells == 1 and spells[1].name == "Cooldowns to Track", "one Cooldowns to Track card")
local labels = {}
for _, row in ipairs(spells[1].rows) do labels[#labels + 1] = row.group or row.key end
Check(table.concat(labels, " ") == "Druid 1484:29166 Warrior 1491:871 1491:12975",
    "each class heads its own spells, kept on their saved keys")
local list = Named(CD.COOLDOWNS_PAGE, "Raid Cooldowns")
ns.RaidTools.On = function() return true end
CD.CDUnavailable = function() return true end
Check(list.switchWhy():find("can't read cooldown timers", 1, true),
    "on a client that can't read the timers the switch says why the list can't run")
CD.CDUnavailable = function() return false end
Check(list.switchWhy() == nil, "otherwise the switch is free")

print(("test-raid-cooldowns-off: %d checks passed"):format(checks))
