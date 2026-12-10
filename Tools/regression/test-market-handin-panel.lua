-- Run with Lua 5.1 from the repository root: The Market's Writs to Hand In panel. Off, it listens for nothing; on,
-- it shows while you carry writs and the auction house is shut, each writ with where its goods are and its quest's time
-- left, your reputation with what they add, and Open Next set to the next writ to open. In combat it changes only its
-- text and waits for combat to end to show, hide or set Open Next; closed, it stays shut until you carry more.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local settings = { writPanel = false }
local ordersOn, combat, ahShown = true, false, false
local held, states, left, timers = {}, {}, {}, {}
local onChange, applies, routed, opened = nil, {}, nil, nil
local stored
local panel, secure, routeButton, rankAfter
local frames = {}

local Methods = {}
function Methods:Show() self.shown = true end
function Methods:Hide() self.shown = false end
function Methods:IsShown() return self.shown end
function Methods:SetShown(on) self.shown = on and true or false end
function Methods:SetScript(name, fn) self.scripts[name] = fn end
function Methods:SetText(text) self.text = text end
function Methods:SetAttribute(key, value)
    assert(not combat, "a secure attribute set in combat")
    self.attrs[key] = value
end
function Methods:GetWidth() return 200 end
function Methods:SetWidth(w) self.width = w end
function Methods:RegisterEvent(e) self.events[e] = true end
function Methods:UnregisterAllEvents() self.events = {} end
local Frame
function Methods:CreateTexture() return Frame() end

function Frame()
    return setmetatable({ shown = true, scripts = {}, attrs = {}, events = {} },
        { __index = function(_, key) return Methods[key] or function() end end })
end

local function Panel(opts)
    local p = Frame()
    p.opts, p.bar = opts, Frame()
    p.bar.text = Frame()
    p.Show = function(self)
        assert(not combat, "the panel shown in combat")
        self.shown = true
    end
    p.Hide = function(self)
        assert(not combat, "the panel hidden in combat")
        self.shown = false
    end
    p.SetRows = function(self, entries) self.entries = entries return #entries * 20 end
    p.Fit = function(self, height)
        assert(not combat, "the panel sized in combat")
        self.fitted = height
    end
    panel = p
    return p
end

