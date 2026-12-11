-- Display.lua: the reminders on screen (text, bars, icons, circles), their speech, sounds and raid frame glows, and Size and Move, where they are placed apart from the HUD Editor.
local ns = _G.NaowhForever

local GetTime = GetTime
local ceil = math.ceil

local T = ns.THEME
local UI = ns.UI
local Parts = ns.Shared.Parts
local Settings = ns.Shared.Settings
local RT = ns.RaidTools
local S = RT.Settings

local MARKER = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t"
local MARKERS = { star = 1, circle = 2, diamond = 3, triangle = 4, moon = 5, square = 6, cross = 7, skull = 8 }
local BAR_TEXTURE = ns.MEDIA .. "NaowhGradient.tga"
local SHAPES = { ring = ns.MEDIA .. "circle_ring.tga", disc = ns.MEDIA .. "circle_mask.tga" }
local GO = { r = 1, g = 0.784, b = 0.239 }
local GO_INK = { r = 0.141, g = 0.102, b = 0 }
local BLACK = { r = 0, g = 0, b = 0 }
local SOUND_CHANNEL = "Master"
local NAOWH_NUMBER = "Interface\\AddOns\\NaowhUI_Media\\Shared\\Sounds\\%d%s.ogg"
local NAOWH_MEDIA = "NaowhUI_Media"
local ASIAN = { koKR = true, zhCN = true, zhTW = true }
local NAOWH_COUNT_MAX = 10

local TEXT_WIDTH = 400
local BAR_EDGE, BAR_INSET, BAR_BACK_ALPHA = 6, 10, 0.9
local ICON_CROP = 0.08
local NAME_GAP = 3
local DECIMALS_UNDER = 3
local GO_UNDER = 0.5
local RING_BACK_ALPHA = 0.6
local TICK_WIDTH, TICK_ALPHA = 2, 0.8
local GLOW_SIZE, GLOW_LEVEL = 2, 10
local GLOW_COLOUR = { r = 0.078, g = 0.961, b = 0.341 }
local PREVIEW_LOOP = 8
local HANDLE_HEIGHT, HANDLE_MIN_WIDTH, HANDLE_TEXT, HANDLE_FILL = 22, 150, 12, 0.85
local EDIT_WIDTH, EDIT_GAP = 44, 2
local EDIT_HEIGHT, EDIT_PANEL_GAP = 420, 8
local TEXT_EDIT = "Edit"
local RAID_FRAMES, RAID_GROUPS, GROUP_SIZE = 40, 8, 5
local POWER_TEXT = "%d / %d"

local KINDS = { "Text", "Bar", "Icon", "Circle" }
local MOVERS = { "Text", "Bar", "Icon", "Circle", "Power", "BossBar", "BossEmph" }
local PREFIX = { Text = "text", Bar = "bar", Icon = "icon", Circle = "circle", Power = "power", BossBar = "bossBar",
    BossEmph = "bossEmph" }
local MOVER_LABEL = { Text = "Text Reminders", Bar = "Bar Reminders", Icon = "Icon Reminders",
    Circle = "Circle Reminders", Power = "Encounter Power Bar", BossBar = "Boss Bars", BossEmph = "Emphasized Boss Bars" }
local BOSS = { BossBar = true, BossEmph = true }
local PREVIEW = {
    { text = "Personals", display = "Text" },
    { text = "Stack on {cross}", display = "Text", offset = 1.5 },
    { text = "Breath", display = "Bar" },
    { text = "Dodge", display = "Bar", offset = 2 },
    { text = "Shield Wall", display = "Icon", spellID = 871 },
    { text = "Barkskin", display = "Icon", spellID = 22812, offset = 2 },
    { text = "Soak", display = "Circle" },
}
local SAMPLE = {
    Text = { textFontSize = 24 },
    Bar = { barWidth = 300, barHeight = 24, barFontSize = 13 },
    Icon = { iconSize = 44, iconFontSize = 12, iconTimerSize = 16 },
    Circle = { circleSize = 56, circleFontSize = 12, circleTimerSize = 16 },
}

