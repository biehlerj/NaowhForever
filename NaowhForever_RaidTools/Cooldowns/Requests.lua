-- Requests.lua: the Power Infusion and Innervate popups on a whisper, and their target and request macros.
local ns = _G.NaowhForever

local CD = ns.RaidTools.Cooldowns

local POPUP_W, POPUP_H, ICON, PAD = 340, 86, 52, 14
local TITLE_SIZE, SENDER_SIZE = 22, 14
local SAMPLE_SENDER = "Requester"
local PI_CARD, INNERVATE_CARD = "Raid Tools/Requests:pi", "Raid Tools/Requests:innervate"

local REQUESTS = {
    { store = "pi", spell = 10060, name = "Power Infusion", short = "PI", from = "priest",
        castMacro = "PRT PI", requestMacro = "PRT PI ME", word = "pi",
        targetCommand = "pi", requestCommand = "req" },
    { store = "innervate", spell = 29166, name = "Innervate", short = "Innervate", from = "druid",
        castMacro = "PRT INN", requestMacro = "PRT INN ME", word = "inn",
        targetCommand = "inn", requestCommand = "reqinn" },
}

local function WriteMacro(name, icon, body)
    local index = GetMacroIndexByName(name)
    if index > 0 then
        EditMacro(index, name, icon, body)
        return true
    end
    local _, perCharacter = GetNumMacros()
    if perCharacter >= 30 then
        CD.Print("no free character macro slot for " .. name)
        return false
    end
    CreateMacro(name, icon, body, true)
    return true
end

function CD.TargetName()
    if not UnitIsPlayer("target") then return nil end
    local name, realm = UnitName("target")
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

local function SetName(store, key, arg, what)
    store = CD.SettingsStore(store)
    if arg == "clear" then
        store.Set(key, "")
        CD.Print(what .. " cleared")
        return
    end
    local name = arg ~= "" and arg or CD.TargetName()
    if not name then
        CD.Print("target a player or give a name")
        return
    end
    store.Set(key, name)
    CD.Print(what .. " set to " .. name)
end

