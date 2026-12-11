-- SettingsPage.lua: Raid Tools' settings pages, declared as cards: placing the reminders, Naowh's presets, speech, the four reminder looks, the Encounter Power Bar, the Raid Role Check, sharing with the raid, the boss bars, the marker bar, the Raid List, and the boss debuff icons.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings
local RaidList = RT.RaidList

local Settings = ns.Shared and ns.Shared.Settings
if not Settings then return end
local Group, Look = Settings.Group, Settings.Look

local OFF = "Turn on Raid Tools"
local SIZE_RANGE = { 8, 64, 1 }
local VOLUME_RANGE, RATE_RANGE = { 0, 100, 1 }, { -10, 10, 1 }
local SPACING_RANGE = { 0, 40, 1 }
local BAR_WIDTH_RANGE, BAR_HEIGHT_RANGE = { 120, 600, 1 }, { 14, 60, 1 }
local ICON_RANGE, CIRCLE_RANGE = { 24, 128, 1 }, { 32, 160, 1 }
local MARKER_RANGE, MARKER_SPACING_RANGE = { 16, 48, 1 }, { 0, 16, 1 }
local PULL_RANGE = { 3, 30, 1 }
local DEBUFF_MAX_RANGE = { 1, 10, 1 }
local X_RANGE, Y_RANGE = { -2600, 2600, 1 }, { -900, 900, 1 }
local TEXT_OFFSET_RANGE = { -100, 100, 1 }
local VOICE = { { naowh = "Naowh", tts = "Text-to-speech" }, { "naowh", "tts" } }
local GROW_LIST = { { down = "Down", up = "Up" }, { "down", "up" } }
local GROW_ICONS = { { right = "Right", left = "Left", down = "Down", up = "Up" }, { "right", "left", "down", "up" } }
local SHAPE = { { ring = "Ring", disc = "Disc" }, { "ring", "disc" } }
local NEEDS_LIST = "Needs Raid List"
local NEEDS_BOSS_DEBUFFS, NEEDS_TANK_DEBUFFS = "Needs Boss Debuffs on Me", "Needs Tank Debuffs"
local NEEDS_BARS = "Needs Boss Bars"
local EMPH_RANGE = { 3, 30, 1 }
local TEXT_PROBE_TITLE = "Fight Probe"
local TEXT_PROBE_EMPTY = "Nothing recorded yet. Turn on the probe and pull a boss."
local TEXT_PROBE_CLEAR = "Clear every fight the probe has recorded?"
local NEEDS_POWER, NEEDS_ROLE = "Needs Encounter Power Bar", "Needs Raid Role Check"
local ORDER = { move = 5, presets = 7, speech = 10, text = 20, bar = 30, icon = 40, circle = 50, power = 52,
    roleCheck = 55, probe = 60, bossBar = 10, bossEmph = 20 }

local function On() return RT.On() end
local function Needs(key) return function() return RT.On() and S.Get(key) == true end end
local function HasPresets() return RT.On() and RT.Alerts.HasPresets() end

local function RestorePresets()
    local count = RT.Alerts.RestorePresets()
    RT.Print(count == 0 and "Every preset is already in your reminders."
        or ("%d preset reminder%s put back."):format(count, count == 1 and "" or "s"))
end

local function TextLook(prefix, needs, why)
    return Look(prefix, { text = true, size = SIZE_RANGE, needs = needs or On, why = why or OFF })
end

local function Offset(prefix, axis, needs, why)
    local key = prefix .. "Pos"
    return { key = key, field = axis, label = axis == "x" and "X Offset" or "Y Offset",
        slider = axis == "x" and X_RANGE or Y_RANGE, needs = needs or On, why = why or OFF,
        get = function() return math.floor(S.Get(key)[axis] + 0.5) end,
        set = function(v)
            local pos = CopyTable(S.Get(key))
            pos[axis] = v
            S.Set(key, pos)
        end }
