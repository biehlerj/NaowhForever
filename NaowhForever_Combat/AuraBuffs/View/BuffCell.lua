-- BuffCell.lua: a Buffs & Consumables reminder icon, the same on screen and on the card's preview.
local ns = _G.NaowhForever

local A = ns.AuraBuffs
local S = A.Settings
local St = A.Style
local Parts = ns.Shared.Parts

local GAP = St.BUFF_GAP
local CROP = St.BUFF_CROP
local COUNT_SIZE, COUNT_INSET = St.BUFF_COUNT_SIZE, St.BUFF_COUNT_INSET
local RANGE_COUNT = "%d/%d"
local SPLIT_LINES = 2

local Cell = {}
A.BuffCell = Cell

function Cell.New(parent, template)
    local cell = CreateFrame(template and "Button" or "Frame", nil, parent, template)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetAllPoints()
    cell.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    Cell.Edge(cell)
    cell.count = ns.Font(cell, COUNT_SIZE, "OUTLINE")
    cell.count:SetPoint("BOTTOMRIGHT", -COUNT_INSET, COUNT_INSET)
    return cell
end

function Cell.EdgeColor()
    return S.Get("buffsBorderColor") or ns.ThemeTint("line", St.BLACK)
end

function Cell.Edge(frame)
    local c = Cell.EdgeColor()
    frame.border, frame.edgeColor = ns.Border(frame, c), c
end

function Cell.PaintEdge(frame)
    local c = Cell.EdgeColor()
    if frame.edgeColor == c then return end
    frame.edgeColor = c
    frame.border:SetColor(c.r, c.g, c.b)
end

function Cell.Snap(region, value)
    local pixel = ns.OnePixel(region)
    return math.floor(value / pixel + 0.5) * pixel
end

function Cell.Line(consumable)
    if not S.Get("consumablesRow") then return 0 end
    local up = S.Get("consumablesRowUp")
    if consumable then return up and 0 or 1 end
    return up and 1 or 0
end

function Cell.Lines()
    return S.Get("consumablesRow") and SPLIT_LINES or 1
end

function Cell.Place(cell, parent, i, size, icon, count, line)
    size = Cell.Snap(parent, size)
    local step = Cell.Snap(parent, size + GAP)
    cell:SetSize(size, size)
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", parent, "TOPLEFT", (i - 1) * step, -line * step)
    cell.column, cell.line = i, line
    cell.icon:SetTexture(icon)
    Cell.PaintEdge(cell)
    Parts.HudFont(cell.count, S.Get("buffsFont"), S.Get("buffsFontSize"), S.Get("buffsOutline"))
    cell.count:SetText(count or "")
end

function Cell.Fit(parent, n, size, lines)
    size = Cell.Snap(parent, size)
    local step = Cell.Snap(parent, size + GAP)
    parent:SetSize((math.max(n, 1) - 1) * step + size, (lines - 1) * step + size)
end

-- Split lines are centred, so the buffs keep their place as consumables come and go.
function Cell.Center(parent, cells, size, main, extra)
    local step = Cell.Snap(parent, Cell.Snap(parent, size) + GAP)
    local widest, below = math.max(main, extra), Cell.Line(true)
    for _, cell in ipairs(cells) do
        local n = cell.line == below and extra or main
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", parent, "TOPLEFT", (cell.column - 1 + (widest - n) / 2) * step, -cell.line * step)
    end
end

function Cell.Range(cell, inRange, missing)
    local alpha = missing and inRange == 0 and St.BUFF_RANGE_DIM or 1
    if cell.rangeAlpha ~= alpha then
        cell.icon:SetAlpha(alpha)
        cell.rangeAlpha = alpha
    end
    if missing and (cell.rangeIn ~= inRange or cell.rangeMissing ~= missing) then
        cell.count:SetFormattedText(RANGE_COUNT, inRange, missing)
    end
    cell.rangeIn, cell.rangeMissing = inRange, missing
end