local timers2 = {}
local ns = {
    THEME = { accent = { r = 0, g = 0, b = 1 }, fg = {} },
    L = function(text) return text end,
    OnApply = function(fn) applies[#applies + 1] = fn end,
    Solid = function() return Frame() end,
    Button = function(_, text, _, _, onClick)
        local b = Frame()
        b.label, b.click = text, onClick
        if text == "Route" then routeButton = b end
        return b
    end,
    Tooltip = function() end,
    AuctionHouseShown = function() return ahShown end,
    PlaceWaypoint = function(name) opened = name end,
    ShowUnlockMode = function() end,
    HideUnlockMode = function() end,
    UI = { AttachMover = function() return Frame() end },
    Shared = {
        Parts = { TrackerPanel = function(_, opts) return Panel(opts) end },
        Items = { Name = function(id) return "Writ " .. id end },
    },
    Market = {
        Style = { RED_RGB = { r = 1 }, WARN_RGB = { r = 0.5 }, PANEL_PAD = 6, Enable = function(b, on) b.enabled = on end },
        Settings = { Get = function(key) return settings[key] end, Set = function(key, value) settings[key] = value end,
            OnChange = function(fn) onChange = fn end },
        Orders = { On = function() return ordersOn end },
        ORDER_NPCS = { [801] = { 10, 20, 40, "Ada" } },
        Plan = { Customer = function(writ) return writ == 501 and 801 or nil end,
            Current = function() return stored end },
        Route = { Start = function(plan) routed = plan end },
        Window = { Open = function(page) opened = page end },
        Writs = {
            Held = function(out)
                for k in pairs(out) do out[k] = nil end
                for i, writ in ipairs(held) do out[i] = writ end
                return out
            end,
            State = function(writ) local s = states[writ] return s[1], s[2] end,
            TimeLeft = function(writ) return left[writ] end,
            NextToOpen = function(list)
                for _, writ in ipairs(list) do if states[writ][2] == "bags" and not states[writ][1] then return writ end end
            end,
            Rep = function(list) return #list * 75 end,
            MapName = function() return "Durotar" end,
            Standing = function()
                return { reaction = 5, currentStanding = 4000, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
            end,
            RankAfter = function(data) return rankAfter or data.reaction end,
        },
    },
}

local env = setmetatable({
    _G = { NaowhForever = ns, FACTION_STANDING_LABEL5 = "Friendly", FACTION_STANDING_LABEL6 = "Honored" },
    CreateFrame = function(_, name)
        local f = Frame()
        if name == "NaowhForeverOpenWrit" then secure = f end
        frames[#frames + 1] = f
        return f
    end,
    InCombatLockdown = function() return combat end,
    C_Timer = {
        After = function(_, fn) timers2[#timers2 + 1] = fn end,
        NewTicker = function(_, fn) local t = { fn = fn } function t:Cancel() self.cancelled = true end timers[#timers + 1] = t return t end,
    },
    GameTooltip = { SetItemByID = function() end },
    hooksecurefunc = function() end,
}, { __index = _G })
local fn = assert(loadfile("NaowhForever_Market/UI/Handin.lua"))
setfenv(fn, env)
fn()

local function Flush()
    local list = timers2
    timers2 = {}
    for _, f in ipairs(list) do f() end
end

local function Fire(event)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event) end
    end
    Flush()
end

applies[1]()
check("off, nothing is built", panel == nil)

settings.writPanel = true
held = { 501, 502 }
states = { [501] = { false, "bags" }, [502] = { true, "none" } }
left[502] = 200
onChange("writPanel")
check("on, it shows while you carry writs", panel and panel.shown and panel.fitted == 40)
local rows = panel.entries
check("each writ with where it goes and where its goods are", rows[1].text == "Writ 501"
    and rows[1].sub == "Ada, Durotar: open the writ" and rows[1].waypoint ~= nil)
check("a writ with no goods or little time left is marked", rows[2].sub == "no goods  3:20" and rows[2].color.r == 1
    and rows[2].waypoint == nil)
check("its reputation with what the writs add", panel.bar.text.text == "Friendly  1000 / 6000  +150")
rankAfter = 6
Fire("BAG_UPDATE_DELAYED")
check("and the rank they bring you to", panel.bar.text.text == "Friendly  1000 / 6000  +150  -> Honored")
rankAfter = nil
Fire("BAG_UPDATE_DELAYED")
check("Open Next is set to the next writ to open", secure.attrs.item == "item:501" and secure.attrs.type == "item")
check("a timer ticks while a quest is timed", #timers == 1)
rows[1].waypoint(rows[1])
check("a writ's pin marks who takes it", opened == "Ada")
routeButton.click()
check("Route goes round the writs you carry", routed and #routed.orders == 2
    and routed.orders[1].who == 801)
stored = { kind = "writs", orders = { { who = 900 } } }
routeButton.click()
check("a stored plan does not change it: Route goes round the writs listed", #routed.orders == 2
    and routed.orders[1].who == 801 and routed ~= stored)
stored = nil

panel.opts.onClose()
check("closed, it hides", not panel.shown)
Fire("BAG_UPDATE_DELAYED")
check("and stays shut", not panel.shown)
held = { 501 }
Fire("BAG_UPDATE_DELAYED")
held = { 501, 502 }
Fire("BAG_UPDATE_DELAYED")
check("even after handing one in and carrying it again", not panel.shown)
held = { 501, 502, 503 }
states[503] = { false, "bank" }
Fire("BAG_UPDATE_DELAYED")
check("until you carry more", panel.shown and panel.entries[3].sub == "goods in the bank")

ahShown = true
Fire("AUCTION_HOUSE_SHOW")
check("the auction house hides it", not panel.shown)
ahShown = false
Fire("AUCTION_HOUSE_CLOSED")
check("and leaving it shows it again", panel.shown)

combat = true
states[501] = { true, "bags" }
Fire("QUEST_ACCEPTED")
check("in combat its text still changes", panel.entries[1].sub == "Ada, Durotar: ready" and panel.shown)
check("Open Next waits", secure.attrs.item == "item:501")
held = {}
Fire("BAG_UPDATE_DELAYED")
check("nor does it hide in combat", panel.shown)
combat = false
Fire("PLAYER_REGEN_ENABLED")
check("after combat it hides when you carry none", not panel.shown)
timers[#timers].fn()
check("and its timer stops", timers[#timers].cancelled)

held = { 501 }
Fire("BAG_UPDATE_DELAYED")
settings.writPanel = false
onChange("writPanel")
check("off, it hides and listens for nothing", not panel.shown and next(frames[1].events) == nil)

settings.writPanel = true
onChange("writPanel")
Flush()
check("on again, it shows", panel.shown)
combat = true
settings.writPanel = false
onChange("writPanel")
check("turned off in combat, it waits", panel.shown and frames[1].events.PLAYER_REGEN_ENABLED)
combat = false
Fire("PLAYER_REGEN_ENABLED")
check("and hides once combat ends", not panel.shown)

print(("test-market-handin-panel: %d checks passed"):format(checks))