local root
local anchors, pools, active = {}, {}, {}
local pages = {}
local glows = {}
local unlocked = false
local previewTimer, editPanel
local stashed = false

local Display = {}
RT.Display = Display

local function Plain(text)
    return (text:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("{.-}", ""))
end

local function Marked(text)
    return (text:gsub("{(%w+)}", function(name)
        local index = MARKERS[name] or tonumber(name:match("^rt([1-8])$"))
        if index then return MARKER:format(index) end
    end))
end

local function Speak(text)
    if not S.Get("ttsOn") or text == "" then return end
    local voices = C_VoiceChat.GetTtsVoices()
    local voice = voices and voices[1] and voices[1].voiceID
    if not voice then return end
    C_VoiceChat.SpeakText(voice, text, S.Get("ttsRate"), S.Get("ttsVolume"), true)
end

local function Count(n)
    if S.Get("countVoice") == "naowh" and n <= NAOWH_COUNT_MAX and C_AddOns.IsAddOnLoaded(NAOWH_MEDIA) then
        PlaySoundFile(NAOWH_NUMBER:format(n, ASIAN[GetLocale()] and "Asia" or ""), SOUND_CHANNEL)
    else
        Speak(tostring(n))
    end
end

local function Remaining(seconds, hide)
    if hide then return "" end
    if seconds <= 0 then return "0" end
    if seconds < DECIMALS_UNDER and S.Get("decimals") then return ("%.1f"):format(seconds) end
    return tostring(ceil(seconds))
end

local function SoundPath(key)
    return key and UI.SoundPathFor(key)
end

function Display.PlaySound(key)
    UI._PlayLSMSound(SoundPath(key))
end

local function Get(style, key)
    local v = style and style[key]
    if v == nil then return S.Get(key) end
    return v
end

local build = {}

