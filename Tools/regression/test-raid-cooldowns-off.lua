-- Run with Lua 5.1 from the repository root: while the separate Progress Raid Tools addon is enabled, each Raid
-- Cooldowns page shows one card saying why it is off, instead of standing empty.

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

print(("test-raid-cooldowns-off: %d checks passed"):format(checks))
