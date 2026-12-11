-- Art.lua: each dungeon's loading screen, the game's own art behind its page's header, by hand.
local J = _G.NaowhForever.Journal

J.DungeonArt = {
    AlcazPrison = 7963734,
    BlackmawHold = 7963784,
    Dalaran = 7963775,
    DrownedCity = 7963741,
    ExcavationSite = 7963777,
    HallOfThanes = 7963781,
    Kroldok = 7963780,
    RuinsOfLordaeron = 7963782,
    ShapersTerrace = 7963783,
}

-- Raids the game has no loading screen for (Map's LoadingScreenID points at a missing row) show a boss portrait
-- from Raid Tools' own art on their card instead.
J.RaidArt = {
    BarrowDeeps = "Interface\\AddOns\\NaowhForever_RaidTools\\Media\\Bosses\\SonyaDarkhallow",
    HyjalSummit = "Interface\\AddOns\\NaowhForever_RaidTools\\Media\\Bosses\\NythusTheDreambound",
}
