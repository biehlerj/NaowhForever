# Raid Tools

Boss reminders shown as text, bars, icons or circles at the times you set from the pull, spoken or
with a sound; a marker bar with Ready Check and Pull Timer; and the Raid List, a shopping list of
raid consumables. Its pages sit in their own RAIDING band: Reminders (a page per raid, All Reminders
and the reminder looks) and Raid Tools (the Marker Bar and the Raid List). Its switches and their
defaults come from `ns.FEATURES.raidTools`.

## Layout

```
NaowhForever_RaidTools/
  NaowhForever_RaidTools.toc   its metadata, and one file line: RaidTools.xml
  RaidTools.xml                every file, in load order
  RaidTools.lua                the settings (ns.RaidToolsSettings), the module table (ns.RaidTools, RT) and
                               the helpers its files share
  Data/
    Raids.lua                  Forever's raids, bosses and abilities, written by Tools/build/raid_tools.py
    Presets.lua                Naowh's reminders shipped to everyone, as Export all lines (RT.Presets)
  Media/
    Bosses/                    the boss cards' portraits, one per raid data portrait name
  Alerts.lua                   the reminders: their saved form, the alert: line Export and Import use, and
                               which ones load for a fight (RT.Alerts)
  View/
    Display.lua                the reminders on screen, their speech and sounds, raid frame glows, and
                               Size and Move with its Edit panels (RT.Display)
  Engine.lua                   schedules a boss's reminders from the encounter start and from its casts and
                               emotes; Test pull (RT.Engine)
  Probe.lua                    the fight probe, off by default: logs each boss fight for building reminders
                               (RT.Probe)
  AuraSounds.lua               reminders that sound when their debuff is on you, through the game's aura sounds
                               (RT.AuraSounds)
  Markers.lua                  the marker bar (RT.Markers)
  RaidList.lua                 the Raid List: each character's consumables, counted in bags and bank, and
                               when its window opens on its own (RT.RaidList)
  UI/
    Widgets.lua                the Raids page's sizes and pieces built from Naowh Forever's own (RT.UI)
    MoveBar.lua                the bar across the top during Size and Move: kinds to show, Save and Exit
    TimesList.lua              the editor's list of trigger times
    Editor.lua                 the reminder editor (RT.Editor)
    RaidsPage.lua              the raid pages and All Reminders (ns.BuildRaidToolsTab)
    RaidListWindow.lua         the Raid List window (/nf raidlist)
    SettingsPage.lua           the settings cards: speech and looks, the marker bar, the Raid List
  README.md                    this file
```

## Why

- Forever closes the combat log, so a reminder fires at fixed times counted from `ENCOUNTER_START`
  and every reminder is cancelled at `ENCOUNTER_END`. The game shows no phase change, so phase 1 is
  timed from the pull and later phases only run with BigWigs loaded: its `BigWigs_SetStage` message
  starts that phase's reminders, and phase 1's keep running from the pull. Its loader does not load on
  demand, so `BigWigsLoader` is there by `PLAYER_LOGIN` whichever addon loaded first.
- A reminder matches a fight by its encounter ID, or by its boss's name when the boss has no ID yet
  (`ENCOUNTER_START` passes both). Hyjal Summit's abilities come from BigWigs-style modules built from
  logged pulls, since the journal lists spells the fights never cast. The Barrow Deeps' come from
  logged pulls on Warcraft Logs Forever, and its encounter IDs from that site's list of the raid's
  fights; Ravus and Darlissa, Del'lynar Songwood and Sonya Darkhallow had no logged pulls yet, so
  they have no abilities.
- Forever has no Dungeon Journal art for its own bosses, so their card portraits are ours: each boss's
  model screenshotted on black and on white, its alpha taken from the pair, cropped to the card's 2:1
  slot. A boss with journal art (Onyxia) uses that instead.
- Reminders are saved account-wide (`raidTools` in the account settings) and shared by Export and
  Import.
- Presets ship as Export all lines in `Data/Presets.lua`. Export gives each reminder a key (`pre:`, its
  maker's character and its ID) that it keeps, and `raidTools.presets` keeps the line last seeded per key.
  So a preset is added once, deleting it keeps it gone (Settings, Naowh's Presets, Restore puts it back),
  a new version replaces a copy only while the player has not changed it (turning it on or off does not
  count), and one taken out of the file leaves with it on the same terms. Import and Duplicate drop the
  key, so a shared or copied reminder is the player's own. To ship Naowh's reminders: /nf raid, All
  Reminders, Export all on his account, and paste the lines in place of the file's old ones.
- A cast reminder counts its boss spell's casts on boss1 to boss5 only. A cast that starts and then
  succeeds counts once: by its cast GUID, or, when that is hidden, by not counting a success for a spell
  that has had a cast start. A spell ID or emote text the game hides is skipped, so these reminders only
  fire while the boss's casts and emotes are readable, which the fight probe shows.
- A debuff sound is registered with `C_UnitAuras.AddAuraSound` for the player and the reminder's spell
  while in a raid instance, and removed on leaving or on any change; the game plays it, so it needs no
  aura reads. The game stops each sound after five seconds.
- The separate addon this replaces (`ForeverRaidTools`) keeps the module off while it is enabled,
  asked by enable state as it loads, since it may load before or after this one. Its saved
  reminders do not move over: Export them there and Import them here.
- The fight probe exists because the game gives no boss timings to read: with it on, each fight's encounter
  ID and name, yells, emotes, boss casts and timeline events are saved with their time from the pull
  (`raidTools.probe`, the newest 3000 lines), to set reminder times and fill in `Data/Raids.lua`. It
  listens to nothing while off, and to the fight's events only between `ENCOUNTER_START` and `ENCOUNTER_END`.
- The reminders are placed in their own Size and Move, not the HUD Editor, so the boss reminders stay
  apart from the interface's elements; the Marker Bar is an element and stays in the HUD Editor. Size
  and Move puts the options window away and brings it back on Save and Exit, and a boss pull ends it
  without bringing the window back. The kinds hidden on its bar are saved in `raidTools.moveHidden`.
- The Raid List is saved per character (`raidTools.raidLists`, keyed by `ns.CharKey`); a character's
  first list is a preset for its class and role. Opened at a day and time, it opens once per day,
  checked every 30 seconds only while that option is picked.
- The marker bar's buttons are secure: it is built, laid out and shown or hidden only out of combat,
  and a change in combat waits for `PLAYER_REGEN_ENABLED`. `IsRaidMarkerActive` can return a secret,
  so the placed-marker line uses `SetAlphaFromBoolean`.