local function Requester(r)
    local db
    local popup
    local hideTimer
    local macroPending

    local function SpellName()
        return C_Spell.GetSpellName(r.spell) or r.name
    end

    local function Ready()
        if not C_SpellBook.IsSpellKnown(r.spell) then return false end
        local info = C_Spell.GetSpellCooldown(r.spell)
        if CD.IsSecret(info) then return true end
        if info == nil then return false end
        if CD.IsSecret(info.isActive) or CD.IsSecret(info.isOnGCD) then return true end
        return not info.isActive or info.isOnGCD
    end

    local function UpdateMacros(key)
        if InCombatLockdown() then
            macroPending = true
            return
        end
        macroPending = nil
        local icon = C_Spell.GetSpellTexture(r.spell)
        if (key == nil or key == "target") and db.target ~= "" and C_SpellBook.IsSpellKnown(r.spell) then
            local body = ("#showtooltip %s\n/cast [@%s,help,nodead][] %s"):format(SpellName(), db.target, SpellName())
            if WriteMacro(r.castMacro, icon, body) and key then
                CD.Print(('macro "%s" now casts on %s'):format(r.castMacro, db.target))
            end
        end
        local from = db[r.from]
        if (key == nil or key == r.from) and from ~= "" then
            if WriteMacro(r.requestMacro, icon, "/w " .. from .. " " .. r.short) and key then
                CD.Print(('macro "%s" now whispers %s'):format(r.requestMacro, from))
            end
        end
    end

    local function Hide()
        if hideTimer then
            hideTimer:Cancel()
            hideTimer = nil
        end
        if popup and not CD.IsUnlocked(r.store) then popup:Hide() end
    end

    local function CreatePopup()
        local T, font = ns.THEME, CD.Media.Font("")
        popup = CreateFrame("Frame", nil, UIParent)
        popup:SetSize(POPUP_W, POPUP_H)
        popup:SetFrameStrata("HIGH")
        popup:SetClampedToScreen(true)
        popup:SetMovable(true)
        local back = popup:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, 0.9)
        CD.Border(popup)
        if r.store == "pi" then
            popup.mover = ns.UI.AttachMover(popup, r.name, CD.SavePosition(r.store), CD.REQUESTS_PAGE, PI_CARD)
        else
            popup.mover = ns.UI.AttachMover(popup, r.name, CD.SavePosition(r.store), CD.REQUESTS_PAGE, INNERVATE_CARD)
        end

        popup.icon = popup:CreateTexture(nil, "ARTWORK")
        popup.icon:SetSize(ICON, ICON)
        popup.icon:SetPoint("LEFT", PAD, 0)
        popup.icon:SetTexture(C_Spell.GetSpellTexture(r.spell))

        popup.title = popup:CreateFontString(nil, "OVERLAY")
        popup.title:SetFont(font, TITLE_SIZE, "OUTLINE")
        popup.title:SetTextColor(T.accent.r, T.accent.g, T.accent.b)
        popup.title:SetPoint("TOPLEFT", popup.icon, "TOPRIGHT", PAD, 0)
        popup.title:SetPoint("RIGHT", -PAD, 0)
        popup.title:SetJustifyH("LEFT")

        popup.sender = popup:CreateFontString(nil, "OVERLAY")
        popup.sender:SetFont(font, SENDER_SIZE, "OUTLINE")
        popup.sender:SetTextColor(T.fg.r, T.fg.g, T.fg.b)
        popup.sender:SetPoint("TOPLEFT", popup.title, "BOTTOMLEFT", 0, -6)
        popup.sender:SetJustifyH("LEFT")

        CD.Place(popup, r.store)
        popup:Hide()
    end

    local function Fill(sender)
        if not popup then CreatePopup() end
        local cfg = CD.Settings()[r.store]
        popup.title:SetText(cfg.target ~= "" and (r.short .. ": " .. cfg.target) or (r.short .. " requested"))
        popup.sender:SetText(sender)
        popup:Show()
    end

    local function Show(sender)
        Fill(sender)
        local cfg = CD.Settings()[r.store]
        if cfg.sound then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
        if hideTimer then hideTimer:Cancel() end
        hideTimer = C_Timer.NewTimer(cfg.showTime, Hide)
    end

    local function IsRequest(sender, text)
        if CD.IsSecret(text) or CD.IsSecret(sender) then return true end
        sender = Ambiguate(sender, "none")
        if not (UnitInRaid(sender) or UnitInParty(sender)) then return false end
        text = " " .. text:lower() .. " "
        return text:find("%f[%w]" .. r.word .. "%f[%W]") ~= nil or text:find(r.name:lower(), 1, true) ~= nil
    end

    local events = CreateFrame("Frame")
    events:SetScript("OnEvent", function(_, event, text, sender)
        if event == "PLAYER_REGEN_ENABLED" then
            if macroPending then UpdateMacros() end
        elseif event == "SPELL_UPDATE_COOLDOWN" then
            if popup and popup:IsShown() and not Ready() then Hide() end
        elseif IsInGroup() and Ready() and IsRequest(sender, text) then
            Show(sender)
        end
    end)

    local WHISPERS = { "CHAT_MSG_WHISPER", "SPELL_UPDATE_COOLDOWN" }

    local function RegisterEvents()
        local listen = db.enabled and C_SpellBook.IsSpellKnown(r.spell)
        for _, event in ipairs(WHISPERS) do
            if listen then events:RegisterEvent(event) else events:UnregisterEvent(event) end
        end
        if not listen then Hide() end
    end

    local spells = CreateFrame("Frame")
    spells:SetScript("OnEvent", RegisterEvents)
    CD.OnReady(function()
        db = CD.Settings()[r.store]
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        spells:RegisterEvent("SPELLS_CHANGED")
        RegisterEvents()
        UpdateMacros()
    end)

    CD.Listen("SettingsChanged", function(store, key)
        if store ~= r.store or not db then return end
        if key == "target" or key == r.from then UpdateMacros(key) end
        RegisterEvents()
    end)

    CD.Listen("Unlocked", function()
        local on = CD.IsUnlocked(r.store)
        if on and not hideTimer then
            Fill(SAMPLE_SENDER)
        elseif not on and popup and not hideTimer then
            popup:Hide()
        end
        if popup then
            CD.Place(popup, r.store)
            popup.mover:SetShown(on)
        end
    end)

    table.insert(CD.tests, function() Show(SAMPLE_SENDER) end)

    CD.commands[r.targetCommand] = function(arg)
        if arg == "test" then
            Show(SAMPLE_SENDER)
            return
        end
        SetName(r.store, "target", arg, r.short .. " target")
    end

    CD.commands[r.requestCommand] = function(arg)
        SetName(r.store, r.from, arg, r.short .. " " .. r.from)
    end

    CD.help[#CD.help + 1] = ("/prt %s <name> | clear | test - (%s) set your %s target; no name uses your target")
        :format(r.targetCommand, r.from, r.short)
    CD.help[#CD.help + 1] = ("/prt %s <%s> | clear - set the %s your request macro whispers")
        :format(r.requestCommand, r.from, r.from)
end

CD.REQUESTS = REQUESTS
for _, r in ipairs(REQUESTS) do Requester(r) end