end

local function BossLook(prefix)
    local needs = Needs("bossBars")
    local rows = {
        Group("Size"),
        { key = prefix .. "Width", label = "Width", slider = BAR_WIDTH_RANGE, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "Height", label = "Height", slider = BAR_HEIGHT_RANGE, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "Spacing", label = "Spacing", slider = SPACING_RANGE, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "Grow", label = "Grow", choice = GROW_LIST, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "Color", label = "Bar Color", colour = true, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "TextColor", label = "Text Color", colour = true, needs = needs, why = NEEDS_BARS },
        TextLook(prefix, needs, NEEDS_BARS),
        { key = prefix .. "TextX", label = "Text X Offset", slider = TEXT_OFFSET_RANGE, needs = needs, why = NEEDS_BARS },
        { key = prefix .. "TextY", label = "Text Y Offset", slider = TEXT_OFFSET_RANGE, needs = needs, why = NEEDS_BARS },
        Look(prefix, { bar = "Naowh Gradient", needs = needs, why = NEEDS_BARS }),
        Group("Position"),
        Offset(prefix, "x", needs, NEEDS_BARS),
        Offset(prefix, "y", needs, NEEDS_BARS),
    }
    local flat = {}
    for _, row in ipairs(rows) do
        if row[1] then
            for _, inner in ipairs(row) do flat[#flat + 1] = inner end
        else
            flat[#flat + 1] = row
        end
    end
    return flat
end

if not RT.STANDALONE_ON then
    local page = Settings.Page(RT.PAGE, S)

    page:Card({
        id = "move", name = "Size and Move", order = ORDER.move,
        help = "Places the reminders on screen, apart from the HUD Editor.",
        rows = {
            { label = "Place the Reminders", buttonText = "Move", button = function() RT.Display.Unlock() end,
              needs = On, why = OFF },
            { key = "decimals", label = "Tenths of a Second", toggle = true, needs = On, why = OFF,
              help = "Countdowns under 3 seconds show tenths, like 2.4. Also used by Taunt Alerts." },
        },
    })

    page:Card({
        id = "presets", name = "Naowh's Presets", order = ORDER.presets,
        help = "Naowh's boss reminders come with the addon and are added to yours. Change or delete them freely: "
            .. "a changed one is left as you made it when a new version comes out.",
        rows = {
            { label = "Put Deleted Presets Back", buttonText = "Restore", button = RestorePresets,
              needs = HasPresets, why = "No presets yet" },
        },
    })

    page:Card({
        id = "speech", name = "Speech", order = ORDER.speech, switch = "ttsOn",
        help = "Reminders set to TTS read their words aloud as they come up.",
        rows = {
            { key = "ttsVolume", label = "Volume", slider = VOLUME_RANGE, needs = Needs("ttsOn"), why = "Needs Speech" },
            { key = "ttsRate", label = "Speed", slider = RATE_RANGE, needs = Needs("ttsOn"), why = "Needs Speech" },
            { key = "countVoice", label = "Countdown Voice", choice = VOICE, needs = On, why = OFF,
              help = "Naowh needs NaowhUI_Media; without it the countdown is spoken." },
            { key = "showSpellName", label = "Spell Name When Blank", toggle = true, needs = On, why = OFF,
              help = "A reminder with no text of its own shows its spell's name." },
        },
    })

    page:Card({
        id = "text", name = "Text Reminders", order = ORDER.text,
        help = "Reminders shown as words in the middle of the screen. Place them with Size and Move.",
        rows = {
            { key = "textColor", label = "Color", colour = true, needs = On, why = OFF },
            { key = "textSpacing", label = "Spacing", slider = SPACING_RANGE, needs = On, why = OFF },
            { key = "textGrow", label = "Grow", choice = GROW_LIST, needs = On, why = OFF },
            TextLook("text"),
            Look("text", { background = "card", needs = On, why = OFF }),
            Group("Position"),
            Offset("text", "x"),
            Offset("text", "y"),
        },
    })

    page:Card({
        id = "bar", name = "Bar Reminders", order = ORDER.bar,
        help = "Reminders shown as bars that empty as the moment comes. Place them with Size and Move.",
        rows = {
            Group("Size"),
            { key = "barWidth", label = "Width", slider = BAR_WIDTH_RANGE, needs = On, why = OFF },
            { key = "barHeight", label = "Height", slider = BAR_HEIGHT_RANGE, needs = On, why = OFF },
            { key = "barSpacing", label = "Spacing", slider = SPACING_RANGE, needs = On, why = OFF },
            { key = "barGrow", label = "Grow", choice = GROW_LIST, needs = On, why = OFF },
            { key = "barColor", label = "Bar Color", colour = true, needs = On, why = OFF },
            { key = "barTextColor", label = "Text Color", colour = true, needs = On, why = OFF },
            TextLook("bar"),
            { key = "barTextX", label = "Text X Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            { key = "barTextY", label = "Text Y Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            Look("bar", { bar = "Naowh Gradient", needs = On, why = OFF }),
            Group("Position"),
            Offset("bar", "x"),
            Offset("bar", "y"),
        },
    })

    page:Card({
        id = "icon", name = "Icon Reminders", order = ORDER.icon,
        help = "Reminders shown as the spell's icon with a cooldown swipe. Place them with Size and Move.",
        rows = {
            Group("Size"),
            { key = "iconSize", label = "Size", slider = ICON_RANGE, needs = On, why = OFF },
            { key = "iconSpacing", label = "Spacing", slider = SPACING_RANGE, needs = On, why = OFF },
            { key = "iconGrow", label = "Grow", choice = GROW_ICONS, needs = On, why = OFF },
            { key = "iconTimer", label = "Show Timer", toggle = true, needs = On, why = OFF },
            { key = "iconSwipe", label = "Show Swipe", toggle = true, needs = On, why = OFF },
            { key = "iconTimerSize", label = "Timer Size", slider = SIZE_RANGE, needs = Needs("iconTimer"),
              why = "Needs Show Timer" },
            TextLook("icon"),
            { key = "iconTextX", label = "Text X Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            { key = "iconTextY", label = "Text Y Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            Group("Position"),
            Offset("icon", "x"),
            Offset("icon", "y"),
        },
    })

    page:Card({
        id = "circle", name = "Circle Reminders", order = ORDER.circle,
        help = "Reminders shown as a ring that fills as the moment comes. Place them with Size and Move.",
        rows = {
            Group("Size"),
            { key = "circleSize", label = "Size", slider = CIRCLE_RANGE, needs = On, why = OFF },
            { key = "circleShape", label = "Shape", choice = SHAPE, needs = On, why = OFF },
            { key = "circleColor", label = "Color", colour = true, needs = On, why = OFF },
            { key = "circleBack", label = "Show Background", toggle = true, needs = On, why = OFF },
            { key = "circleTimer", label = "Show Timer", toggle = true, needs = On, why = OFF },
            { key = "circleTimerSize", label = "Timer Size", slider = SIZE_RANGE, needs = Needs("circleTimer"),
              why = "Needs Show Timer" },
            TextLook("circle"),
            { key = "circleTextX", label = "Text X Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            { key = "circleTextY", label = "Text Y Offset", slider = TEXT_OFFSET_RANGE, needs = On, why = OFF },
            Group("Position"),
            Offset("circle", "x"),
            Offset("circle", "y"),
        },
    })

    page:Card({
        id = "power", name = "Encounter Power Bar", order = ORDER.power, switch = "powerBar",
        help = "In raids, shows a boss fight's extra power bar as a bar you can move, in the Bar Reminders' look.",
        rows = {
            { label = "Place the Bar", buttonText = "Move", button = function() RT.Display.Unlock() end,
              needs = Needs("powerBar"), why = NEEDS_POWER },
            Group("Position"),
            Offset("power", "x"),
            Offset("power", "y"),
        },
    })

    page:Card({
        id = "roleCheck", name = "Raid Role Check", order = ORDER.roleCheck, switch = "roleCheck",
        help = "Says your raid role and shows the raid's difficulty as you enter a raid, and warns you when you have no role.",
        rows = {
            { label = "Check Your Role", buttonText = "Check", button = function() RT.RoleCheck.Say() end,
              needs = Needs("roleCheck"), why = NEEDS_ROLE },
            { key = "roleCheckDifficulty", label = "Show Raid Difficulty", toggle = true, needs = Needs("roleCheck"),
              why = NEEDS_ROLE, help = "Shows the raid's difficulty on screen as you enter a raid." },
        },
    })

    page:Card({
        id = "probe", name = "Fight Probe", order = ORDER.probe, switch = "probe",
        help = "Records each boss fight: its encounter ID and name, then the yells, emotes, boss casts and "
            .. "timeline events with their times from the pull. Send the log to Naowh so reminders can be built "
            .. "for that boss. Off unless you turn it on.",
        rows = {
            { label = "Recorded Fights", buttonText = "Show", needs = Needs("probe"), why = "Needs Fight Probe",
              button = function()
                  local text = RT.Probe.Text()
                  ns.ShowCopyBox(TEXT_PROBE_TITLE, text ~= "" and text or TEXT_PROBE_EMPTY)
              end },
            { label = "Clear the Log", buttonText = "Clear", needs = Needs("probe"), why = "Needs Fight Probe",
              button = function() ns.Confirm(TEXT_PROBE_CLEAR, RT.Probe.Clear) end },
        },
    })

    local bosses = Settings.Page(RT.BOSS_PAGE, S)

    bosses:Card({
        id = "bossBar", name = "Boss Bars", order = ORDER.bossBar, switch = "bossBars",
        help = "The game's boss timeline as bars of your own, in raids.",
        rows = {
            { label = "Place the Bars", buttonText = "Move", button = function() RT.Display.Unlock() end,
              needs = Needs("bossBars"), why = NEEDS_BARS },
            { label = "Try the Bars", buttonText = "Test", button = function() RT.BossBars.Test() end,
              needs = Needs("bossBars"), why = NEEDS_BARS, help = "Plays the game's sample boss timeline." },
            { key = "bossBarsHideGame", label = "Hide the Game's Timeline", toggle = true, needs = Needs("bossBars"),
              why = NEEDS_BARS, help = "Hides the game's own boss timeline while the bars show." },
            BossLook("bossBar"),
        },
    })

    bosses:Card({
        id = "bossEmph", name = "Emphasized Boss Bars", order = ORDER.bossEmph,
        help = "A boss bar moves here, bigger, in its last seconds. Place them with Size and Move.",
        rows = {
            { key = "bossEmphAt", label = "Move It At", slider = EMPH_RANGE, unit = "s", needs = Needs("bossBars"),
              why = NEEDS_BARS },
            BossLook("bossEmph"),
        },
    })

    Settings.Page(RT.MARKERS_PAGE, S):Card({
        id = "markerBar", name = "Marker Bar", switch = "markerBar",
        help = "A bar of raid target and world markers, with Ready Check and Pull Timer buttons. In a raid it "
            .. "needs the leader or an assistant. Place it in the HUD Editor.",
        rows = {
            { key = "markerBarShow", label = "Show", choice = RT.Markers.SHOW, needs = Needs("markerBar"),
              why = "Needs Marker Bar" },
            { key = "markerBarSize", label = "Button Size", slider = MARKER_RANGE, needs = Needs("markerBar"),
              why = "Needs Marker Bar" },
            { key = "markerBarSpacing", label = "Spacing", slider = MARKER_SPACING_RANGE, needs = Needs("markerBar"),
              why = "Needs Marker Bar" },
            { key = "markerBarButtons", label = "Ready Check and Pull", toggle = true, needs = Needs("markerBar"),
              why = "Needs Marker Bar" },
            { key = "markerBarPull", label = "Pull Timer", slider = PULL_RANGE, unit = "s",
              needs = Needs("markerBarButtons"), why = "Needs Ready Check and Pull" },
            Look("markerBar", { background = "card", needs = Needs("markerBar"), why = "Needs Marker Bar" }),
        },
    })

    local debuffs = Settings.Page(RT.DEBUFFS_PAGE, S)
    local bossOn, tankOn = Needs("bossDebuffs"), Needs("tankDebuffs")

    debuffs:Card({
        id = "bossDebuff", name = "Boss Debuffs on Me", order = 10, switch = "bossDebuffs",
        help = "Icons for the boss debuffs on you, in raids.",
        rows = {
            { label = "Place the Icons", buttonText = "Move", button = function() RT.Display.Unlock() end,
              needs = bossOn, why = NEEDS_BOSS_DEBUFFS },
            Group("Size"),
            { key = "bossDebuffSize", label = "Size", slider = ICON_RANGE, needs = bossOn, why = NEEDS_BOSS_DEBUFFS },
            { key = "bossDebuffSpacing", label = "Spacing", slider = SPACING_RANGE, needs = bossOn,
              why = NEEDS_BOSS_DEBUFFS },
            { key = "bossDebuffMax", label = "Max Icons", slider = DEBUFF_MAX_RANGE, needs = bossOn,
              why = NEEDS_BOSS_DEBUFFS },
            { key = "bossDebuffGrow", label = "Grow", choice = GROW_ICONS, needs = bossOn, why = NEEDS_BOSS_DEBUFFS },
            Group("Position"),
            Offset("bossDebuff", "x", bossOn, NEEDS_BOSS_DEBUFFS),
            Offset("bossDebuff", "y", bossOn, NEEDS_BOSS_DEBUFFS),
        },
    })

    debuffs:Card({
        id = "tankDebuff", name = "Tank Debuffs", order = 20, switch = "tankDebuffs",
        help = "Tanks see the boss debuffs on themselves and the other tanks side by side, in raids.",
        rows = {
            { label = "Place the Icons", buttonText = "Move", button = function() RT.Display.Unlock() end,
              needs = tankOn, why = NEEDS_TANK_DEBUFFS },
            Group("Size"),
            { key = "tankDebuffSize", label = "Size", slider = ICON_RANGE, needs = tankOn, why = NEEDS_TANK_DEBUFFS },
            { key = "tankDebuffSpacing", label = "Spacing", slider = SPACING_RANGE, needs = tankOn,
              why = NEEDS_TANK_DEBUFFS },
            { key = "tankDebuffMax", label = "Max Icons", slider = DEBUFF_MAX_RANGE, needs = tankOn,
              why = NEEDS_TANK_DEBUFFS },
            Group("Position"),
            Offset("tankDebuff", "x", tankOn, NEEDS_TANK_DEBUFFS),
            Offset("tankDebuff", "y", tankOn, NEEDS_TANK_DEBUFFS),
        },
    })

    Settings.Page(RT.LIST_PAGE, S):Card({
        id = "raidList", name = "Raid List", switch = "raidList",
        help = "A shopping list of your raid consumables, counted in your bags and bank (/nf raidlist).",
        rows = {
            { key = "raidListOpen", label = "Open It", choice = RaidList.OPEN, needs = RaidList.On, why = NEEDS_LIST },
            { label = "Open the List", buttonText = "Open", button = RaidList.Show, needs = RaidList.On,
              why = NEEDS_LIST },
            { label = "Put the Preset Back", buttonText = "Reset", button = RaidList.ResetToPreset,
              needs = RaidList.On, why = NEEDS_LIST },
        },
    })
end
