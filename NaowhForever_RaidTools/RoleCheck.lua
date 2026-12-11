-- RoleCheck.lua: on entering a raid instance, says once which raid role you are assigned, and warns on screen when you have none (RT.RoleCheck).
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local WARN_SECONDS = 8
local SOUND_CHANNEL = "Master"
local ROLES = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage" }
local TEXT_ROLE = "Your raid role is %s."
local TEXT_NONE = "You have no raid role. Set one before the pull."

local inRaid = false
local events

local RoleCheck = {}
RT.RoleCheck = RoleCheck

function RoleCheck.Say()
    local role = ROLES[UnitGroupRolesAssigned("player")]
    if role then
        RT.Print(ns.L(TEXT_ROLE, ns.L(role)))
        return
    end
    local text = ns.L(TEXT_NONE)
    RT.Print(text)
    RT.Display.Show({ text = text, display = "Text", hideTimer = true }, WARN_SECONDS, true)
    PlaySound(SOUNDKIT.RAID_WARNING, SOUND_CHANNEL)
end

local function OnEnteringWorld(_, _, _, reloading)
    local _, instanceType = IsInInstance()
    local entered = instanceType == "raid" and not inRaid
    inRaid = instanceType == "raid"
    if entered and not reloading and IsInGroup() then RoleCheck.Say() end
end

local function Apply()
    if not (RT.On() and S.Get("roleCheck")) then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEnteringWorld)
    end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "roleCheck" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
