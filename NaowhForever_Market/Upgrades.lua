-- Upgrades.lua: the gear in your scans that would make you stronger than what you wear, at or under your price (Market.Upgrades).
local ns = _G.NaowhForever

local GetItemInfo, IsItemDataCachedByID = C_Item.GetItemInfo, C_Item.IsItemDataCachedByID
local GetItemTooltip = C_TooltipInfo.GetItemByID

local Market = ns.Market
local S = Market.Settings
local Items = ns.Shared.Items

local REQUIRED_LEVEL = 5
local WARM_CHUNK = 200
local LOADED_DELAY = 0.5

local gains, levels, prices, variants, links, asked = {}, {}, {}, {}, {}, {}
local notify, pending

local Upgrades = { gains = gains, levels = levels }
Market.Upgrades = Upgrades

function Upgrades.On()
    return Market.PanelsOn() and S.Get("cheapUpgrades") == true
end

local function Weights()
    local SW = ns.StatWeights
    local key = SW and SW.ActiveSpec()
    local weights = key and SW.For(key)
    if not weights then return nil end
    return SW, weights, SW.Power(weights)
end

local function Loaded()
    pending = false
    if notify then notify() end
end

local function ItemLoaded()
    if pending then return end
    pending = true
    C_Timer.After(LOADED_DELAY, Loaded)
end

local function Warm(ids)
    local first = 1
    local function Batch()
        local last = math.min(first + WARM_CHUNK - 1, #ids)
        local chunk = {}
        for i = first, last do chunk[#chunk + 1] = ids[i] end
        first = last + 1
        Items.OnLoaded(chunk, ItemLoaded)
        if first <= #ids then C_Timer.After(0, Batch) end
    end
    Batch()
end

function Upgrades.Order(a, b)
    local ga, gb = gains[a], gains[b]
    if ga ~= gb then return ga > gb end
    local pa, pb = prices[a], prices[b]
    if pa ~= pb then return pa < pb end
    return a < b
end

function Upgrades.ByLevel(a, b)
    local la, lb = levels[a], levels[b]
    if la ~= lb then return la > lb end
    return Upgrades.Order(a, b)
end

function Upgrades.Price(id)
    return prices[id]
end

function Upgrades.Variant(id)
    return variants[id], links[id]
end

-- The game colours a requirement you don't meet red: a profession or its rank, reputation, class or race.
local function Unmet(id)
    local data = GetItemTooltip(id)
    local lines = data and data.lines or {}
    for i = 2, #lines do
        local c = lines[i].leftColor
        if c and c.r > 0.9 and c.g < 0.2 and c.b < 0.2 then return true end
    end
    return false
end

local function BestVariant(id, names, suffixLinks, most, SW, weights, power)
    for name, price in pairs(names) do
        local link = suffixLinks[name]
        if link and price <= most then
            local gain = SW.BestGain(id, link, weights, power)
            local best = gains[id]
            if gain and (not best or gain > best or gain == best and price < prices[id]) then
                gains[id], prices[id], variants[id], links[id] = gain, price, name, link
            end
        end
    end
end

function Upgrades.Find(onLoaded)
    wipe(gains)
    wipe(levels)
    wipe(prices)
    wipe(variants)
    wipe(links)
    notify = onLoaded
    local listed = ns.AuctionPriceList and ns.AuctionPriceList()
    if not listed then return "scan" end
    local SW, weights, power = Weights()
    if not weights then return "weights" end
    local most, level = S.Get("upgradesMax"), SW.Level()
    local cold
    for id in pairs(listed) do
        local price = Items.SlotsFor(id) and ns.AuctionPrice and ns.AuctionPrice(id)
        if price and price <= most then
            if not IsItemDataCachedByID(id) then
                if not asked[id] then
                    asked[id] = true
                    cold = cold or {}
                    cold[#cold + 1] = id
                end
            else
                local required = select(REQUIRED_LEVEL, GetItemInfo(id)) or 0
                if required <= level then
                    local names, suffixLinks
                    if ns.AuctionSuffixes then names, suffixLinks = ns.AuctionSuffixes(id) end
                    if names then
                        BestVariant(id, names, suffixLinks, most, SW, weights, power)
                    else
                        gains[id], prices[id] = SW.BestGain(id, nil, weights, power), price
                    end
                    if gains[id] and not SW.Planned() and Unmet(id) then
                        gains[id], prices[id], variants[id], links[id] = nil, nil, nil, nil
                    end
                    levels[id] = required
                end
            end
        end
    end
    if cold then Warm(cold) end
end
