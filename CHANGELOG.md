# Changelog

## 1.3.0 (not released yet)

Ready for Hardcore (4 February 2027).

### New
- **Copilot sorted by effort.** Every suggestion is marked as a small, medium or large step instead of a percentage, smallest first, and says what is left in its own unit: levels and rested XP, skill points, dungeons, raid bosses. No playing times: for professions, dungeons, raids and PvP there is no sound basis for them. For levels the copilot counts the character's own levelling pace, learned from its time played, and its rested XP.
- **All kinds of challenges:** the Spelunker challenges name the missing dungeons and which of your characters has the level for them; the three raid challenges appear once you have a level-60 character; PvP and reputation challenges follow by progress.
- **Goal line:** below the spending limit it shows how many points are missing until every character can spend 16; above it, the next reward of the season and the smallest next step.
- **Hardcore:** Hardcore challenges are read from the client as soon as they exist. On a normal character the copilot shows the shortcut "a new Hardcore character to level 10" (the point counts for all your characters). Until 4 February a short hint explains it.
- **Build view** (button "Build" in the panel, or /lm build): what your perks do for this character – Talented's class talent points at your level, Well Rested's rested XP cap in XP, perks that do not work in dungeons, raids or battlegrounds – a suggestion for free points, and what a reset at the trainer would cost you.
- **Consequences before every change:** ranks staged in the Legacy tree are shown with what they bring and the points left; a loadout's confirmation lists what goes and comes, perks that fall away because their tree has too few points left, Talented's class talent points below level 60, and the reset cost.
- **The panel shows as many cards as fit** above the DungeonManager line; the mouse wheel pages through the rest, and a line says how many more there are.
- **Tracking:** right-click a copilot card to track it in a small box (Legacy challenges cannot be followed in Blizzard's objective tracker), or to be reminded once at the next login of the character who should do it.
- **Reminder for free Legacy points** at login and at the class trainer, with a suggestion for your level (/lm remind switches it off).

### Changed
- Characters are stored by their GUID and shown with first name and surname. In WoW Forever the realm name is often empty at login, which listed some characters twice. Existing entries move over at the character's next login; duplicates are removed automatically. Characters still waiting for that login are named in the chat and counted in the panel; once all have logged in, /lm cleanup removes the entries of characters that no longer exist.
- All texts translated into French, Spanish, Italian, Brazilian Portuguese and Russian.
- Loadouts step back: the loadout button in the tree appears once the character has spent its points or has loadouts, the Quick Swap panel at the trainer only with saved loadouts.
- The tree summary's tooltip lists what your perks do for this character.

## 1.2.4

- WoW Forever: the addon now also ships a `LegacyManager_Camelot.toc`. Some Forever clients only list addons that have one, so LegacyManager could be missing from the in-game addon list.

## 1.2.3

- In-game addon list: the addon now has a category, so it is grouped with similar addons (translated into the six interface languages).

## 1.2.2

### Fixes
- The libraries (LibStub, CallbackHandler, LibDataBroker, LibDBIcon) are now part of the addon. Installs without them caused "Error loading ... Libs" messages at login.
- API.lua was listed twice in the TOC ("Duplicate File Load Detected").

## 1.2.1

### Look
- The version number is shown at the bottom of the main window.

## 1.2.0

### New
- **New icon:** golden Legacy tree in the Manager family style.
- **Legacy perks in the unit tooltip** of group members who use LegacyManager.
- **Manager family bar** in the settings is clickable: opens the other installed Manager addons.

## 1.1.0

### New
- **Share codes for loadouts.** Loadout menu > Manage > "Copy share code", and "Import share code…" – plain text for chat and Discord.
- **Reward tracker:** hover the reward strip of the copilot for every reward of the season (reached, ready to collect, points to go).
- **DungeonManager in the copilot:** best dungeon with open quests for the logged-in character; click opens it in DungeonManager.
- **Group view:** click a member without LegacyManager to whisper them where to get it (once per member and session).
- **Public API** (`LegacyManagerAPI`): next class milestone and raid loadout state for DungeonManager and the coming RaidManager.
- Manager family line in `/lm status`.
- **Before the Legacy unlock** (level 25 or skill 225) a left-click opens the copilot as its own window instead of doing nothing.

### Fixed
- Invisible minimap button next to minimap skins (e.g. EllesmereUI): the button is now created a moment after login, like in the other Manager addons, so collectors such as MinimapButtonButton show it. LegacyManager also has its own icon now (the retail icon file does not exist in Forever).

### Look
- Own dialogs, context menu and close buttons instead of Blizzard's StaticPopup, MenuUtil and close button.
