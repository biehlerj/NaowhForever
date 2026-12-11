-- BossDebuffs.lua: icons for the boss debuffs on you, and for tanks the boss debuffs on each tank side by side, drawn by the game's aura containers in raids (RT.BossDebuffs).
local ns = _G.NaowhForever

local Parts = ns.Shared.Parts
local RT = ns.RaidTools
local S = RT.Settings
local Display = RT.Display

local FILTER = "HARMFUL"
local GROUP = "boss"
local CANDIDATES = { isBossAura = true }
local MAX_OTHER_TANKS = 2
local RAID_SIZE = 40
local PREVIEW_BLOCKS = 2
local ICON_CROP = 0.08
local COUNT_INSET = 2
local NAME_GAP = 3
local TANK_GAP = 16
local BLACK = { r = 0, g = 0, b = 0 }
local PREVIEW_ICONS = {
    "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
    "Interface\\Icons\\Spell_Fire_Immolation",
    "Interface\\Icons\\Spell_Frost_FrostNova",
}
local TEXT_OTHER_TANK = ns.L("Other Tank")

local ROWS = {
    { kind = "BossDebuffs", prefix = "bossDebuff", switch = "bossDebuffs", label = ns.L("Boss Debuffs on Me"),
      blocks = 1 },
    { kind = "TankDebuffs", prefix = "tankDebuff", switch = "tankDebuffs", label = ns.L("Tank Debuffs"),
      blocks = 1 + MAX_OTHER_TANKS, tanks = true },
}

local RAID_UNITS = {}
for i = 1, RAID_SIZE do RAID_UNITS[i] = "raid" .. i end

local events = CreateFrame("Frame")
local buttons = setmetatable({}, { __mode = "k" })
local tankUnits = {}
local playerOnly = { "player" }
local unlocked = false
local built, styled = false, false

local BossDebuffs = {}
RT.BossDebuffs = BossDebuffs

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function IsTank(unit)
    local role = UnitGroupRolesAssigned(unit)
    if not Secret(role) and role == "TANK" then return true end
    local main = GetPartyAssignment("MAINTANK", unit)
    return not Secret(main) and main and true or false
end

