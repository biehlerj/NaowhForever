-- Interrupts.lua: the kick rotation pasted from the raid note: a Boss1:-Boss5: or Focus: label says what each line kicks, and a box shows whose kick it is.
local ns = _G.NaowhForever

local CD = ns.RaidTools.Cooldowns

local Interrupts = {}
CD.Interrupts = Interrupts

local Media = CD.Media

local STEP_SECONDS = 4
local SAMPLE = { count = 3, name = "Quillon", box = "nowBox", text = "nowText" }
local BAR_WIDTH, BAR_HEIGHT, BAR_GAP, BAR_TEXT = 200, 24, 6, 14
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_STOP" }
local PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }
local OPPOSITE = { TOP = "BOTTOM", BOTTOM = "TOP", LEFT = "RIGHT", RIGHT = "LEFT" }

local TEXT_KICK = "Kick"
local TEXT_BAR = "Interrupt"
local TEXT_NO_BLOCK = "The kick block is empty: paste it from intstart to intend on the Interrupts page."
local TEXT_NO_ROTATION = "No line of the kick block (%d read) has your name, %s."
local TEXT_PRACTICE_ON = "Practice on: focus a mob that casts and take turns kicking it. Press Practice again to stop."
local TEXT_PRACTICE_OFF = "Practice off."
local TEXT_PRACTICE_LINE = "Practice line: %s"
local TEXT_PRACTICE_EVENT = { UNIT_SPELLCAST_START = "cast started, kick %d (%s)",
    UNIT_SPELLCAST_INTERRUPTED = "interrupted, next kick %d (%s)", UNIT_SPELLCAST_STOP = "cast ended, still kick %d (%s)" }

local box, bar
local rot
local unit
local count = 1
local watching, practicing = false, false
local hideTimer

local function Cfg()
    return CD.Settings().interrupt
end

