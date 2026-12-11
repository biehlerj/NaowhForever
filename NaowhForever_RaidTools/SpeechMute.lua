-- SpeechMute.lua: Only Speech on Dialog: mutes the game's sound files a few at a time so the Dialog channel carries speech, pings and Naowh Forever's own sounds, and unmutes them when turned off.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local LAST_FILE = 9000000
local BATCH = 128
local BUDGET_MS = 1
local SAME_CLIENT = 1
-- Ping sounds, and the sound kits Raid Tools plays: raid warning, ready check, alarm.
local KEEP = { [5339002] = true, [5339006] = true, [5340601] = true, [5340605] = true, [5342387] = true,
    [5350036] = true, [567397] = true, [567409] = true, [567458] = true }

local done, worker

local function Wanted()
    return RT.On() and S.Get("ttsOn") and S.Get("speechOnly")
end

-- Unmuting keeps what Mute Sounds silences.
local function StillMuted()
    local set = {}
    local lists = ns.MuteSoundFiles
    if not lists then return set end
    local Q = ns.QoLSettings
    if not (Q and Q.Get("enabled")) then return set end
    for key, files in pairs(lists) do
        if Q.Get(key) then
            for _, id in ipairs(files) do set[id] = true end
        end
    end
    return set
end

local function ClientStart()
    return GetTime() - GetSessionTime()
end

local function Save()
    RT.Data().speechMute = done > 0 and { client = ClientStart(), done = done } or nil
end

local function Step(frame)
    local mute = Wanted()
    local target = mute and LAST_FILE or 0
    local apply = mute and MuteSoundFile or UnmuteSoundFile
    local skip = mute and KEEP or frame.unmuteKeep
    local deadline = debugprofilestop() + BUDGET_MS
    while done ~= target and debugprofilestop() < deadline do
        local nextDone = mute and math.min(done + BATCH, target) or math.max(done - BATCH, target)
        local low, high = math.min(done, nextDone), math.max(done, nextDone)
        for id = low + 1, high do
            if not skip[id] then apply(id) end
        end
        done = nextDone
    end
    Save()
    if done == target then frame:Hide() end
end

-- Mutes stay set across reloads of the same client, so the count is saved with when the client started.
local function Load()
    if done then return end
    local saved = RT.Data().speechMute
    done = saved and math.abs(saved.client - ClientStart()) < SAME_CLIENT and saved.done or 0
    if done == 0 then RT.Data().speechMute = nil end
end

local function Apply()
    Load()
    local target = Wanted() and LAST_FILE or 0
    if done == target then return end
    if not worker then
        worker = CreateFrame("Frame")
        worker:Hide()
        worker:SetScript("OnUpdate", Step)
    end
    if target == 0 then worker.unmuteKeep = StillMuted() end
    worker:Show()
end

hooksecurefunc(S, "Set", function(key)
    if key == "speechOnly" or key == "ttsOn" or key == "enabled" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