function BossDebuffs.TankUnits()
    wipe(tankUnits)
    tankUnits[1] = "player"
    if not IsInRaid() then return tankUnits end
    for i = 1, GetNumGroupMembers() do
        local unit = RAID_UNITS[i]
        local me = UnitIsUnit(unit, "player")
        if not Secret(me) and not me and IsTank(unit) then
            tankUnits[#tankUnits + 1] = unit
            if #tankUnits > MAX_OTHER_TANKS then break end
        end
    end
    return tankUnits
end

local function Get(row, key)
    return S.Get(row.prefix .. key)
end

local function StyleIcon(frame, size)
    frame:SetSize(size, size)
    Parts.HudFont(frame.time, S.Get("iconFont"), S.Get("iconTimerSize"), S.Get("iconOutline"))
    frame.time:SetShown(S.Get("iconTimer"))
end

local function StyleButton(button, row)
    StyleIcon(button, Get(row, "Size"))
    Parts.HudFont(button.count, S.Get("iconFont"), S.Get("iconFontSize"), S.Get("iconOutline"))
    button.swipe:SetDrawSwipe(S.Get("iconSwipe"))
end

local function NewIcon(frame)
    ns.Border(frame, BLACK)
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetAllPoints()
    frame.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    frame.swipe = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    frame.swipe:SetAllPoints()
    frame.swipe:SetHideCountdownNumbers(true)
    frame.time = frame.swipe:CreateFontString(nil, "OVERLAY")
    frame.time:SetPoint("CENTER")
    frame.count = frame.swipe:CreateFontString(nil, "OVERLAY")
    frame.count:SetPoint("BOTTOMRIGHT", -COUNT_INSET, COUNT_INSET)
end

local function Initializer(row)
    return function(button)
        buttons[button] = row
        button:SetMouseClickEnabled(false)
        NewIcon(button)
        StyleButton(button, row)
        button:SetIcon(button.icon)
        button:SetDurationCooldown(button.swipe)
        button:SetApplicationCount(button.count, {})
        button:SetDurationText(button.time, {})
    end
end

local function NewBlock(row, init)
    local block = CreateFrame("Frame", nil, row.holder)
    block.container = CreateFrame("AuraContainer", nil, block, "CustomAuraContainerTemplate")
    block.container:SetUnit("player")
    block.container:AddAuraGroup(GROUP, FILTER, { maxFrameCount = 0, candidateFilters = CANDIDATES,
        initializeFrame = init })
    block.name = block:CreateFontString(nil, "OVERLAY")
    block.name:SetPoint("BOTTOMLEFT", block, "TOPLEFT", 0, NAME_GAP)
    block.cells = {}
    for i, path in ipairs(PREVIEW_ICONS) do
        local cell = CreateFrame("Frame", nil, block)
        NewIcon(cell)
        cell.icon:SetTexture(path)
        block.cells[i] = cell
    end
    return block
end

local function Build(row)
    row.holder = CreateFrame("Frame", nil, UIParent)
    row.blockList = {}
    local init = Initializer(row)
    for i = 1, row.blocks do row.blockList[i] = NewBlock(row, init) end
    Display.AddMover(row.kind, row.prefix, row.label, row.holder, RT.DEBUFFS_PAGE)
    built = true
end

local function Flow(grow)
    local Axis, Direction = AnchorUtil.FlowLayoutAxis, AnchorUtil.FlowDirection
    if grow == "left" then return Axis.Horizontal, "TOPRIGHT", Direction.Left, Direction.Down, false end
    if grow == "down" then return Axis.Vertical, "TOPLEFT", Direction.Right, Direction.Down, true end
    if grow == "up" then return Axis.Vertical, "BOTTOMLEFT", Direction.Right, Direction.Up, true end
    return Axis.Horizontal, "TOPLEFT", Direction.Right, Direction.Down, false
end

local function PlaceCells(block, point, size, spacing, max, vertical, preview)
    for i, cell in ipairs(block.cells) do
        local shown = preview and i <= max
        cell:SetShown(shown)
        if shown then
            StyleIcon(cell, size)
            local step = (i - 1) * (size + spacing)
            local dx = point == "TOPRIGHT" and -step or step
            cell:ClearAllPoints()
            if vertical then
                cell:SetPoint(point, block, point, 0, point == "BOTTOMLEFT" and step or -step)
            else
                cell:SetPoint(point, block, point, dx, 0)
            end
        end
    end
end

local function Wanted(row)
    if not (RT.On() and S.Get(row.switch)) or not RT.InRaidInstance() then return false end
    return not row.tanks or IsTank("player")
end

local function Previewed(row)
    return unlocked and RT.On() and S.Get(row.switch) == true and Display.KindShown(row.kind)
end

local function HidePreview(row)
    if not row.holder then return end
    row.holder.handle:Hide()
    for _, block in ipairs(row.blockList) do
        block.name:SetShown(block.live)
        for _, cell in ipairs(block.cells) do cell:Hide() end
    end
end

local function Lay(row, units, live, preview)
    local size, spacing, max = Get(row, "Size"), Get(row, "Spacing"), Get(row, "Max")
    local axis, point, horizontal, vertical, upright = Flow(row.tanks and "right" or Get(row, "Grow"))
    local length = max * size + (max - 1) * spacing
    local width, height = upright and size or length, upright and length or size
    local layout = { elementWidth = size, elementHeight = size, elementSpacing = spacing, lineSpacing = spacing }
    local nameHeight = row.tanks and S.Get("iconFontSize") + NAME_GAP or 0
    local count = 0
    for i, block in ipairs(row.blockList) do
        local unit = units[i]
        block.live = live and unit ~= nil
        local shown = block.live or (preview and i <= PREVIEW_BLOCKS)
        local c = block.container
        c:SetUnit(unit or "player")
        c:SetAuraGroupMaxFrameCount(GROUP, max)
        c:SetAuraGroupLayout(GROUP, layout)
        c:SetFlowLayoutAxis(axis)
        c:SetFlowLayoutAnchorPoint(point)
        c:SetFlowLayoutGrowthDirection(horizontal, vertical)
        c:ClearAllPoints()
        c:SetPoint(point, block, point, 0, 0)
        c:SetEnabled(block.live)
        block:SetSize(width, height)
        block:ClearAllPoints()
        block:SetPoint("BOTTOMLEFT", row.holder, "BOTTOMLEFT", count * (width + TANK_GAP), 0)
        block:SetShown(shown)
        if shown then count = count + 1 end
        Parts.HudFont(block.name, S.Get("iconFont"), S.Get("iconFontSize"), S.Get("iconOutline"))
        block.name:SetTextColor(RT.INK.r, RT.INK.g, RT.INK.b)
        block.name:SetText(row.tanks and (unit and UnitName(unit) or TEXT_OTHER_TANK) or "")
        block.name:Show()
        PlaceCells(block, point, size, spacing, max, upright, preview)
    end
    count = math.max(count, 1)
    row.holder:SetSize(count * width + (count - 1) * TANK_GAP, height + nameHeight)
    local pos = Get(row, "Pos")
    row.holder:ClearAllPoints()
    row.holder:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Restyle()
    if styled then return end
    for button, row in pairs(buttons) do StyleButton(button, row) end
    styled = true
end

local function Update(row)
    local live, preview = Wanted(row), Previewed(row)
    if not (live or preview) then
        if row.holder then
            for _, block in ipairs(row.blockList) do block.container:SetEnabled(false) end
            HidePreview(row)
            row.holder:Hide()
        end
        return
    end
    if not row.holder then Build(row) end
    Lay(row, row.tanks and BossDebuffs.TankUnits() or playerOnly, live, preview)
    row.holder.handle:SetShown(preview)
    row.holder:Show()
end

local function Any()
    return RT.On() and (S.Get("bossDebuffs") or S.Get("tankDebuffs"))
end

function BossDebuffs.Apply()
    if not Any() and not built then
        events:UnregisterAllEvents()
        return
    end
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        return
    end
    events:UnregisterAllEvents()
    for _, row in ipairs(ROWS) do Update(row) end
    Restyle()
    if not Any() then return end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    if S.Get("tankDebuffs") then
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
        events:RegisterEvent("PLAYER_ROLES_ASSIGNED")
    end
end

local function OnUnlocked(on)
    unlocked = on
    if not on then
        for _, row in ipairs(ROWS) do HidePreview(row) end
    end
    BossDebuffs.Apply()
end

local function OnSet(key)
    if key == "enabled" or key:find("^bossDebuff") or key:find("^tankDebuff") or key:find("^icon") then
        styled = false
        BossDebuffs.Apply()
    end
end

events:SetScript("OnEvent", BossDebuffs.Apply)
hooksecurefunc(S, "Set", OnSet)
ns.OnApply(BossDebuffs.Apply)
RT.Listen("Unlocked", OnUnlocked)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", BossDebuffs.Apply)
