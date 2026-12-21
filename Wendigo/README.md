# Wendigo Gaming

Guild utilities for World of Warcraft: Forever (Interface 16001).

## Installation

Extract the ZIP into your game's `Interface/AddOns` folder. The installed layout should be `Interface/AddOns/Wendigo/Wendigo.toc`. Replace the existing Wendigo folder when updating, then restart the game or use `/reload`.

Open the addon with `/wg`, the Guild & Communities button, or the optional minimap button.

## Using Wendigo

- In **Loot**, a raid you lead opens on the party roster. You can see all 40 seats in eight parties of five for Onyxia's Lair, four parties for Mount Hyjal and two for Barrow Deeps. Search and role filters highlight matches in place. Click a name for a profile or right-click for shortcuts.
- Drag a player's tile to an open seat to move them or onto another player to swap seats. The tile follows the cursor until you release it. Drop outside the roster to cancel. **Assign Groups** applies the saved party plan to the live raid.
- **Player details** shows each player's name, role and +1 total on one line, alongside loot history and allocation controls. The +1 total covers that raid across all teams. Sort by name, lowest or highest +1, role or class. **Group by role** applies the sort within each role. **Full roster** returns to the party plan.
- In **Options → Loot → Raid Leaders**, Warchiefs and Chieftains can see additional leaders' current assignments. Click a row to open the corresponding team or choose from several raid groups. Removing an additional leader grant leaves team and group assignments intact.
- On Home, **My day** links to the last raid roster, current roll, craftable orders and recent attacker when available. Select a raid total to open that group. Roster selection, search and scrolling are remembered while switching modules in the same session.
- Right-click a roster member, order, personal entry or recent attacker for shortcuts. Select a recent attacker to review individual encounters. The **Actions** menu lets you manage your personal list or add or suggest a guild entry, depending on your rank. **Undo** restores the last personal removal in this session.
- **Create work order** stays at the top right of all five Work Orders views. **I can craft** requires a learned recipe and an open order you can accept. **Accepted** lists active work assigned to you.
- In **Options → Work Orders → Recipes**, select a profession to open it and load its recipes. If you have professions but none loaded, **Home → My day → Recipes** and **I can craft → Load recipes** go straight there. Wendigo also checks for recipes when you open a profession or learn a recipe. **Last sent** and **Last received** show when recipe reports were exchanged.
- In Loot, pick a raid and group number. **Audit** opens the selected group's records. **Review roll** shows how the +1 rule affected the result.
- **Options → Loot → Appearance → Windows and rolls → Review before awarding** pauses eligible rolls after the winner announcement. Automatic delivery remains the default. Try the flow with `/wg loot test` outside a raid. End the simulation with `/wg loot test stop`.
- Use **Options → Blacklist → Detection** or **Options → Work Orders → Notifications** to preview the shared sound. Each module has its own notification controls and banner appearance. The Loot banner is local to the person running the roll. It does not send additional chat messages.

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

**Blizzlike** is the default theme for setup, every module and popups. Blacklist, Work Orders and Loot banners start with the **Blizzlike Parchment** preset. Updating preserves saved themes and banner choices.

Change the window theme under **Options → General → Global → Theme**. To change a banner independently, open its module in **Options**, then select **Appearance → Visual presets**. For Blacklist, choose **Blacklist alert** in the preview first.

The theme uses Wendigo's parchment, stitched leather, brass medallion and gilt tabs. Fields and buttons share a fine bronze outline. With Game default selected, the title uses Cinzel Decorative. Choosing a global font overrides it. Switching themes updates open windows immediately and preserves your font and notification settings.

## Planning and forming a raid

Choose a team and numbered raid in **Loot**. Warchiefs, Chieftains and assigned leaders can arrange that raid. **Edit roster** opens the member and role editor. Use **Party roster** there to come back to the same group.

