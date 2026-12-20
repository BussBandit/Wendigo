# Wendigo Gaming

Guild utilities for World of Warcraft: Forever (Interface 16001).

## Installation

Extract the ZIP into your game's `Interface/AddOns` folder. The installed layout should be `Interface/AddOns/Wendigo/Wendigo.toc`. Replace the existing Wendigo folder when updating, then restart the game or use `/reload`.

Open the addon with `/wg`, the Guild & Communities button, or the optional minimap button.

## Using the directory

Select a row on the left to see its details on the right. On Home, select a profession to see online crafters and start an order, or select an open request to view it in Work Orders.

In Blacklist, left-click a shared entry for its reason and guild results. Right-click for the existing rank-specific menu or full leaderboard. Bounty details and payments are available from the selected bounty.

In Loot, leaders can search for a raider and add an allocation beside the roster. Open Full profile for transfers, removals and the complete audit. Regular raiders can select their own raid groups to see their history.

The Options sidebar groups settings by module. Select a category directly, or use the module heading to return to its last category.

## Modules

- **Home:** Guild message of the day, online members, and crafters online.
- **Work Orders:** Guild and individual requests, shared recipe knowledge, order history, and notifications. Open your profession windows to load known recipes; automatic recipe syncing is configurable.
- **Blacklist:** Personal and shared guild blacklists, suggestions, enemy nameplate and LFG warnings, kill/death history, leaderboards, and bounties.
- **Loot:** Raid teams and numbered raid groups, Main spec +1 tracking, Off spec history, rolls, allocations, and audited corrections. A player's +1 total follows the raid across all teams and numbered groups. Onyxia's Lair, Mount Hyjal, and Barrow Deeps each have independent totals. Existing allocations count automatically, including those from former teams. Regular raiders see their own raid memberships, totals, and raid-wide loot history. In **Options → Loot → Teams**, default Raid Leaders and co-leaders can rename their teams, enable raids and set group counts. Select the team in the dropdown, then select a numbered raid to edit its roster and roles. Group-specific assignments override default roster access for that group. As of 0.28.4, Additional Raid Leaders see only the teams and numbered groups they lead in **Options → Loot → Teams**. A group assignment grants roster access for that group. Team settings require a default team assignment. Membership alone grants no editing access. The Loot tab checks the selected numbered group separately. Only its assigned leaders (including inherited defaults), Warchief and Chieftain see the full list of +1s. Other participants see their own totals and history. These display and editing rules apply on clients running 0.28.3 or newer. Guild loot records still sync for raid-wide totals. Only Warchief and Chieftain can create or delete teams and assign leaders. All participants need version 0.28.2 or newer to receive delegated team settings.
- **Options:** Global window settings and module preferences, appearance controls, and previews.

Choose **Options → General → Global → Theme → Blizzlike** for a leather-bound guild journal with gold lettering, bronze trim and parchment pages. The active module opens onto the page. Burgundy highlights mark the selected section or raid group. A narrow stripe marks the current Options subcategory.

The theme uses Wendigo's parchment, stitched leather, brass medallion and gilt tabs. Fields and buttons share a fine bronze outline. With Game default selected, the title uses Cinzel Decorative. Choosing a global font overrides it. Switching themes updates open windows immediately and preserves your font and notification settings.

## Loot simulator

Authorized Raid Leaders, Warchief, and Chieftain can use `/wg loot test` to open the local loot simulator without entering a raid. Use its sample items and roll controls to try Main spec, Off spec, ties, and +1 priority. Simulated awards do not change guild loot records or send raid messages.

Use `/wg loot test stop` or **End test** to close the simulator.

## Shared data

Guild data syncs with other guild members running the addon. Actual gold payments for work orders and bounties are handled by players. Personal preferences, popup positions, and roster popup size stay local.

Saved data is kept by WoW in `WendigoGamingDB`; replacing the addon folder does not reset it. Font licenses and source information are included under `Media/Fonts`.
