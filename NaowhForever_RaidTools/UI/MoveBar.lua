-- MoveBar.lua: the bar across the top of the screen during Size and Move: which kinds of reminder to show, and Save and Exit.
local ns = _G.NaowhForever

local T = ns.THEME
local RT = ns.RaidTools
local W = RT.UI
local Display = RT.Display

local KINDS = { { kind = "Text", label = "Text" }, { kind = "Bar", label = "Bars" }, { kind = "Icon", label = "Icons" },
    { kind = "Circle", label = "Circles" }, { kind = "Power", label = "Power Bar" } }
local TOP, PAD = 24, 12
local BAR_STRATA = "DIALOG"
local TEXT_TITLE, TEXT_SHOW, TEXT_EXIT = "Size and Move", "Show", "Save and Exit"

local bar, title, show, exit
local toggles = {}

local function Fit()
    local width = PAD * 6 + title:GetStringWidth() + show:GetStringWidth() + exit:GetWidth()
    for _, b in ipairs(toggles) do width = width + W.GAP + b:GetWidth() end
    bar:SetWidth(width)
end

local function Build()
    bar = CreateFrame("Frame", nil, UIParent)
    bar:SetFrameStrata(BAR_STRATA)
    bar:SetPoint("TOP", 0, -TOP)
    bar:SetHeight(W.BUTTON_HEIGHT + PAD * 2)
    bar:EnableMouse(true)
    ns.Solid(bar, "BACKGROUND", T.bg, 1):SetAllPoints()
    ns.Border(bar, T.line)
    title = W.Label(bar, W.TITLE_SIZE, T.fg)
    title:SetPoint("LEFT", PAD, 0)
    title:SetText(TEXT_TITLE)
    show = W.Label(bar, W.SMALL_SIZE, T.muted)
    show:SetPoint("LEFT", title, "RIGHT", PAD * 2, 0)
    show:SetText(TEXT_SHOW)
    local last = show
    for i, entry in ipairs(KINDS) do
        local b = W.Button(bar, entry.label, false, function()
            Display.ShowKind(entry.kind, not Display.KindShown(entry.kind))
        end)
        b.kind = entry.kind
        b:SetPoint("LEFT", last, "RIGHT", i == 1 and PAD or W.GAP, 0)
        toggles[i] = b
        last = b
    end
    exit = W.Button(bar, TEXT_EXIT, true, function() Display.Lock() end)
    exit:SetPoint("LEFT", last, "RIGHT", PAD * 2, 0)
end

local function OnUnlocked(on)
    if not on then
        if bar then bar:Hide() end
        return
    end
    if not bar then Build() end
    for _, b in ipairs(toggles) do W.Choose(b, Display.KindShown(b.kind)) end
    Fit()
    bar:Show()
end

RT.Listen("Unlocked", OnUnlocked)
