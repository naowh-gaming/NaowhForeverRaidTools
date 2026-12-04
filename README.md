# NF Raid Tools

Raid reminders, boss reminders and boss bars for WoW Forever raids, by Naowh. It is meant to replace a boss mod in raids
and does nothing in dungeons or the open world.

Target client: WoW Forever only (`## Interface: 16001`, API checked against build 1.60.1.71139).

## Layout

- `ForeverRaidTools/` is the addon folder that goes into `Interface/AddOns`.
- `tests/` holds the checks that run outside the game.
- `sync-kit.py` copies Naowh Forever's settings kit into `ForeverRaidTools/Kit/`.
- `sync-raids.py` writes `Core/RaidData.lua` (raids, bosses, encounter IDs, ability spell IDs) from
  Naowh Forever's Dungeon Journal data. Run it again when that data gains a raid's abilities or encounters.

| File | What it owns |
| --- | --- |
| `Core/Host.lua` | Saved data, profiles, chat output, shared helpers. Starts at login. |
| `Core/Media.lua` | The fonts and bar textures a display can use: Naowh's, the game's, and LibSharedMedia's when it is loaded. |
| `UI/Look.lua` | The panel the Edit button beside an unlocked display opens: that display's font, size, colours and texture. |
| `Core/Notes.lua` | Note text to reminders, and who a reminder is for. Pure Lua. |
| `Core/Alerts.lua` | Encounter alerts: storage, who they load for, text import and export. Pure Lua apart from storage. |
| `Core/Profiles.lua` | Profile storage and the profile share string. Pure Lua apart from storage. |
| `Core/Store.lua` | Saved reminder sets, the loaded set, the set received from the leader. |
| `Display/Display.lua` | Text, bar and icon displays, speech, unlock-to-move. |
| `Display/AuraTracking.lua` | Aura displays built on the game's managed `AuraContainer` frames. |
| `Display/AuraGlows.lua` | Borders on the default raid frames, one managed aura slot per glow. |
| `Core/RaidTools.lua` | Invites, auto-promote, break timer, auto-repair, loot reminder. |
| `Core/RaidList.lua` | The raid shopping list per character, counted in bags and bank, and when its window opens on its own. |
| `Core/Engine.lua` | Schedules reminders from the pull countdown and the encounter start. |
| `Core/ReadyCheck.lua` | The checks run on a ready check. |
| `Core/Interrupts.lua` | The kick rotation and its display. |
| `Core/Comms.lua` | Sends and receives the raid set, break timers and nicknames. |
| `Core/Versions.lua` | Version check: what each raider has of an addon, the raid reminders or a boss reminder. |
| `Core/Assignments.lua` | Team plans: splits the raid and writes `assign:` lines into the raid set. |
| `Core/AuraSounds.lua` | Aura sounds, registered with the game's own `C_UnitAuras.AddAuraSound`. |
| `Display/BossBars.lua` | Boss bars: the game's boss timeline as normal and emphasized bars, in raids; hides the game's own timeline. |
| `Core/Nicknames.lua` | Your nickname, the ones other players share, and where they are used. |
| `Kit/Kit.lua` | What Naowh Forever's settings kit needs from Naowh Forever: its theme, text and drawing helpers, and the switch, slider, dropdown and colour controls. |
| `Kit/View/`, `Kit/Settings/` | Naowh Forever's row engine and declared settings pages, copied by `sync-kit.py`. Never edited here. |
| `UI/Widgets.lua` | Colours (Naowh Forever's theme), sizes and the controls the editing screens use. |
| `UI/Window.lua` | The window on Naowh Forever's options layout: the sidebar of sections, the header, the tabs and each tab's page. |
| `UI/HomePage.lua` | The Tonight screen. |
| `UI/MinimapButton.lua` | The minimap button. |
| `UI/GeneralPage.lua` | The General tab of Profiles. |
| `UI/RaidListWindow.lua` | The small Raid List window (`/raidlist`). |
| `UI/RaidListPage.lua` | The Raid List tab of Tonight. |
| `UI/NotesPage.lua` | The Notes section: Shared Notes and Personal Notes. |
| `UI/Timeline.lua` | The Timeline tab of Notes: ability rows, phases and reminders on one zoomable axis, and Edit timings. |
| `Core/RaidData.lua` | Forever's raids, bosses and abilities, written by `sync-raids.py`. |
| `UI/AlertsPage.lua` | The Raids section: a tab per raid (its bosses, then a boss's abilities) and All reminders, with the reminder editor. |
| `UI/ReadyPage.lua` | The Ready Check tab of Raid Leader. |
| `UI/InterruptsPage.lua` | The Interrupts screen. |
| `UI/ProfilesPage.lua` | The Profiles screen. |
| `UI/NicknamesPage.lua` | The Nicknames screen. |
| `UI/AuraGlowsPage.lua` | The Glows tab of Auras. |
| `UI/AuraTrackingPage.lua` | The Tracking tab of Auras. |
| `UI/AuraSoundsPage.lua` | The Sounds tab of Auras. |
| `UI/AssignmentsPage.lua` | The Assignments tab of Raid Leader. |
| `UI/VersionsPage.lua` | The Version Check tab of Raid Leader. |
| `UI/RaidToolsPage.lua` | The Raid Tools tab of Raid Leader. |
| `UI/Form.lua` | Turns a table of settings groups into settings cards, and builds the panels beside an unlocked display. |
| `UI/ReminderDefaults.lua` | The Defaults and Speech tabs beside All reminders. |
| `UI/BossAuras.lua` | The Auras view of a boss page: debuff sounds for that boss and the boss debuffs icon row. |
| `UI/BossBarsPage.lua` | The Boss Bars section: bar look, emphasized bars, per-ability choices and the game's timeline settings. |
| `Core/Commands.lua` | `/frt` and `/nfrt`. |

## What works in 0.1.0

- Notes, laid out like Northern Sky Raid Tools' notes: Shared Notes (Load & Send to the raid) and
  Personal Notes, each a list with a boss filter beside a row-by-row builder or raw text, a Timeline
  button, and on Shared Notes the received note with when it arrived and an unload button. A personal
  note can auto-load for its boss and your spec (a spec note wins over an All specs note).
- Import of a pasted reminder string; a string with several bosses becomes one set per boss.
- Note grammar: `time`, `ph`, `tag`, `spellid`, `text`, `dur`, `TTS`, `TTSTimer`, `countdown`,
  `colors`, `DisplayType`, an `EncounterID` header per boss, and negative times before the pull.
- Tags: character name, `tank`, `healer`, `damager` (or `dps`), `melee`, `ranged`, `group1` to
  `group8`, spec ID, class ID, `everyone`.
- Text, bar and icon displays with text-to-speech and a spoken countdown; unlock to move them. The countdown
  (reminders, emphasized boss bars, the pull timer) uses the Naowh voice from NaowhUI_Media when it is installed,
  or text-to-speech (All reminders > Speech > Countdown).
- Load and send to the group; the raid leader or an assistant can send, everyone else receives.
- All reminders > Defaults and Speech; each display's size, spacing, growth and colours are in its Edit panel
  under Size and Move.
- Timeline screen: the boss's ability rows with casts, phase flags and the
  note's reminders on one axis. Scroll zooms, right-drag pans; double-click adds a reminder, drag moves, Alt-drag copies,
  middle-click deletes, click edits. Clicking a boss cast assigns a cooldown: pick a player from the group and one of
  their class's raid cooldowns, and the reminder is written for that cast's phase and second. Edit timings: the raid leader places casts and phase start times, saved in the note
  as `phase:N;at:S;`, `row:KEY;name:...;` and `cast:KEY;ph:N;time:S;dur:S;` lines under the boss header, so they go to
  the raid with it. Simulate plays the reminders from where you are looking. In a fight, a phase's reminders run from
  its start time in the loaded note's timings; a phase with no start time does not fire.
- Raids: a sidebar entry per Forever raid showing its bosses as cards; a boss opens its abilities, where clicking
  one makes its reminder (with the casts placed on the Timeline as its times) and + adds another. All reminders lists
  every one, makes custom reminders that are not tied to an ability, and imports and exports them as text. The editor has a live preview and a Basics tab (show as, text, how early, trigger times,
  speech or a sound); More options adds four tabs: Display (text, bar, icon or circle, time it stays up, bar ticks, own colours,
  raid frame glow, the player's taunt), Trigger (one or more phases, shared or per-phase times), Sound
  (speech, countdown or a sound) and Load (roles, classes, specs, names). Reminders can be put in groups
  that turn on and off together. A reminder keeps its boss's name, so one made before the raid data has
  that boss's encounter ID fires once it does.
- Ready check: empty slots, minimum item level, enchants, durability, group number and
  note assignments, shown as one text block; Ready Check screen to configure it.
- Interrupt display: follows the `intstart` rotation by counting casts on your target, focus or boss 1.
- Profiles: create, load, copy, reset, delete, main profile, use on all characters, and import or export
  as text, optionally with boss reminders.
- Raid Tools: whisper and guild invites, auto-accept guild invites, auto-promote, a raid break timer
  (`/break 5`), a pull timer (`/pull`, or Pull on the Tonight screen) that the game sends to the whole
  group, with the last seconds counted aloud, auto-repair, a loot reminder and the combat log turned on in raids (off by default). Boss Block can hide the boss emote
  text and the talking head during raid boss fights (both off by default).
- Raid note on screen: from the start of a raid boss fight to its end, your assignment and your reminder lines of the
  loaded notes (phase, time, spell icon, text), up to 15 lines. Placed and styled under Size and Move.
- Boss stats: kills with the fastest kill, and wipes with the least health the boss had left, counted from the
  game's encounter events and shown on each boss card and boss page under Raids.
- Marker bar (off by default): one row of the eight symbols and a clear button. Left-click marks your target,
  right-click places that world marker, Shift clears; placed world markers grey out with a line under them. Ready
  Check and Pull buttons at the end. Shown in raids, in any group or always; its own Marker Bar section.
- Buffs: inside raid instances only, a row of missing consumables (food, flask, elixirs, scrolls, other buffs, weapon
  stones and oils), raid buffs and your class buffs, ported from Naowh Forever's buff reminders without the camp,
  profession and sleeping bag parts. Clicking an icon uses or casts it; hovering lists the matching items in your bags.
  It turns itself off while EllesmereUIAuraBuffReminders or NaowhForever_Combat is loaded.
- Nicknames: one nickname for all your characters, shared with the raid and guild; usable as a reminder
  tag, in kick rotations and boss reminder name rules; optional on the default raid frames.
- Version check: the leader or an assistant asks the raid for an addon version, or whether the raid
  reminders or one boss reminder match theirs.
- Assignments: plans that split the raid into named teams (by group, role-balanced, or melee and
  ranged) and write them into the loaded raid set; each raider sees theirs on the pull timer.
- Aura sounds: a sound when a chosen aura lands on you, gains a stack or drops off, played by the
  game itself; text import and export, and carried in a profile exported with data.
- Aura tracking: icon rows of buffs or debuffs on you, your target or focus, drawn by the game's own
  aura container so they work while auras are secret to addons.
- Aura glows: a coloured border on the default raid frame of raiders with a dispellable debuff, a
  boss debuff or a buff by spell ID.
- Boss bars: the game's boss timeline drawn as bars, BigWigs-style; a bar with 10 seconds or less
  left moves to a bigger emphasized display. The game's own timeline is hidden while they are on.
- Raid List: a small shopping list of raid consumables (`/raidlist`) showing how many of each you carry,
  red when you have none, counting bags and bank. Starts from a preset for the character's class and spec:
  flask, potions and buff food for everyone, then the role's elixirs, scroll and weapon oil or stone.
  Each preset line counts every item of its kind, Forever's own copies included;
  + adds an item, right-click removes one. Opens on joining a
  raid group, at a set day and time, or only by command.
- `/frt` (or `/nfrt`), `/frt test`, `/frt move`, `/frt send`, `/frt clear`, `/pull`, `/break` (left to BigWigs or DBM when
  either is loaded).
- Size and Move puts the window away and shows a bar at the top of the screen: pick which groups of displays to
  show (boss bars, raid leader and buffs to start with), then Save and exit.

## Built-in boss times

`Core/BossTimes.lua` holds each raid boss's ability times. Clicking an ability on a boss page fills
its reminder's times from them when the loaded notes have no placed casts for it; Test pull uses them
the same way; on the Timeline, Edit timings > Use built-in times copies them into the note.

The file is written by `python Tools/boss-times/boss_times.py`, from two sources:

- `--bigwigs DIR`: a BigWigs boss-module checkout. Its timers are read as text, never run, and
  repeated up to `--cap` seconds into a phase. Onyxia comes from BigWigs_Classic this way.
- `--recordings FILE`: a raider's `WTF/Account/<account>/SavedVariables/ForeverRaidTools.lua`.
  The addon records every raid boss pull while recording is on (the default; turn it off with `/frt record` or Profiles > General): boss casts,
  yells and emotes, boss health and the game's timeline events, with anything the game hides
  written as `?`. Kills win over wipes; a boss with recordings ignores BigWigs.

Phase 2 and later start at a BigWigs stage yell, or at a yell listed in `Tools/boss-times/phases.json`
(`{"1084": [{"phase": 2, "yell": "from above"}]}`) for bosses BigWigs does not have.

## Not built yet

- Invite / Arrange on the Notes screen. The parser reads `invitelist:` lines, but nothing invites or
  moves raiders from them.
- A reminder's sound and raid frame glow. The builder edits `sound` and `glowunit` and the parser keeps
  them, but a reminder firing neither plays the sound nor lights the frames.
- `bossSpell` is parsed and ignored.
- On-screen notes: a note shown as text during the fight.

## Why

- **One reminder set, plain text.** Sets use the same line grammar raid leaders already write for
  Northern Sky Raid Tools, so existing notes paste in unchanged. The code is our own.
- **Time from the pull, not the combat log.** The combat log is closed to addons on Forever, so
  reminders run from `ENCOUNTER_START` plus a timer.
- **Phases after the first run from the note's timings.** Nothing on Forever tells an addon when a
  phase starts, so a reminder with `ph:2` or higher fires at that phase's start time from the loaded
  note's `phase:N;at:S;` lines plus its own time. A phase with no start time in the note never fires.
- **Pre-pull reminders fire for every loaded boss.** There is no zone-to-boss map yet, so a negative
  time fires on any pull countdown inside a raid instance.
- **The interrupt rotation advances once per enemy cast**, kicked or not, because nothing on Forever
  tells an addon who interrupted. Everyone in a kick group has to watch the same enemy.
- **Names: first name, or full name when two raiders share one.** `UnitName("player")` returns only
  the first name on Forever, so a tag normally uses that. When another raid member has the same first
  name, only the full "First Last" in the tag matches. Senders are matched against the raid roster by
  full name, falling back to a first name only when it is unique. Roster names are read with
  `GetUnitName("raidN", true)`; that this returns the surname for raid members is not yet verified.
- **Raid groups only.** Sets are sent and accepted only in a raid group, from the leader or an assistant.
- **A boss pull locks the displays.** Starting an encounter ends the Size and Move preview so samples
  never mix with real reminders.
- **Melee or ranged is a class and spec guess.** Healers, hunters, mages, warlocks and priests are
  ranged; druids and shamans are ranged in their first spec; everyone else is melee.
- **Sending is refused in combat** and is spaced out, because the client throttles addon messages
  and may block them during an encounter.
- **A received set replaces the loaded raid set** until it is unloaded; only a leader or assistant
  is accepted as a sender in a raid.
- **A profile string is plain `key=value` lines.** Import reads it as data and keeps only keys the addon
  knows, with the right type and, for choices, an allowed value. Nothing in a string is ever run. The
  Installer can write the same format for the paid Naowh profile.
- **Escape closes the window through its own key handler**, as Naowh Forever's windows do, not through
  `UISpecialFrames`. Keys the window does not use are passed on to the game. Passing keys on cannot
  be changed in combat, so a window first opened in combat does not answer Escape until it is
  opened again out of combat.
- **Standalone only.** There is no Naowh Forever module build.
- **Settings use Naowh Forever's own kit.** Each settings screen is declared as cards and rows with
  `Settings.Page(key, store):Card{...}` and drawn by Naowh Forever's page engine, so it looks and
  works like Naowh Forever's options window. The kit's files are Naowh Forever's, copied by
  `sync-kit.py` with one change: they find the addon's table instead of Naowh Forever's global.
  `Kit/Kit.lua` supplies the rest. Run the script again after the kit changes in Naowh Forever.
- **Sections in the sidebar, the rest as tabs.** The RAIDS group has an entry per raid and All reminders;
  Tonight holds the Raid List; Notes holds Shared Notes, Personal Notes and the Timeline;
  Auras holds Sounds, Tracking and Glows; Raid Leader holds Raid Tools, Ready Check, Assignments and
  Version Check; General is a tab of Profiles.
- **Code style follows Naowh Forever's** (Lua 5.1, ASCII, CRLF, one header comment per file).

## Checks

```sh
lua5.1 tests/test-compile.lua
lua5.1 tests/test-notes.lua
lua5.1 tests/test-alerts.lua
lua5.1 tests/test-readycheck.lua
lua5.1 tests/test-interrupts.lua
lua5.1 tests/test-profiles.lua
lua5.1 tests/test-raidtools.lua
lua5.1 tests/test-nicknames.lua
lua5.1 tests/test-bossbars.lua
lua5.1 tests/test-media.lua
lua5.1 tests/test-auraglows.lua
lua5.1 tests/test-auratracking.lua
lua5.1 tests/test-aurasounds.lua
lua5.1 tests/test-assignments.lua
lua5.1 tests/test-versions.lua
lua5.1 tests/test-engine.lua
lua5.1 tests/test-window.lua
luacheck ForeverRaidTools tests
```

## Releases

Add the player-facing lines under `## Unreleased` in `CHANGELOG.md` (`### Added`, `### Changed`,
`### Fixed`), or under `## Changelog` in a pull request's description. Then run the Release workflow
(Actions > Release > Run workflow) with a bump or an exact version: it writes the version into the
TOC, `RT.VERSION` and the changelog, tags it, and the tag's run publishes the zip as a GitHub
release. Versions before 1.0.0 must end in `-beta`. Every push to main also builds a development
zip. CurseForge and Wago join in once the repo has the `CF_PROJECT_ID` / `WAGO_PROJECT_ID`
variables and the `CF_API_KEY` / `WAGO_API_TOKEN` secrets.

## Not yet verified in the game

Testers have run builds in the Forever client: loading, notes, the displays, nicknames, version check
and the settings dropdowns work. Still unconfirmed: whether addon messages go through during a raid
encounter, whether the game's boss timeline sends events to boss bars on Forever (it has no encounter
event data yet), aura sounds and aura tracking in a raid, and aura glows, which need a raid to see. The marker bar
and the Buffs row have not been seen in the game yet.