1. Drag a player to an empty seat to move them, or onto another player to swap their seats. Alternatively, click **Move player**, the player, then the destination. The plan saves and syncs per team and numbered raid. Other leaders need version 0.30.0 or newer to share plans. Existing rosters start in alphabetical order. Replacements take the original player's seat.
2. Click **Invite All** and confirm to invite the listed players, including those outside the current filter. Wendigo skips you, current group members, known offline players and recent invites. For a large roster, the first few invitations can go out while solo. When someone joins, Wendigo requests raid conversion and waits for WoW before continuing. Accept any conversion prompt WoW shows. An invitation request does not guarantee acceptance.
3. Once players have joined, click **Assign Groups** and confirm. If the group is still a party and the plan needs more than one party, the confirmation includes conversion to a raid. As the in-game raid leader or an assistant, you can apply the planned parties out of combat. Wendigo moves present players, swaps seats between full parties and leaves unlisted players in place. It reports absent players and blocked seats. Run it again after late arrivals. WoW controls the order of names within each party.

Editing the plan never sends invites or changes the live raid. Use **Stop invites** or **Stop moves** to cancel remaining work. Switching groups, leaving Loot or entering combat also stops the current action. Actions already performed stay in effect. If seats show **Awaiting sync**, Wendigo requests the missing roster entries automatically. Wait for those entries before applying the plan.

## Raid roster swaps

In **Options → Loot → Teams**, select the team and numbered raid group you manage. Click **Swap** beside the player who needs cover. Choose a guild member, enter a guest's full character name, or click **Use target**. Choose **1 night** (12 hours), **1 week** (7 days), or **1 month** (30 days), then click **Start swap**.

For a lasting change, choose **Permanent**, click **Replace player**, and confirm. The replacement becomes a regular roster entry with no expiry. For timed swaps, the original player returns automatically at the displayed local time, even after a reload. Click **End swap** to bring them back sooner.

Both types of swap affect the selected group only. The replacement takes the spot's main role and offrole. Each player keeps their own loot history and +1 totals. Raid Leader permissions stay with the assigned leaders.

Guild members need v0.28.41 or newer to see temporary replacements. Guests can roll in the raid without installing the addon.

## Filtering the loot audit

In **Options → Loot → Audit**, choose a **Team**, then combine **Raid group**, **Entry type**, and **Player** to narrow the history. Raid Leaders see only the numbered groups they manage. The player list includes guests and former members with records in the selected groups. Transfers appear under both players.

**Entry type** defaults to **All entries**. Choose **Manual adjustments** for manual allocations, transfers, and removals. **Clear filters** keeps your selected team.

## Loot simulator

Authorized Raid Leaders, Warchief, and Chieftain can use `/wg loot test` to open the local loot simulator without entering a raid. Use its sample items and roll controls to try Main spec, Off spec, ties, and +1 priority. Simulated awards do not change guild loot records or send raid messages.

Use `/wg loot test stop` or **End test** to close the simulator.

## Automatic guild sync

Wendigo checks shared records when you log in, when guild members come online and periodically while you play. Live changes take priority over recipe books and older history. If WoW pauses addon messages, queued changes resume when sending is available. You can close the window while this runs.

- Hover over the sync status at the bottom of the window to see which sections match, which are waiting and when messages were last exchanged. **Up to date** means shared records matched another compatible guild member. **Last activity** only records traffic. Older clients can still exchange supported records but cannot confirm a match.
- During a loot history transfer, **...** means the total is pending and an asterisk marks a provisional total, such as `+2*`. Wait for the check to finish before using those totals for allocations.
- Private orders travel directly between the two participants by whisper. A missing private update waits for the other player. Your personal blacklist, recent attackers, preferences, window positions and loot simulator stay local.
- If something looks out of date, use **Options → General → Guild sync → Sync all** or `/wg sync`. This rechecks shared data and refreshes the WoW guild roster and message of the day. It keeps existing records and never invites players or changes live parties. A record held by only one offline player must wait for that player to return.
- If automatic recipe sharing is off, check **Include my loaded recipes once** before pressing **Sync all** to share your current recipe books once. Future changes stay private until you share them or enable automatic sharing.

WoW keeps saved data in `WendigoGamingDB`. Replacing the addon folder preserves it. Players handle actual gold payments for work orders and bounties. Font licenses and source information are included under `Media/Fonts`.
