-- RaidTools.lua: the Raid Tools module's settings (ns.RaidToolsSettings), its table (ns.RaidTools) and the helpers its files share.
local ns = _G.NaowhForever

local F = ns.FEATURES.raidTools

local INK = { r = 0.961, g = 0.965, b = 0.973 }

local S = ns.UI.ModuleSettings("raidTools", {
    enabled = F.enabled,
    ttsOn = true, ttsVolume = 100, ttsRate = 0, countVoice = "naowh", showSpellName = true,
    textFont = "", textFontSize = 34, textOutline = "THICKOUTLINE", textBackground = "none",
    textColor = { r = 1, g = 0.784, b = 0.239 }, textSpacing = 4, textGrow = "down",
    textPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 180 },
    barWidth = 320, barHeight = 34, barSpacing = 6, barGrow = "down", barFont = "", barFontSize = 16,
    barOutline = "OUTLINE", barTexture = "", barColor = { r = 0, g = 0.569, b = 0.929 }, barTextColor = INK,
    barPos = { point = "CENTER", relPoint = "CENTER", x = -360, y = -120 },
    iconSize = 56, iconSpacing = 6, iconGrow = "right", iconFont = "", iconFontSize = 13, iconTimerSize = 18,
    iconOutline = "OUTLINE", iconTimer = true, iconSwipe = true,
    iconPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 40 },
    circleSize = 72, circleShape = "ring", circleFont = "", circleFontSize = 13, circleTimerSize = 22,
    circleOutline = "OUTLINE", circleColor = { r = 0, g = 0.569, b = 0.929 }, circleTimer = true, circleBack = true,
    circlePos = { point = "CENTER", relPoint = "CENTER", x = 220, y = 60 },
    barTextX = 0, barTextY = 0, iconTextX = 0, iconTextY = 0, circleTextX = 0, circleTextY = 0, decimals = true,
    markerBar = F.markerBar, markerBarShow = "raid", markerBarSize = 26, markerBarSpacing = 4,
    markerBarButtons = true, markerBarPull = 10, markerBarBackground = "card",
    markerBarPos = { point = "CENTER", relPoint = "CENTER", x = -160, y = 340 },
    raidList = F.raidList, raidListOpen = "raid",
    powerBar = F.powerBar, powerPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 260 },
    roleCheck = F.roleCheck, roleCheckDifficulty = true,
    bossDebuffs = F.bossDebuffs, bossDebuffSize = 44, bossDebuffSpacing = 4, bossDebuffMax = 6,
    bossDebuffGrow = "right", bossDebuffPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = -150 },
    tankDebuffs = F.tankDebuffs, tankDebuffSize = 36, tankDebuffSpacing = 4, tankDebuffMax = 4,
    tankDebuffPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = -230 },
    probe = false,
    bossBars = F.bossBars, bossBarsHideGame = true, bossEmphAt = 10,
    bossBarWidth = 280, bossBarHeight = 24, bossBarSpacing = 4, bossBarGrow = "up", bossBarFont = "",
    bossBarFontSize = 13, bossBarOutline = "OUTLINE", bossBarTexture = "", bossBarColor = { r = 0, g = 0.569, b = 0.929 },
    bossBarTextColor = INK, bossBarTextX = 0, bossBarTextY = 0,
    bossBarPos = { point = "CENTER", relPoint = "CENTER", x = 380, y = -120 },
    bossEmphWidth = 340, bossEmphHeight = 32, bossEmphSpacing = 6, bossEmphGrow = "down", bossEmphFont = "",
    bossEmphFontSize = 16, bossEmphOutline = "OUTLINE", bossEmphTexture = "", bossEmphColor = { r = 0.902, g = 0.224, b = 0.224 },
    bossEmphTextColor = INK, bossEmphTextX = 0, bossEmphTextY = 0,
    bossEmphPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = -80 },
})

local STANDALONE = "ForeverRaidTools"
local STANDALONE_ON = C_AddOns.DoesAddOnExist(STANDALONE) and C_AddOns.GetAddOnEnableState(STANDALONE) > 0
local TEXT_STANDALONE = "The separate NF Raid Tools addon is on, so Raid Tools here stays off. "
    .. "Disable NF Raid Tools in the AddOns list to use this one."
local TEXT_PREFIX = "Raid Tools: "

local GetSetting = S.Get

function S.Get(key)
    if key == "enabled" and STANDALONE_ON then return false end
    return GetSetting(key)
end

ns.RaidToolsSettings = S

local RT = {
    Settings = S,
    PAGE = "Raid Tools/Settings",
    MARKERS_PAGE = "Raid Tools/Marker Bar",
    LIST_PAGE = "Raid Tools/Raid List",
    DEBUFFS_PAGE = "Raid Tools/Boss Debuffs",
    BOSS_PAGE = "Raid Tools/Boss Bars",
    STANDALONE_ON = STANDALONE_ON,
    INK = INK,
}
ns.RaidTools = RT

local listeners = {}

function RT.On()
    return S.Get("enabled") == true
end

function RT.Listen(name, fn)
    listeners[name] = listeners[name] or {}
    table.insert(listeners[name], fn)
end

function RT.Fire(name, ...)
    local list = listeners[name]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

function RT.Print(msg)
    ns.Print(TEXT_PREFIX .. msg)
end

function RT.Data()
    local account = ns.AccountSettings()
    local data = account.raidTools
    if type(data) ~= "table" then
        data = {}
        account.raidTools = data
    end
    if type(data.alerts) ~= "table" then data.alerts = {} end
    if type(data.nextID) ~= "number" then data.nextID = 1 end
    if type(data.raidLists) ~= "table" then data.raidLists = {} end
    if type(data.moveHidden) ~= "table" then data.moveHidden = {} end
    if type(data.probe) ~= "table" then data.probe = {} end
    if type(data.presets) ~= "table" then data.presets = {} end
    data.shared = nil
    return data
end

function RT.BareName(name)
    return (name:gsub("%-.*$", "")):lower()
end

function RT.Roster()
    local roster = {}
    for i = 1, GetNumGroupMembers() do
        local full = GetUnitName("raid" .. i, true)
        local _, rank, subgroup = GetRaidRosterInfo(i)
        if full and not (issecretvalue and issecretvalue(full)) then
            full = RT.BareName(full)
            roster[#roster + 1] = { name = full, first = full:match("^%S+"), rank = rank, subgroup = subgroup, index = i }
        end
    end
    return roster
end

function RT.InRaidInstance()
    local _, instanceType = GetInstanceInfo()
    return instanceType == "raid"
end

function RT.CanLead()
    return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

local function OnLogin(self)
    self:UnregisterAllEvents()
    if STANDALONE_ON and GetSetting("enabled") then RT.Print(TEXT_STANDALONE) end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", OnLogin)
