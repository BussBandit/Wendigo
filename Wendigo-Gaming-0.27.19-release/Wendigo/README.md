# Wendigo Gaming

Guild utilities for World of Warcraft: Forever (Interface 16001).

## Installation

Extract the ZIP into your game's `Interface/AddOns` folder. The installed layout should be `Interface/AddOns/Wendigo/Wendigo.toc`. Replace the existing Wendigo folder when updating, then restart the game or use `/reload`.

Open the addon with `/wg`, the Guild & Communities button, or the optional minimap button.

## Modules

- **Home:** Guild message of the day, online members, and crafters online.
- **Work Orders:** Guild and individual requests, shared recipe knowledge, order history, and notifications. Open your profession windows to load known recipes; automatic recipe syncing is configurable.
- **Blacklist:** Personal and shared guild blacklists, suggestions, enemy nameplate and LFG warnings, kill/death history, leaderboards, and bounties.
- **Loot:** Raid teams and numbered raid groups, Main spec +1 tracking, Off spec history, rolls, allocations, and audited corrections. A player's +1 total follows the raid across all teams and numbered groups. Onyxia's Lair, Mount Hyjal, and Barrow Deeps each have independent totals. Existing allocations count automatically, including those from former teams. Regular raiders see their own raid memberships, totals, and raid-wide loot history. Authorized Raid Leaders manage their assigned groups; Warchief and Chieftain manage team settings.
- **Options:** Global window settings and module preferences, appearance controls, and previews.

Choose **Options → General → Global → Theme → Blizzlike** for quest-style parchment, bronze borders, dark ink and sepia headings, red Blizzard buttons, and native-style controls. Theme changes apply to open and newly created windows immediately. The Wendigo themes remain available.

The parchment theme uses a custom opaque texture fitted to each window, panel, tab and menu. Its ink text uses clean lettering without the outlines and drop shadows of the darker themes.

## Loot simulator

Authorized Raid Leaders, Warchief, and Chieftain can use `/wg loot test` to open the local loot simulator without entering a raid. Use its sample items and roll controls to try Main spec, Off spec, ties, and +1 priority. Simulated awards do not change guild loot records or send raid messages.

Use `/wg loot test stop` or **End test** to close the simulator.

## Shared data

Guild data syncs with other guild members running the addon. Actual gold payments for work orders and bounties are handled by players. Personal preferences, popup positions, and roster popup size stay local.

Saved data is kept by WoW in `WendigoGamingDB`; replacing the addon folder does not reset it. Font licenses and source information are included under `Media/Fonts`.