function Interrupts.Parse(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local lines, open = {}, false
    for raw in text:gmatch("[^\r\n]+") do
        local line = strtrim(raw)
        local lower = line:lower()
        if lower == "intend" then
            break
        elseif lower == "intstart" then
            open = true
        elseif open then
            local names = {}
            local label, rest = line:match("^([^:]*):(.*)$")
            if label then
                names.label = strtrim(label)
                line = rest
            end
            for name in line:gmatch("%S+") do
                if name:find("^[^%-]") then names[#names + 1] = name end
            end
            lines[#lines + 1] = names
        end
    end
    return lines
end

function Interrupts.Find(lines, me, inGroup)
    for n, names in ipairs(lines) do
        local kept, mine = {}, {}
        for _, name in ipairs(names) do
            local isMe = name:match("^[^%-]+"):lower() == me
            if isMe or inGroup(name) then
                kept[#kept + 1] = name
                if isMe then mine[#kept] = true end
            end
        end
        if next(mine) then return { line = n, label = names.label, names = kept, mine = mine } end
    end
end

local function GroupNames()
    local names = {}
    local kind, members = "party", GetNumSubgroupMembers()
    if IsInRaid() then kind, members = "raid", GetNumGroupMembers() end
    for i = 1, members do
        local name = UnitName(kind .. i)
        if CD.IsSecret(name) then return nil end
        if name then names[name:lower()] = true end
    end
    return names
end

function Interrupts.Rotation()
    local group = GroupNames()
    return Interrupts.Find(Interrupts.Parse(Cfg().note), UnitName("player"):lower(), function(name)
        return not group or group[name:match("^[^%-]+"):lower()] == true
    end)
end

local function NotFound()
    local lines = Interrupts.Parse(Cfg().note)
    if #lines == 0 then return CD.Print(TEXT_NO_BLOCK) end
    CD.Print(TEXT_NO_ROTATION:format(#lines, UnitName("player")))
end

local function Next(c, max)
    return c == max and 1 or c + 1
end

function Interrupts.Colours(r, c)
    if r.mine[c] then
        return "nowBox", "nowText"
    elseif r.mine[Next(c, #r.names)] then
        return "nextBox", "nextText"
    end
    return "idleBox", "idleText"
end

local function Build()
    if box then return end
    box = CreateFrame("Frame", nil, UIParent)
    box:SetFrameStrata("HIGH")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    box.border = CD.Border(box)
    box.mover = ns.UI.AttachMover(box, "Interrupts", CD.SavePosition("interrupt"), CD.INTERRUPT_PAGE,
        CD.INTERRUPT_PAGE .. ":interrupt")
    box.number = box:CreateFontString(nil, "OVERLAY")
    box.number:SetPoint("CENTER")
    box.name = box:CreateFontString(nil, "OVERLAY")
    box:Hide()

    bar = CreateFrame("StatusBar", nil, box)
    bar:SetSize(BAR_WIDTH, BAR_HEIGHT)
    bar:SetPoint("TOP", box, "BOTTOM", 0, -BAR_GAP)
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.back:SetColorTexture(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY")
    bar.text:SetPoint("CENTER")
    bar:Hide()
end

local function Place()
    local S = Cfg()
    local plate = watching and S.plate and C_NamePlate.GetNamePlateForUnit(unit)
    box:ClearAllPoints()
    if plate then
        local at = Media.Point(S.plateAnchor)
        box:SetPoint(OPPOSITE[at], plate, at, S.plateX, S.plateY)
        box:SetScale(plate:GetEffectiveScale() / UIParent:GetEffectiveScale())
        return
    end
    box:SetScale(1)
    CD.Place(box, "interrupt")
end

local function Paint(c, name, boxKey, textKey)
    Build()
    Place()
    local S = Cfg()
    local fill, ink = S[boxKey], S[textKey]
    box:SetSize(S.width, S.height)
    box.border._frame:SetShown(S.border)
    box.bg:SetTexture(Media.Texture(S.texture))
    box.bg:SetVertexColor(fill.r, fill.g, fill.b)
    local font = Media.Font(S.font)
    box.number:SetFont(font, S.numberSize, "OUTLINE")
    box.number:SetTextColor(ink.r, ink.g, ink.b)
    box.number:SetText(c)
    box.name:SetFont(font, S.nameSize, "OUTLINE")
    box.name:ClearAllPoints()
    box.name:SetPoint("BOTTOM", box, "TOP", 0, S.spacing)
    box.name:SetShown(S.showName)
    box.name:SetText(name or "")
    bar:SetStatusBarTexture(Media.Texture(S.texture))
    bar:SetStatusBarColor(S.nowBox.r, S.nowBox.g, S.nowBox.b)
    bar.text:SetFont(font, BAR_TEXT, "OUTLINE")
    bar.text:SetText(TEXT_BAR)
    box:Show()
end

local function Show()
    Paint(count, rot.names[count], Interrupts.Colours(rot, count))
end

local function HideBox()
    if box and not CD.IsUnlocked("interrupt") then
        box:Hide()
        bar:Hide()
    end
end

local function Reset()
    count = 1
    HideBox()
end


local events = CreateFrame("Frame")

function Interrupts.Unit(r)
    local label = r.label and r.label:lower()
    if Cfg().watch == "My focus" or label == "focus" then return "focus" end
    if label == "boss" then return "boss1" end
    local boss = label and label:match("^boss%s*(%d+)$")
    if boss then return "boss" .. boss end
    local add = label and label:match("^add%s*(%d+)$")
    return "boss" .. ((tonumber(add) or r.line) + 1)
end

local function Unwatch()
    if not watching then return end
    watching, practicing = false, false
    for _, event in ipairs(CAST_EVENTS) do events:UnregisterEvent(event) end
    for _, event in ipairs(PLATE_EVENTS) do events:UnregisterEvent(event) end
    events:UnregisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    events:UnregisterEvent("PLAYER_FOCUS_CHANGED")
    rot = nil
    HideBox()
end

local function Watch(practice)
    Unwatch()
    if not practice and not Cfg().enabled then return false end
    rot = Interrupts.Rotation()
    if not rot then return false end
    unit = practice and "focus" or Interrupts.Unit(rot)
    watching, practicing, count = true, practice, 1
    for _, event in ipairs(CAST_EVENTS) do events:RegisterUnitEvent(event, unit) end
    for _, event in ipairs(PLATE_EVENTS) do events:RegisterEvent(event) end
    events:RegisterEvent(unit == "focus" and "PLAYER_FOCUS_CHANGED" or "INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    if UnitExists(unit) and UnitCanAttack("player", unit) then Show() end
    return true
end

function Interrupts.Practice()
    if practicing then
        Unwatch()
        return CD.Print(TEXT_PRACTICE_OFF)
    end
    if not Watch(true) then return NotFound() end
    CD.Print(TEXT_PRACTICE_ON)
    CD.Print(TEXT_PRACTICE_LINE:format(table.concat(rot.names, " > ")))
end

local function OnCastStart()
    local duration = UnitCastingDuration(unit)
    if not duration then return end
    Show()
    if rot.mine[count] then
        local S = Cfg()
        Media.PlaySound(S.sound)
        if S.speak then Media.Speak(S.speakText ~= "" and S.speakText or TEXT_KICK) end
        if S.showBar then
            bar:SetMinMaxValues(0, 1)
            bar:SetTimerDuration(duration)
            bar:Show()
        end
    else
        bar:Hide()
    end
end

events:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then
        if select(2, GetInstanceInfo()) == "raid" then Watch() end
    elseif event == "ENCOUNTER_END" then
        if not practicing then Unwatch() end
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
        if box and box:IsShown() then Place() end
    elseif event == "PLAYER_FOCUS_CHANGED" then
        if UnitExists(unit) and UnitCanAttack("player", unit) then Show() else HideBox() end
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        if not UnitExists(unit) then
            Reset()
        elseif UnitCanAttack("player", unit) then
            Show()
        end
    elseif not UnitCanAttack("player", unit) then
        return
    elseif event == "UNIT_SPELLCAST_START" then
        OnCastStart()
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
        count = Next(count, #rot.names)
        Show()
        bar:Hide()
    elseif event == "UNIT_SPELLCAST_STOP" then
        Show()
        bar:Hide()
    else
        Show()
    end
    if practicing and TEXT_PRACTICE_EVENT[event] then
        CD.Print(TEXT_PRACTICE_EVENT[event]:format(count, rot.names[count]))
    end
end)

local stepCount = 1
function Interrupts.Step()
    if watching then return end
    local r = Interrupts.Rotation()
    if not r then
        NotFound()
        return
    end
    if stepCount > #r.names then stepCount = 1 end
    Paint(stepCount, r.names[stepCount], Interrupts.Colours(r, stepCount))
    stepCount = stepCount + 1
    if hideTimer then hideTimer:Cancel() end
    hideTimer = C_Timer.NewTimer(STEP_SECONDS, HideBox)
end

local function Sample()
    Paint(SAMPLE.count, SAMPLE.name, SAMPLE.box, SAMPLE.text)
    bar:SetShown(Cfg().showBar)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0.6)
end

CD.Listen("Unlocked", function()
    local on = CD.IsUnlocked("interrupt")
    if on then
        Sample()
    elseif box then
        box:Hide()
        bar:Hide()
    end
    if box then box.mover:SetShown(on) end
end)
CD.Listen("SettingsChanged", function()
    if box and box:IsShown() then
        if CD.IsUnlocked("interrupt") then Sample() elseif watching then Show() end
    end
end)

CD.OnReady(function()
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
