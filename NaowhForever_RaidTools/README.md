# Raid Tools

Boss reminders shown as text, bars, icons or circles at the times you set from the pull, spoken or
with a sound; a marker bar with Ready Check and Pull Timer; and the Raid List, a shopping list of
raid consumables; and the raid cooldowns: the group's cooldowns, Power Infusion and Innervate requests,
AOE taunt alerts and the kick rotation. Its pages sit in their own RAIDING band: Reminders (a page per
raid, All Reminders and the reminder looks), Raid Tools (the Marker Bar, the Raid List and Boss Debuffs) and Raid
raid, All Reminders, the reminder looks and Boss Bars), Raid Tools (the Marker Bar and the Raid List) and Raid
Cooldowns. Its switches and their defaults come from `ns.FEATURES.raidTools` and, for the raid
cooldowns, `raidCooldowns`, `raidPowerInfusion`, `raidInnervate`, `raidTaunts` and `raidInterrupts`.

## Layout

```
NaowhForever_RaidTools/
  NaowhForever_RaidTools.toc   its metadata, and one file line: RaidTools.xml
  RaidTools.xml                every file, in load order
  RaidTools.lua                the settings (ns.RaidToolsSettings), the module table (ns.RaidTools, RT) and
                               the helpers its files share
  Data/
    Raids.lua                  Forever's raids, bosses and abilities, written by Tools/build/raid_tools.py
    Presets.lua                Naowh's reminders shipped to everyone, as Export all lines (RT.Presets); none yet
  Media/
    Bosses/                    the boss cards' portraits, one per raid data portrait name
  Alerts.lua                   the reminders: their saved form, the alert: line Export and Import use, and
                               which ones load for a fight (RT.Alerts)
  View/
    Display.lua                the reminders on screen, their speech and sounds, raid frame glows, and
                               Size and Move with its Edit panels (RT.Display)
    PowerBar.lua               the Encounter Power Bar: a boss fight's extra power bar for you, in raids
                               (RT.PowerBar)
    BossDebuffs.lua            Boss Debuffs on Me and Tank Debuffs: the boss debuffs on you, and for a tank on
                               each tank, drawn by the game's aura containers in raids (RT.BossDebuffs)
    BossBars.lua               the game's boss timeline as bars in raids, moving to the emphasized bars in their
                               last seconds, with the game's own timeline hidden while they show (RT.BossBars)
  Engine.lua                   schedules a boss's reminders from the encounter start and from its casts and
                               emotes; Test pull (RT.Engine)
  Probe.lua                    the fight probe, off by default: logs each boss fight for building reminders
                               (RT.Probe)
  AuraSounds.lua               reminders that sound when their debuff is on you, through the game's aura sounds
                               (RT.AuraSounds)
  RoleCheck.lua                says your raid role once as you enter a raid, warns when it is none, and
                               shows the raid's difficulty (RT.RoleCheck)
  Markers.lua                  the marker bar (RT.Markers)
  RaidList.lua                 the Raid List: each character's consumables, counted in bags and bank, and
                               when its window opens on its own (RT.RaidList)
  Cooldowns/
    Cooldowns.lua              the raid cooldowns' table (RT.Cooldowns): its five settings stores, sounds and
                               speech, the messages its files pass, the HUD Editor's state and /prt
    Sensor.lua                 a spell-filtered aura container per unit, talent ranks, class colours, spell
                               names and pixel-snapped sizes
    Requests.lua               the Power Infusion and Innervate popups on a whisper, and their macros
    Assign.lua                 shares each player's PI and Innervate target with the group
    RaidCDs.lua                the raid cooldown list, its cooldown sharing and the Spells to Track picker
    Taunt.lua                  the line counting down an AOE taunt's hold
    Interrupts.lua             the kick block's parsing and the box showing whose kick it is
    KickShare.lua              the leader or an assist sends the kick block to the raid
  UI/
    Widgets.lua                the Raids page's sizes and pieces built from Naowh Forever's own (RT.UI)
    MoveBar.lua                the bar across the top during Size and Move: kinds to show, Save and Exit
    TimesList.lua              the editor's list of trigger times
    Editor.lua                 the reminder editor (RT.Editor)
    RaidsPage.lua              the raid pages and All Reminders (ns.BuildRaidToolsTab)
    RaidListWindow.lua         the Raid List window (/nf raidlist)
    SettingsPage.lua           the settings cards: speech and looks, the marker bar, the Raid List
    CooldownsPage.lua          the raid cooldowns' settings cards and the kick block editor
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
- Hyjal Summit's presets are fitted from logged kills on Warcraft Logs Forever: a boss's casts lined up
  across kills, kept for as long as every kill casts them within a few seconds of each other. Bosses
  that repeat a fixed cycle (Bandalar, Priestess of the Eclipse, Tracker Stillwind, Council of Thorns)
  are timed through the fight from the pull; bosses whose phases follow their health keep only their
  opening casts, since the game gives no phase change to time from and boss cast IDs are hidden.
- The Barrow Deeps' presets are fitted the same way, from eight kills of each boss logged by then, all on
  difficulty 3, the only one in the logs. Well of Sorrow (with its Berserk at 241 seconds), Amethrax and
  Khalith the Dreadspinner are timed through the fight; Elder Tangleclaw and Chillhowl keep their opening
  casts. Chillhowl's Frigid Squall repeats every 51 seconds but starts up to 12 seconds apart between
  kills, and is instant, so nothing times it. Ravus and Darlissa, Del'lynar Songwood and Sonya Darkhallow
  had no logged kills yet.
- A long cast reminder needs no spell ID: a cast that a hostile boss unit, target or focus is still
  casting after the reminder's length is that ability, picked by a length no other cast of that boss
  reaches (the Wild King's 15 second Wild Form, Nythus's 5 second Unstable Dream). Its start and stop
  events still arrive while the spell is hidden. One boss seen on two units (target and boss1) starting
  a cast within 0.3 seconds counts once; the cast ends when either unit stops it or your target or focus
  moves off it, and a new long cast drops what is still waiting from the last one. A blank emote text matches
  any boss emote or yell, so an emote reminder still fires when the words are hidden; which one is
  picked by its count.
- The Hyjal Summit and Barrow Deeps presets are held back while Robin tunes them: they live in
  `Tools/raid-presets/Presets.lua`, which the packager leaves out, and `Data/Presets.lua` ships empty, so
  players' unedited copies from 1.9.6 leave on update. His test build is the release zip with
  `NaowhForever_RaidTools` from main and that file in place of `Data/Presets.lua`; to ship them, copy it
  over `Data/Presets.lua`.
- Presets ship as Export all lines in `Data/Presets.lua`. Export gives each reminder a key (`pre:`, its
  maker's character and its ID) that it keeps, and `raidTools.presets` keeps the line last seeded per key.
  So a preset is added once, deleting it keeps it gone (Settings, Naowh's Presets, Restore puts it back),
  a new version replaces a copy only while the player has not changed it (turning it on or off does not
  count), and one taken out of the file leaves with it on the same terms. A new preset arrives turned off
  when the player turned off or deleted an earlier preset with the same spell on the same boss. Import and
  Duplicate drop the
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
- The Encounter Power Bar is the game's alternate power (`Enum.PowerType.Alternate`) shown while
  `GetUnitPowerBarInfo("player")` returns a bar in a raid instance, from `UNIT_POWER_BAR_SHOW` to
  `UNIT_POWER_BAR_HIDE`; it listens to the player's power only while that bar is up. `UnitPower` and
  `UnitPowerMax` can return secrets when unit power is restricted, so they are never compared or added:
  they go straight to the StatusBar's `SetMinMaxValues` and `SetValue` and the text's
  `SetFormattedText`, which all accept secrets. It takes the Bar Reminders' look and has its own spot in
  Size and Move (`powerPos`). It and the Raid Role Check have their own switches (`powerBar`,
  `roleCheck`), on by default, since each does nothing outside a raid.
- The Raid Role Check runs on `PLAYER_ENTERING_WORLD`: arriving in a raid instance from outside one is a
  zone-in, and a reload inside one is not. It skips players not in a group, and a role of `NONE`
  also shows as a text reminder for 8 seconds with the raid warning sound. On the same zone-in, in a group
  or not, `roleCheckDifficulty` (on by default) shows `GetInstanceInfo`'s difficulty name as a text
  reminder for 8 seconds, without a sound.
- The boss debuff icons are the game's `AuraContainer`, one per unit, with a `HARMFUL` group filtered by
  `isBossAura`: the game picks and draws the debuffs, so they keep working while aura data is secret and
  the addon reads no aura. Which debuffs show is the game's boss-aura flag on the spell, not a list of ours.
- Their units and layout are set only out of combat and while auras are not secret, since the aura buttons
  refuse addon access then; a change waits for `PLAYER_REGEN_ENABLED` or `ADDON_RESTRICTION_STATE_CHANGED`.
  The tank row loads for the tank role or the Main Tank assignment, and shows up to two other tanks, the
  first raid members with either. Size and Move shows sample icons, since the containers draw only real
  debuffs. A pull that ends it while that wait is on hides only the samples and the names of rows with no
  unit; the containers already set keep drawing, and the layout is put right when the wait ends.
- The Raid List is saved per character (`raidTools.raidLists`, keyed by `ns.CharKey`); a character's
  first list is a preset for its class and role. Opened at a day and time, it opens once per day,
  checked every 30 seconds only while that option is picked.
- Boss Bars draw the game's encounter timeline (`C_EncounterTimeline`), in raid instances only, and
  listen to nothing while off. An encounter event's name and icon are secret, so they go straight to
  `SetText` and `SetTexture`; its time left and state are readable and decide which display its bar is on.
  The fill runs from the event's own duration object (`GetEventTimer`), which pauses with the event.
  Forever puts the events on the Indeterminate track, which the sorted list counts as hidden, so the bars
  come from `GetEventList`.
- The game's timeline is hidden by setting `overrideViewType` to None on `EncounterTimeline`, the
  attribute Blizzard reads so an addon can replace its view, and cleared when the bars stop. Blizzard's
  timeline addon loads only for the standard game type, so a Forever client without it has nothing to hide.
- Try the Bars plays the game's Edit Mode sample events once, in or out of a raid.
- The marker bar's buttons are secure: it is built, laid out and shown or hidden only out of combat,
  and a change in combat waits for `PLAYER_REGEN_ENABLED`. `IsRaidMarkerActive` can return a secret,
  so the placed-marker line uses `SetAlphaFromBoolean`.
- The raid cooldowns came from the separate Progress Raid Tools addon. While that addon is enabled they
  stay off here (same addon-message prefix, macros and /prt), asked by enable state as they load. Its
  saved settings do not move over. They use the `ProgressRT` prefix and the `PRT PI`, `PRT PI ME`,
  `PRT INN` and `PRT INN ME` macro names, so players on either addon share cooldowns, targets and kick
  blocks.
- The raid cooldowns start nothing until Raid Tools and one of their five switches are on; then every
  file's `CD.OnReady` runs once. Turning them all off again stops their displays and most events, and a
  reload stops the addon-message listeners.
- Their saved settings are read through `CD.Settings()`, one table per store that falls back to the
  store's defaults. A default that is a table (`off`, `order`, a colour, a position) is copied into the
  profile on first read, so changing it never changes the default.
- The cooldown list knows another player's buff without reading it: each member gets an `AuraContainer`
  filtered to the tracked spell IDs, and whether the container laid out an aura (`IsMouseOver` over its
  bounds) says the buff is there. `EvaluateColorValueFromBoolean` carries timer state the same way; the
  Timer Check card says whether this client returns those values exactly. Both still work while aura
  data is secret, and either may stop working in a client update.
- Forever has one specialization per class, and its spells are ranked: each tracked spell lists every
  rank's buff and cast ID. castOnly spells (interrupts, stuns, AOE taunts) leave no buff, so other
  members' are timed from their casts, which the game can hide in boss fights. Frost Trap shares
  Freezing Trap's cooldown.
- A buff that cannot be tied to its caster (Blessing of Protection, Innervate, Power Infusion) goes to
  the player if they just cast it, else to a member who shared that target, else to the member it
  landed on if their spell was ready, else to the first member with it ready, else the closest to ready.
- Players with the addon share their own cooldowns (`C2;id:left,...`, 0 when ready), and a shared state
  replaces what their row guessed from buffs and casts. The game hides your own cooldowns in any combat,
  so in combat yours are timed from your last cast; a cast GUID names its spell when the spell ID is
  hidden. Messages wait out the chat lockdown of boss fights and go at `ENCOUNTER_END`.
- The cooldown list keeps a diagnostic log, `cdLog` (600 lines) and `cdBoss` (200, boss starts, ends and
  held messages), in `raidTools` in the account settings, so testers can send their SavedVariables file.
- The request popups answer any whisper during chat lockdown, since the sender and text are secret then;
  the popup shows the sender, which can be drawn but not read. A secret cooldown read shows the request
  anyway. Macro names set from your target keep the realm so cross-realm whispers resolve. The macro
  limit is the literal 30: `Constants.MacroConsts.MAX_CHARACTER_MACROS` is nil on Forever at runtime.
- Taunt Alerts key each taunt by the caster's GUID, since names can be secret in combat. Each AOE taunt
  holds the mobs 6 seconds and has a 600 second cooldown (Forever 1.60.1); a taunt known from a shared
  cooldown is timed from the cooldown left.
- A kick block line can start with a label ending in a colon (Boss1: to Boss5:, Focus:); names never
  contain one. Lines without one go in order from boss2. A name typed with a realm matches on the name.
  The box times a cast from `UnitCastingDuration`, a duration object, since `UnitCastingInfo`'s times can
  be secret. Packed for sending, lines are joined by `/`, which no name can contain.
