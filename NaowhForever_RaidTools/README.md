# Raid Tools

Boss reminders shown as text, bars, icons or circles on BigWigs or DBM bars and messages, spoken or
with a sound; a marker bar with Ready Check and Pull Timer; and the Raid List, a shopping list of
raid consumables; and the raid cooldowns: the group's cooldowns, Power Infusion and Innervate requests,
AOE taunt alerts and the kick rotation. Its pages sit in their own RAIDING band: Reminders (a page per
raid, All Reminders and the reminder looks) and Raid Tools (the Marker Bar, the Raid List, Raid Cooldowns,
PI & Innervate, Taunt Alerts and Interrupts). Its switches and their defaults come from `ns.FEATURES.raidTools` and, for the raid
cooldowns, `raidCooldowns`, `raidPowerInfusion`, `raidInnervate`, `raidTaunts` and `raidInterrupts`.

## Layout

```
NaowhForever_RaidTools/
  NaowhForever_RaidTools.toc   its metadata, and one file line: RaidTools.xml
  RaidTools.xml                every file, in load order
  RaidTools.lua                the settings (ns.RaidToolsSettings), the module table (ns.RaidTools, RT) and
                               the helpers its files share
  Data/
    Raids.lua                  Forever's raids, bosses and abilities; each boss's abilities are the keys its
                               BigWigs module fires, kept in step by Tools/build/raid_abilities.py
  Media/
    Bosses/                    the boss cards' portraits, one per raid data portrait name
  Alerts.lua                   the reminders: their saved form, the alert: line Export and Import use, and
                               which ones load for a fight (RT.Alerts)
  View/
    Display.lua                the reminders on screen, their speech and sounds, and
                               Size and Move with its Edit panels (RT.Display)
    PowerBar.lua               the Encounter Power Bar: a boss fight's extra power bar for you, in raids
                               (RT.PowerBar)
  Engine.lua                   fires a boss's reminders from BigWigs and DBM bars and messages (RT.Engine)
  Probe.lua                    the fight probe, off by default: logs each boss fight for building reminders
                               (RT.Probe)
  SpeechMute.lua               Only Speech on Dialog: mutes the game's sound files so speech has the Dialog
                               channel to itself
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
    Editor.lua                 the reminder editor (RT.Editor)
    RaidsPage.lua              the raid pages and All Reminders (ns.BuildRaidToolsTab)
    RaidListWindow.lua         the Raid List window (/nf raidlist)
    SettingsPage.lua           the settings cards: speech and looks, the marker bar, the Raid List
    CooldownsPage.lua          the raid cooldowns' settings cards and the kick block editor
  README.md                    this file
```

## Why

- Forever closes the combat log and shows no phase change, so reminders hang off the boss mods' own
  timers: BigWigs or DBM must be loaded and have a module for the boss. BigWigs' loader does not load on
  demand, so `BigWigsLoader` is there by `PLAYER_LOGIN` whichever addon loaded first. Every reminder is
  cancelled at `ENCOUNTER_END`.
- A reminder matches a fight by its encounter ID, or by its boss's name when the boss has no ID yet
  (`ENCOUNTER_START` passes both). Each boss's abilities are the spell keys its BigWigs_Forever module
  fires: run `python Tools/build/raid_abilities.py <BigWigs_Forever checkout>` after BigWigs changes
  (`--check` reports drift). Keys BigWigs only posts a message for are `messageOnly`, and a reminder made on
  one starts as a message reminder. A boss with no module keeps the abilities it had.
- Forever has no Dungeon Journal art for its own bosses, so their card portraits are ours: each boss's
  model screenshotted on black and on white, its alpha taken from the pair, cropped to the card's 2:1
  slot. A boss with journal art (Onyxia) uses that instead.
- Reminders are saved account-wide (`raidTools` in the account settings) and shared by Export and
  Import.
- Reminders listen to the boss mods' public messages: BigWigs' `BigWigs_Timer`, `BigWigs_StopBar`,
  `BigWigs_PauseBar`, `BigWigs_StopBars` and `BigWigs_Message`, DBM's `DBM_TimerBegin`, `DBM_TimerStop` and
  `DBM_Announce`. BigWigs sends `BigWigs_Timer` for every bar, shown in BigWigs or not (`BigWigs_StartBar` only
  for shown ones); cast bars send `BigWigs_CastTimer` instead and are not used. A reminder names the ability by
  the key the boss mod gives it, its spell ID unless one is typed, or a DBM timer's ID. Nothing of the boss
  mods' own is shipped, and anything secret is skipped. A boss mod can start a fight's first bars before this
  addon sees `ENCOUNTER_START`, so bars and messages are handled a frame later, and bars from up to 5 seconds
  before the pull are played once it comes. BigWigs bars count by key, since their text carries the cast count;
  DBM bars by timer ID, so a spell's cast and cooldown timers count apart. A bar stopped or paused drops what was
  still waiting from it, and the same reminder firing again replaces it. Sound or speech plays Play Sound After
  seconds after the reminder comes up.
- The game plays text-to-speech only on its Dialog channel, so speech is as loud as the Dialog volume allows;
  Speech has a slider for the game's own `Sound_DialogVolume`. Only Speech on Dialog mutes every sound file ID up
  to 9,000,000 (Forever's highest is about 8.55 million) with `MuteSoundFile`, lowest first, about a millisecond's
  worth each frame, except the ping sounds and the files of the sound kits Raid Tools plays. Sounds played from
  addon files are not file IDs and still play. A mute lasts until the client closes, so the count done is saved
  with the client's start time (`GetTime() - GetSessionTime()`) and a reload carries on from it. Unmuting skips
  what Mute Sounds silences, but not what other addons muted.
- Naowh's presets are gone. Reminders they put in a player's list (any key in the old `raidTools.presets`,
  or a key starting `Naowh#`, the log-fitted test-build ones) are removed once on load, changed or not.
  Older reminders become boss mod ones: a boss cast reminder fires on its spell's message, the rest on its
  bar, and a pull reminder comes up as early before the ability as it did. Their pull times, phases, emote
  text, glows, taunt and list icons, debuff sounds, TTS At and Stay Up After are dropped.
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
- The Raid List is saved per character (`raidTools.raidLists`, keyed by `ns.CharKey`); a character's
  first list is a preset for its class and role. Opened at a day and time, it opens once per day,
  checked every 30 seconds only while that option is picked.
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