function build.Text(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.label = f:CreateFontString(nil, "OVERLAY")
    f.label:SetPoint("CENTER")
    f.back = Parts.HudBackdrop(f)
    function f:Style(style)
        local size = Get(style, "textFontSize")
        self:SetSize(TEXT_WIDTH, size)
        Parts.HudFont(self.label, Get(style, "textFont"), size, Get(style, "textOutline"), Get(style, "textBackground"))
        self.back:SetMode(Get(style, "textBackground"))
        self.stepY = size + Get(style, "textSpacing")
    end
    function f:Paint(item, left, style)
        self.label:SetText(item.text .. " " .. Remaining(left, item.hideTimer))
        local c = item.ink or item.colour or Get(style, "textColor")
        self.label:SetTextColor(c.r, c.g, c.b, c.a or 1)
    end
    return f
end

function build.Bar(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    ns.Border(f, BLACK)
    f.fill = CreateFrame("StatusBar", nil, f)
    f.fill:SetPoint("TOPLEFT", BAR_EDGE, 0)
    f.fill:SetPoint("BOTTOMRIGHT")
    f.edge = f:CreateTexture(nil, "ARTWORK")
    f.edge:SetPoint("TOPLEFT")
    f.edge:SetPoint("BOTTOMLEFT")
    f.edge:SetWidth(BAR_EDGE)
    f.edge:SetColorTexture(GO.r, GO.g, GO.b)
    f.name = f.fill:CreateFontString(nil, "OVERLAY")
    f.time = f.fill:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("RIGHT", -BAR_INSET, 0)
    f.ticks = {}
    function f:Style(style)
        local width = Get(style, "barWidth")
        self.fillWidth = width - BAR_EDGE
        self:SetSize(width, Get(style, "barHeight"))
        self.fill:SetStatusBarTexture(UI.TexturePath(Get(style, "barTexture"), BAR_TEXTURE))
        local font, size, outline = Get(style, "barFont"), Get(style, "barFontSize"), Get(style, "barOutline")
        Parts.HudFont(self.name, font, size, outline)
        Parts.HudFont(self.time, font, size, outline)
        self.name:ClearAllPoints()
        self.name:SetPoint("LEFT", BAR_INSET + Get(style, "barTextX"), Get(style, "barTextY"))
        self.stepY = Get(style, "barHeight") + Get(style, "barSpacing")
    end
    function f:Start(item)
        local ticks = item.ticks or {}
        for i = 1, math.max(#ticks, #self.ticks) do
            local tick = self.ticks[i]
            if not tick and ticks[i] then
                tick = self.fill:CreateTexture(nil, "OVERLAY")
                tick:SetColorTexture(1, 1, 1, TICK_ALPHA)
                tick:SetWidth(TICK_WIDTH)
                self.ticks[i] = tick
            end
            local at = ticks[i]
            tick:SetShown(at ~= nil and at < item.duration)
            if at then
                local x = self.fillWidth * at / item.duration
                tick:ClearAllPoints()
                tick:SetPoint("TOP", self.fill, "TOPLEFT", x, 0)
                tick:SetPoint("BOTTOM", self.fill, "BOTTOMLEFT", x, 0)
            end
        end
    end
    function f:Paint(item, left, style)
        local go = left <= GO_UNDER
        local c = item.colour or Get(style, "barColor")
        local ink = go and GO_INK or item.ink or Get(style, "barTextColor")
        self.back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, go and 0 or BAR_BACK_ALPHA)
        if go then
            self.fill:SetStatusBarColor(GO.r, GO.g, GO.b)
            self.fill:SetMinMaxValues(0, 1)
            self.fill:SetValue(1)
        else
            self.fill:SetStatusBarColor(c.r, c.g, c.b, c.a or 1)
            self.fill:SetMinMaxValues(0, item.duration)
            self.fill:SetValue(left)
        end
        self.name:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetTextColor(ink.r, ink.g, ink.b)
        self.name:SetText(item.text)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    function f:Power(name, low, high, value)
        local c, ink = S.Get("barColor"), S.Get("barTextColor")
        self.back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, BAR_BACK_ALPHA)
        self.fill:SetStatusBarColor(c.r, c.g, c.b, c.a or 1)
        self.fill:SetMinMaxValues(low, high)
        self.fill:SetValue(value)
        self.name:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetTextColor(ink.r, ink.g, ink.b)
        self.name:SetText(name)
        self.time:SetFormattedText(POWER_TEXT, value, high)
    end
    return f
end

function build.Icon(parent)
    local f = CreateFrame("Frame", nil, parent)
    ns.Border(f, BLACK)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    f.swipe = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.swipe:SetAllPoints()
    f.swipe:SetHideCountdownNumbers(true)
    f.time = f.swipe:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("CENTER")
    f.name = f:CreateFontString(nil, "OVERLAY")
    function f:Style(style)
        local size = Get(style, "iconSize")
        self.name:ClearAllPoints()
        self.name:SetPoint("TOP", self, "BOTTOM", Get(style, "iconTextX"), Get(style, "iconTextY") - NAME_GAP)
        self:SetSize(size, size)
        local font, outline = Get(style, "iconFont"), Get(style, "iconOutline")
        Parts.HudFont(self.name, font, Get(style, "iconFontSize"), outline)
        Parts.HudFont(self.time, font, Get(style, "iconTimerSize"), outline)
        self.name:SetTextColor(RT.INK.r, RT.INK.g, RT.INK.b)
        self.time:SetShown(Get(style, "iconTimer"))
        self.showSwipe = Get(style, "iconSwipe")
        self.stepX = size + Get(style, "iconSpacing")
        self.stepY = size + Get(style, "iconSpacing") + Get(style, "iconFontSize") + NAME_GAP
    end
    function f:Start(item)
        self.icon:SetTexture(item.icon or QUESTION_MARK_ICON)
        self.swipe:SetDrawSwipe(self.showSwipe and not item.hideSwipe)
        self.swipe:SetCooldown(item.expires - item.duration, item.duration)
        self.name:SetText(item.text)
        if item.ink then self.name:SetTextColor(item.ink.r, item.ink.g, item.ink.b) end
    end
    function f:Paint(item, left)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    return f
end

function build.Circle(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.swipe = CreateFrame("Cooldown", nil, f)
    f.swipe:SetAllPoints()
    f.swipe:SetHideCountdownNumbers(true)
    f.swipe:SetDrawEdge(false)
    f.swipe:SetDrawBling(false)
    f.time = f.swipe:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("CENTER")
    f.name = f:CreateFontString(nil, "OVERLAY")
    function f:Style(style)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOP", self, "BOTTOM", Get(style, "circleTextX"), Get(style, "circleTextY") - NAME_GAP)
        local size, shape = Get(style, "circleSize"), SHAPES[Get(style, "circleShape")] or SHAPES.ring
        self:SetSize(size, size)
        self.back:SetTexture(shape)
        self.back:SetVertexColor(T.bg.r, T.bg.g, T.bg.b, RING_BACK_ALPHA)
        self.back:SetShown(Get(style, "circleBack"))
        self.swipe:SetSwipeTexture(shape)
        self.stepX, self.stepY = 0, 0
        local font, outline = Get(style, "circleFont"), Get(style, "circleOutline")
        Parts.HudFont(self.name, font, Get(style, "circleFontSize"), outline)
        Parts.HudFont(self.time, font, Get(style, "circleTimerSize"), outline)
        self.name:SetTextColor(RT.INK.r, RT.INK.g, RT.INK.b)
        self.time:SetShown(Get(style, "circleTimer"))
    end
    function f:Start(item)
        self.swipe:SetCooldown(item.expires - item.duration, item.duration)
        self.name:SetText(item.text)
        if item.ink then self.name:SetTextColor(item.ink.r, item.ink.g, item.ink.b) end
    end
    function f:Paint(item, left, style)
        local c = item.colour or Get(style, "circleColor")
        self.swipe:SetSwipeColor(c.r, c.g, c.b)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    return f
end

local function Grow(kind)
    return S.Get(PREFIX[kind] .. "Grow") or "down"
end

local function Place(kind)
    local anchor, list, grow = anchors[kind], active[kind], Grow(kind)
    for i = 1, #list do
        local f = list[i].frame
        local n = i - 1
        f:ClearAllPoints()
        if grow == "right" then
            f:SetPoint("TOPLEFT", anchor, "TOPLEFT", n * f.stepX, 0)
        elseif grow == "left" then
            f:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -n * f.stepX, 0)
        elseif grow == "up" then
            f:SetPoint("BOTTOM", anchor, "BOTTOM", 0, n * f.stepY)
        else
            f:SetPoint("TOP", anchor, "TOP", 0, -n * f.stepY)
        end
    end
end

local function Release(kind, index)
    local item = table.remove(active[kind], index)
    item.frame:Hide()
    table.insert(pools[kind], item.frame)
    Place(kind)
end

local function Busy()
    for i = 1, #KINDS do
        if #active[KINDS[i]] > 0 then return true end
    end
    return false
end

local function OnUpdate()
    local now = GetTime()
    for k = 1, #KINDS do
        local kind = KINDS[k]
        local list = active[kind]
        for i = #list, 1, -1 do
            local item = list[i]
            local left = item.expires - now
            if left <= -item.sticky then
                Release(kind, i)
            else
                if item.speakAt and left <= item.speakAt then
                    item.speakAt = nil
                    if item.sound then UI._PlayLSMSound(item.sound) else Speak(item.speech) end
                end
                if item.countdown and left > 0 and left <= item.countdown then
                    local n = ceil(left)
                    if n ~= item.counted then
                        item.counted = n
                        Count(n)
                    end
                end
                item.frame:Paint(item, left)
            end
        end
    end
    if not Busy() then root:SetScript("OnUpdate", nil) end
end

local function AnchorSize(kind)
    if kind == "Text" then return TEXT_WIDTH, S.Get("textFontSize") end
    if kind == "Bar" or kind == "Power" then return S.Get("barWidth"), S.Get("barHeight") end
    if BOSS[kind] then return S.Get(PREFIX[kind] .. "Width"), S.Get(PREFIX[kind] .. "Height") end
    local size = S.Get(PREFIX[kind] .. "Size")
    return size, size
end

local function PlaceAnchor(kind)
    local anchor, pos = anchors[kind], S.Get(PREFIX[kind] .. "Pos")
    local width, height = AnchorSize(kind)
    anchor:SetSize(width, height)
    anchor.handle:SetWidth(math.max(width, HANDLE_MIN_WIDTH))
    anchor.handle:ClearAllPoints()
    if Grow(kind) == "up" then
        local below = kind == "Icon" and S.Get("iconFontSize") + NAME_GAP or 0
        anchor.handle:SetPoint("TOP", anchor, "BOTTOM", 0, -below)
    else
        anchor.handle:SetPoint("BOTTOM", anchor, "TOP")
    end
    anchor:ClearAllPoints()
    anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function StartDrag(handle)
    anchors[handle.kind]:StartMoving()
end

local function StopDrag(handle)
    local anchor = anchors[handle.kind]
    anchor:StopMovingOrSizing()
    S.Set(PREFIX[handle.kind] .. "Pos", UI.CenterPosition(anchor))
end

local function Handle(anchor, kind)
    local handle = CreateFrame("Frame", nil, anchor)
    handle.kind = kind
    handle:SetHeight(HANDLE_HEIGHT)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", StartDrag)
    handle:SetScript("OnDragStop", StopDrag)
    ns.Solid(handle, "BACKGROUND", T.bg, HANDLE_FILL):SetAllPoints()
    ns.Border(handle, T.accent)
    local label = ns.Font(handle, HANDLE_TEXT)
    label:SetPoint("CENTER")
    label:SetText(MOVER_LABEL[kind])
    local edit = ns.Button(handle, TEXT_EDIT, EDIT_WIDTH, HANDLE_HEIGHT, function() Display.Edit(kind) end)
    edit:SetPoint("LEFT", handle, "RIGHT", EDIT_GAP, 0)
    handle:Hide()
    return handle
end

local function Build()
    if root then return end
    root = CreateFrame("Frame", nil, UIParent)
    root:SetFrameStrata("HIGH")
    for _, kind in ipairs(MOVERS) do
        local anchor = CreateFrame("Frame", nil, root)
        anchor:SetMovable(true)
        anchor:SetClampedToScreen(true)
        anchor.handle = Handle(anchor, kind)
        anchors[kind], pools[kind], active[kind] = anchor, {}, {}
        PlaceAnchor(kind)
    end
end

local function Item(reminder, duration, quiet)
    local hasSpell = reminder.spellID ~= nil
    local spellName = hasSpell and C_Spell.GetSpellName(reminder.spellID)
    local shown = reminder.text or (S.Get("showSpellName") and spellName) or ""
    local item = {
        kind = reminder.display or (hasSpell and "Icon") or "Text",
        text = Marked(shown),
        icon = hasSpell and C_Spell.GetSpellTexture(reminder.spellID) or nil,
        duration = duration,
        expires = GetTime() + duration,
        sticky = reminder.sticky or 0,
        hideTimer = reminder.hideTimer,
        hideSwipe = reminder.hideSwipe,
        ticks = reminder.ticks,
        colour = reminder.colour,
        ink = reminder.ink,
    }
    if quiet then return item end
    local tts = reminder.tts
    item.sound = SoundPath(reminder.sound)
    if tts or item.sound then
        item.speech = type(tts) == "string" and tts or Plain(reminder.text or spellName or "")
        item.speakAt = math.min(reminder.ttsTimer or duration, duration)
    end
    if (reminder.countdown or 0) > 0 then item.countdown = reminder.countdown end
    if reminder.glowUnits then Display.Glow(reminder.glowUnits, reminder.glowColour, duration + item.sticky) end
    return item
end

local function GlowEdges(frame)
    local glow = CreateFrame("Frame", nil, UIParent)
    glow:SetAllPoints(frame)
    glow:SetFrameStrata(frame:GetFrameStrata())
    glow:SetFrameLevel(frame:GetFrameLevel() + GLOW_LEVEL)
    glow.edges = {}
    for e = 1, 4 do glow.edges[e] = glow:CreateTexture(nil, "OVERLAY") end
    local top, bottom, left, right = unpack(glow.edges)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(GLOW_SIZE)
    bottom:SetPoint("BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT")
    bottom:SetHeight(GLOW_SIZE)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(GLOW_SIZE)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(GLOW_SIZE)
    glows[frame] = glow
    return glow
end

local function RaidFrames()
    local frames = {}
    for i = 1, RAID_FRAMES do frames[#frames + 1] = _G["CompactRaidFrame" .. i] end
    for group = 1, RAID_GROUPS do
        for member = 1, GROUP_SIZE do frames[#frames + 1] = _G["CompactRaidGroup" .. group .. "Member" .. member] end
    end
    return frames
end

local function GlowUnits(names)
    local wanted, units = {}, {}
    for _, name in ipairs(names) do wanted[name:lower()] = true end
    for _, m in ipairs(RT.Roster()) do
        if wanted[m.name] or wanted[m.first] then units["raid" .. m.index] = true end
    end
    return units
end

function Display.Glow(names, colour, seconds)
    local units = GlowUnits(names)
    if not next(units) then return end
    local c = colour or GLOW_COLOUR
    for _, frame in ipairs(RaidFrames()) do
        if not frame:IsForbidden() and frame:IsVisible() and units[frame.unit] then
            local glow = glows[frame] or GlowEdges(frame)
            for e = 1, 4 do glow.edges[e]:SetColorTexture(c.r, c.g, c.b) end
            glow:Show()
            if glow.timer then glow.timer:Cancel() end
            glow.timer = C_Timer.NewTimer(seconds, function() glow:Hide() end)
        end
    end
end

function Display.Show(reminder, duration, quiet)
    Build()
    local item = Item(reminder, duration, quiet)
    local kind = item.kind
    if kind == "Circle" and active.Circle[1] then Release(kind, 1) end
    local frame = table.remove(pools[kind]) or build[kind](anchors[kind])
    item.frame = frame
    table.insert(active[kind], item)
    frame:Style()
    if frame.Start then frame:Start(item) end
    frame:Paint(item, duration)
    frame:Show()
    Place(kind)
    root:SetScript("OnUpdate", OnUpdate)
end

function Display.PowerBar()
    Build()
    local f = build.Bar(anchors.Power)
    f:SetPoint("CENTER")
    return f
end

function Display.Clear()
    if not root then return end
    for _, kind in ipairs(KINDS) do
        for i = #active[kind], 1, -1 do Release(kind, i) end
    end
end

local function Restyle()
    if not root then return end
    for _, kind in ipairs(MOVERS) do
        PlaceAnchor(kind)
        for i = 1, #active[kind] do active[kind][i].frame:Style() end
        Place(kind)
    end
end

function Display.Sample(holder, reminder, duration)
    holder.frames = holder.frames or {}
    local function Restart()
        local item = Item(reminder, duration, true)
        local kind = item.kind
        for k, frame in pairs(holder.frames) do frame:SetShown(k == kind) end
        local frame = holder.frames[kind] or build[kind](holder)
        holder.frames[kind] = frame
        item.frame = frame
        frame:Style(SAMPLE[kind])
        if frame.Start then frame:Start(item) end
        frame:ClearAllPoints()
        local below = (kind == "Icon" or kind == "Circle") and (frame.name:GetStringHeight() + NAME_GAP) / 2 or 0
        frame:SetPoint("CENTER", 0, below)
        frame:Show()
        holder.sample = item
    end
    Restart()
    holder:SetScript("OnUpdate", function()
        local item = holder.sample
        local left = item.expires - GetTime()
        if left <= -item.sticky then return Restart() end
        item.frame:Paint(item, math.max(left, 0), SAMPLE[item.kind])
    end)
end

function Display.Anchor(kind)
    Build()
    return anchors[kind]
end

function Display.NewBar(parent)
    return build.Bar(parent)
end

Display.Remaining = Remaining

function Display.KindShown(kind)
    return not RT.Data().moveHidden[kind]
end

local function Preview()
    Display.Clear()
    for _, sample in ipairs(PREVIEW) do
        if Display.KindShown(sample.display) then Display.Show(sample, PREVIEW_LOOP - (sample.offset or 0), true) end
    end
end

local function ShowHandles()
    for _, kind in ipairs(MOVERS) do
        anchors[kind].handle:SetShown(unlocked and Display.KindShown(kind) and (kind ~= "Power" or S.Get("powerBar"))
            and (not BOSS[kind] or S.Get("bossBars")))
    end
end

local function EditView(scroll)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetHeight(1)
    return holder
end

local function Opaque()
    return 1
end

function Display.Edit(kind)
    if not editPanel then
        editPanel = Parts.SidePanel({}, EditView, Opaque)
        editPanel:SetFrameStrata("DIALOG")
    end
    if editPanel:IsShown() and editPanel.kind == kind then return editPanel:Hide() end
    editPanel.kind = kind
    editPanel.title:SetText(MOVER_LABEL[kind])
    local holder = editPanel.view
    local page = pages[kind] or BOSS[kind] and RT.BOSS_PAGE or RT.PAGE
    local only = { all = {}, cards = { [page .. ":" .. PREFIX[kind]] = true } }
    holder:SetHeight(Settings.Render(holder, page, function(h) holder:SetHeight(h + UI.CONTENT_PAD) end, only))
    editPanel:SetHeight(EDIT_HEIGHT)
    editPanel:ClearAllPoints()
    editPanel:SetPoint("TOPLEFT", anchors[kind].handle, "TOPRIGHT", EDIT_WIDTH + EDIT_GAP + EDIT_PANEL_GAP, 0)
    editPanel:Show()
end

function Display.IsUnlocked()
    return unlocked
end

function Display.AddMover(kind, prefix, label, anchor, page)
    PREFIX[kind], MOVER_LABEL[kind], pages[kind], anchors[kind] = prefix, label, page, anchor
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.handle = Handle(anchor, kind)
    anchor.handle:SetWidth(HANDLE_MIN_WIDTH)
    anchor.handle:SetPoint("BOTTOM", anchor, "TOP")
end

function Display.Unlock()
    if unlocked or not RT.On() then return end
    Build()
    unlocked = true
    stashed = ns.StashOptionsWindow()
    ns.SetAnchorGridShown(true)
    ShowHandles()
    Preview()
    previewTimer = C_Timer.NewTicker(PREVIEW_LOOP, Preview)
    RT.Fire("Unlocked", true)
end

function Display.Lock(stay)
    if not unlocked then return end
    unlocked = false
    previewTimer:Cancel()
    ns.SetAnchorGridShown(ns.IsUnlockModeActive())
    ShowHandles()
    if editPanel then editPanel:Hide() end
    Display.Clear()
    RT.Fire("Unlocked", false)
    if stashed and not stay then ns.OpenOptionsWindow() end
    stashed = false
end

function Display.ShowKind(kind, on)
    RT.Data().moveHidden[kind] = not on or nil
    if not unlocked then return end
    ShowHandles()
    Preview()
    RT.Fire("Unlocked", true)
end

local function OnSet(key)
    if key == "enabled" and not RT.On() then
        Display.Lock()
        Display.Clear()
    elseif key == "powerBar" then
        if unlocked then ShowHandles() end
    elseif key == "bossBars" then
        if not unlocked then return end
        ShowHandles()
        RT.Fire("Unlocked", true)
    elseif key:find("^text") or key:find("^bar") or key:find("^icon") or key:find("^circle")
        or key:find("^power") or key:find("^boss") then
        Restyle()
    end
end

hooksecurefunc(S, "Set", OnSet)
ns.OnApply(Restyle)
