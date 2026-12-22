# Wendigo Gaming

Guild utilities for World of Warcraft: Forever (Interface 16001).

## Installation

Extract the ZIP into your game's `Interface/AddOns` folder. The installed layout should be `Interface/AddOns/Wendigo/Wendigo.toc`. Replace the existing Wendigo folder when updating, then restart the game or use `/reload`.

Open the addon with `/wg`, the Guild & Communities button, or the optional minimap button.

## First run

Setup opens once after entering the world and waits if your windows are hidden in combat. Choose Blacklist and Work Order alerts, open your professions to load recipes, then review your local date and time, PvP signup defaults and launcher icons. Disabling Work Orders skips the recipe page. **Set up later** preserves your progress. **Finish & Open Home** takes you to your upcoming events. Use `/wg setup` to run it again.

## Using Wendigo

- In **Raid**, a raid you lead opens on the party roster. You can see all 40 seats in eight parties of five for Onyxia's Lair, four parties for Mount Hyjal and two for Barrow Deeps. Search and role filters highlight matches in place. Click a name for a profile or right-click for shortcuts.
- Drag a player's tile to an open seat to move them or onto another player to swap seats. The tile follows the cursor until you release it. Drop outside the roster to cancel. **Assign Groups** applies the saved party plan to the live raid.
- Open **Raid → Player details** to see each player's name, role and +1 total alongside loot history and allocation controls. The +1 total covers that raid across all teams. Sort by name, lowest or highest +1, role or class. **Group by role** applies the sort within each role. **Groups** returns to the party plan.
- In **Options → Raid Teams → Raid Leaders**, Warchiefs and Chieftains can see additional leaders' current assignments. Click a row to open the corresponding team or choose from several raid groups. Removing an additional leader grant leaves team and group assignments intact.
- On Home, **My day** links to your last raid roster, current roll, craftable orders and recent attacker. If another upcoming raid needs your reply, select the reminder to bring it into view. Each **Raid +1s** card shows your main spec total for that raid across all teams. Select a card to open your group or choose between groups. The roster remembers your selection, search and scroll position within the session.
- Right-click a roster member, order, personal entry or recent attacker for shortcuts. Select a recent attacker to review individual encounters. The **Actions** menu lets you manage your personal list or add or suggest a guild entry, depending on your rank. **Undo** restores the last personal removal in this session.
- The five **Work Orders** tabs sit along the bottom of the forge banner, with **Create work order** on the right. Search and filter orders directly below the banner. The profession picker counts unique recipes shared by current guild members. It starts on your chosen profession or the first one with shared recipes. **I can craft** requires a learned recipe and an open order you can accept. **Accepted** lists active work assigned to you.
- In **Options → Work Orders → Recipes**, select a profession to open it and load its recipes. If you have professions but none loaded, **Home → My day → Recipes** and **I can craft → Load recipes** go straight there. Wendigo also checks for recipes when you open a profession or learn a recipe. **Last sent** and **Last received** show when recipe reports were exchanged.
- In **Raid**, pick a raid and group number. **Audit** opens the selected group's records. **Review roll** shows how the +1 rule affected the result.
- **Options → Loot → Behaviour → Review before awarding** pauses eligible rolls after the winner announcement. Automatic delivery remains the default. This page also controls sorting in Player details and resets for loot windows. Try the flow with `/wg loot test` outside a raid. End the simulation with `/wg loot test stop`.
- Use **Options → Blacklist → Detection** or **Options → Work Orders → Notifications** to preview the shared sound. Each module has its own notification controls and banner appearance. The Loot banner is local to the person running the roll. It does not send additional chat messages.

## Using the directory

Select a row on the left to see its details on the right. On Home, select a profession to see online crafters and start an order, or select an open request to view it in Work Orders.

When there are no open orders, Home keeps one **Create work order** button and uses the extra space for raids that still need a reply. You can respond there without opening Raid.

In **Work Orders**, **I can craft** already limits the list to recipes you know. The recipe picker shows how many crafters are online. Hover a recipe to see who can make it. **History** starts with **Recent activity**, which puts the most recently completed, cancelled or expired orders first.

The **Blacklist** banner shows the current view above its tabs. Everyone can open **Overview**, **Personal**, **Guild**, **Leaderboard** and **Bounties**. Within Bounties, use **Bounty history** for past targets and **Top hunters** for payouts. Warchiefs and Chieftains also see the separate combat **History** tab. Confirming **Delete entry** removes the selected history record for the guild. K/D totals stay unchanged.

Under **Guild**, use **Add player** or **Add guild** to open the entry form if you have editing access. **Use target** fills in the player or guild. **Save guild entry** shares a guild entry. Personal entries stay on your account. Left-click a shared entry for its reason and guild results. Right-click for the rank-specific menu or full leaderboard. Bounty details and payments are available from the selected bounty.

In **Raid**, leaders can search for a raider and add an allocation beside the roster. Open Full profile for transfers, removals and the complete audit. Regular raiders can select their own raid groups to see their history.

The Options sidebar groups settings by module. Select a category directly, or use the module heading to return to its last category.

## Modules

- **Home** shows the guild message, online members, crafters, open orders and upcoming PvP events. **Next raid** appears for your scheduled groups. Use the arrows to switch groups or events. Click the green tick for **Going**, the amber question mark for **Tentative** or the red X for **Can't Make It**. Click the selected icon again to clear your answer. Click the raid itself to open the brief.
- **Work Orders:** Guild and individual requests, shared recipe knowledge, order history, and notifications. Open your profession windows to load known recipes; automatic recipe syncing is configurable.
- **Blacklist:** Personal and shared guild blacklists, suggestions, enemy nameplate and LFG warnings, kill/death history, leaderboards, and bounties.
- **Raid** includes your groups, attendance, loot rolls, allocations and corrections. Both `/wg raid` and `/wg loot` open this tab. Main spec wins add +1. Off spec wins stay in history and add +0. Each player's total follows the raid across teams and numbered groups, including allocations from former teams. Onyxia's Lair, Mount Hyjal and Barrow Deeps each have separate totals. Assigned leaders, Warchiefs and Chieftains can see the full roster and totals for the selected group. Other participants see their own memberships, totals and loot history.
- **PvP** shows Rank Points, weekly and all-time guild standings, upcoming events and recent highlights. Open the tab directly with `/wg pvp`.
- **Options → Raid Teams → Teams** holds rosters, roles and team settings. Default leaders and co-leaders can rename their teams, enable raids and set group counts. Choose a team and a numbered group to edit its members. Explicit group assignments take precedence over team defaults. Additional Raid Leaders can edit only the groups they lead. Only Warchiefs and Chieftains can create or delete teams and assign leaders. **Options → Loot** contains the audit log and appearance settings.
- **Options:** Global window settings and module preferences, appearance controls, and previews.

**Blizzlike** is the default theme for setup, every module and popups. Blacklist, Work Orders and Loot banners start with the **Blizzlike Parchment** preset. Updating preserves saved themes and banner choices.

Change the window theme under **Options → General → Global → Theme**. To change a banner independently, open its module in **Options**, then select **Appearance → Visual presets**. For Blacklist, choose **Blacklist alert** in the preview first.

The theme uses Wendigo's parchment, stitched leather, brass medallion and gilt tabs. Fields and buttons share a fine bronze outline. With Game default selected, the title uses Cinzel Decorative. Choosing a global font overrides it. Switching themes updates open windows immediately and preserves your font and notification settings.

## PvP

The progress bar shows your current rank and the points toward your next rank. Hover over it for the weekly limit and remaining points. When the game withholds a value, Wendigo keeps the last known reading or shows a dash.

**All time** ranks guildmates by current PvP rank, then progress within that rank. **This week** ranks them by honorable kills gained this week. Each board indicates when only your statistics have arrived. Click **Full list** to search by character name. Hover over the column headings for full battleground names and time periods. Click a heading to sort and click again to reverse the order.

Each character shares their own readable statistics with guildmates. Lifetime kills and wins come from the game's counters. Weekly kills and wins count increases since each character's first reading after the game reset. If the client temporarily stops reporting the reset, Wendigo keeps the last known schedule. It uses Monday at 00:00 UTC if no reset is available. Rank is the character's current rank on both boards. Players appear after sharing their first reading for the period.

**Host event** is open to every guild rank. Choose one or more activities, a date, start time and time zone, then choose a one-time or weekly event. The name and notes are optional. Sydney follows daylight saving. Click an event on Home or PvP to see the signup list. Choose your class and combat role before selecting **Join** or **Bench**. You can update those choices, switch lists or withdraw. Guildmates using this build can see the choices. Earlier signups without a role show a dash until updated. Hosting an event does not automatically sign you up or send game invites.

Choose your character's default class and role in setup or **Options → General → PvP signups**. **Ask each time** leaves the role blank for each new signup. An individual event can use a different class or role without changing those preferences. Until you choose defaults, Wendigo remembers your last signup.

Only the host can change or cancel their event. Each occurrence has fresh signups. Changing the start, activities or repeat settings clears replies. A title or note change keeps them. A guildmate who received your signup can relay it to the host later.

**Recent highlights** shows up to 50 entries from the guild, with up to six recent highlights per character. Personal bests for killing blows, healing and damage start with your first readable final battleground scoreboard. Rank gains, honorable kill milestones and PvP achievements also appear as Wendigo observes them. The initial reading establishes a baseline.

## Dates and times

In **Options → General → Global**, choose **Date format** or **Time format**. Automatic dates use DD/MM/YYYY for Australian and New Zealand zones. Other regions use the local information available to WoW. If a UTC offset is shared by several regions, choose DD/MM/YYYY, MM/DD/YYYY or YYYY-MM-DD explicitly. The default 24-hour clock shows 20:00. The 12-hour clock shows 8:00 PM. These choices are local and keep all scheduled times unchanged.

The raid schedule, PvP event and manual loot allocation forms show the expected date format above the field. All three also accept pasted YYYY-MM-DD dates. Changing the format converts valid dates already entered in these forms.

## Raid brief and schedules

**My raids** shows your own assignments, including groups you lead. Select a group to see your **Raid brief**, role, leaders, +1 total and next raid. **Recent loot** brings together your latest items from all raids. Select **Allocations** to see items or **By raid** for totals. Your personal profile shows allocations only.

Raid leaders can select a team and numbered raid in the banner. The tabs keep your selected group, player and filters while you check another view or visit **My raids**. Hover a member to see their role, +1 total and response.

- **Groups** shows role icons and class-coloured names. Enter a full class name such as `shaman` to clear an earlier role filter and highlight that class across every party. Click a role count below the roster to narrow the matches. **Invite All** and **Assign Groups** apply to the full roster.
- **Attendance** shows replies for the next scheduled raid. A tick means going, an X means declined, a plain question mark means no reply and a circled amber question mark means tentative. A dash means the player's Raid access could not be verified. Click a count to highlight matching players in their seats. Click it again to clear the highlight. Use **Schedule** to set or change the date.
- **Loot** shows +1 totals with access to **Audit** and loot tracking. Party tiles hide confirmed zeroes to make room for names. Pending totals still show a marker. Open **More → Solo test** to practise loot distribution.
- **Player details** opens the sortable roster and the selected player's loot history. Leaders can review adjustments here for groups they manage.

You can manage only groups you lead, unless you are a Warchief or Chieftain. An additional leader without a group assignment can still use **My raids**.

- In **Options → Raid Teams → Schedules**, choose a team and numbered raid group you lead. The **Schedule** button on the Raid roster opens that group's schedule directly.
- Choose **New raid**. Enter the date in the format shown above the field and the start as 20:00 or 8:00 PM. Pasting a YYYY-MM-DD date also works. The chosen **Time zone** applies to both fields. The preview shows the start and invite times in your local time.
- One-time raids default to **AEDT (UTC+11)**. Choosing **Weekly** from AEDT or AEST selects **Sydney (auto)**. A 20:00 raid then stays at 20:00 Sydney time through the April and October clock changes. Other choices such as **AWST** and **UTC+10** stay at a fixed offset.
- Existing weekly schedules without a shared zone use Sydney time at their original start. Check any older series meant for a different zone and save it with the desired fixed offset. The first scheduled instant and existing records are preserved.
- On the October Sunday when 02:00–02:59 does not exist, a recurring start in that hour shifts forward once and returns to its usual time the following week. For a new start, choose a valid hour. A repeating raid in the April overlap runs once at the earlier time.
- Set the invite lead in minutes, add a note and click **Schedule raid**. Leaders still use **Invite All** to send invitations.
- **Next raid**, the upcoming list and the Raid roster use each player's local date and time, including when the date differs from Sydney.
- Click an upcoming raid to review replies and see local start and invite times. **Edit raid** reopens the form. Editing a weekly entry changes the series. Deleting it cancels all future occurrences. A note or invite lead change preserves replies. A new start time requires new replies.
- Raiders can choose **Going**, **Tentative** or **Can't make it** in **Next raid**. Click the same choice again to clear it. Replies apply to that date only. Leaders on the roster can respond with **My reply** in Schedules.
- Filter **Availability** by reply or choose **No reply** to see who still needs to respond. **Access unverified** means Wendigo cannot confirm Raid access for that character, including guests. These players are counted separately. Only a **Declined** reply means someone has said they cannot come.
- In **Options → Raid Teams → Teams**, use **Hide setup** to give the player list more space. **Show setup** brings back the team settings. Hover over a shortened leader list to see all names.
- Open **Edit roster** from Raid or **Open roster** from Teams. Widen the editor to see party numbers and attendance. Click a player, party, next raid or role heading to sort the list. Sorting leaves party assignments unchanged. **Fit to roster** temporarily adjusts the height. **Restore size** or reopening the editor returns to your saved size. Drag the bottom-right corner to save a new size.
- Use the same 0.32.1 or newer build for consistent weekly scheduling. Older clients can still sync the earlier modules. A compatible guildmate can receive and store your reply, then pass it to the leader when they come online. You and the leader do not have to be online together. If nobody receives your reply, open the game again when a compatible guildmate is online. There is no server inbox. The UI limits who can view replies, but guild clients store and relay the data. Keep notes suitable for the guild.

## Planning and forming a raid

Choose a team and numbered raid in **Raid → Groups**. Warchiefs, Chieftains and assigned leaders can arrange that raid. **Edit roster** opens the member and role editor. Use **Party roster** there to come back to the same group.

1. Drag a player to an empty seat to move them, or onto another player to swap their seats. Alternatively, click **More → Move player**, the player, then the destination. The plan saves and syncs per team and numbered raid. Other leaders need version 0.30.0 or newer to share plans. Existing rosters start in alphabetical order. Replacements take the original player's seat.
2. Click **Invite All** and confirm to invite the listed players, including those outside the current filter. Wendigo skips you, current group members, known offline players and recent invites. For a large roster, the first few invitations can go out while solo. When someone joins, Wendigo requests raid conversion and waits for WoW before continuing. Accept any conversion prompt WoW shows. An invitation request does not guarantee acceptance.
3. Once players have joined, click **Assign Groups** and confirm. If the group is still a party and the plan needs more than one party, the confirmation includes conversion to a raid. As the in-game raid leader or an assistant, you can apply the planned parties out of combat. Wendigo moves present players, swaps seats between full parties and leaves unlisted players in place. It reports absent players and blocked seats. Run it again after late arrivals. WoW controls the order of names within each party.

Editing the plan never sends invites or changes the live raid. Use **Stop invites** or **Stop moves** to cancel remaining work. Leaving Raid or entering combat also stops the current action. Actions already performed stay in effect. If seats show **Awaiting sync**, Wendigo requests the missing roster entries automatically. Wait for those entries before applying the plan.

## Raid roster swaps

In **Options → Raid Teams → Teams**, select the team and numbered raid group you manage. Click **Swap** beside the player who needs cover. Choose a guild member, enter a guest's full character name, or click **Use target**. Choose **1 night** (12 hours), **1 week** (7 days), or **1 month** (30 days), then click **Start swap**.

For a lasting change, choose **Permanent**, click **Replace player**, and confirm. The replacement becomes a regular roster entry with no expiry. For timed swaps, the original player returns automatically at the displayed local time, even after a reload. Click **End swap** to bring them back sooner.

Both types of swap affect the selected group only. The replacement takes the spot's main role and offrole. Each player keeps their own loot history and +1 totals. Raid Leader permissions stay with the assigned leaders.

Guild members need v0.28.41 or newer to see temporary replacements. Guests can roll in the raid without installing the addon.

## Filtering the loot audit

In **Options → Loot → Audit**, choose a **Team**, then combine **Raid group**, **Entry type**, and **Player** to narrow the history. Raid Leaders see only the numbered groups they manage. The player list includes guests and former members with records in the selected groups. Transfers appear under both players.

**Entry type** defaults to **All entries**. Choose **Manual adjustments** for manual allocations, transfers, and removals. **Clear filters** keeps your selected team.

Use **Related entries** to follow one allocation through transfers and removals, oldest first. Other copies of the same item stay separate. **Back to results** restores the filtered list.

## Starting loot tracking

When you enter a supported raid as both Raid Leader and Master Looter, Wendigo suggests a team and numbered group. Check the names and click **Enable** to start tracking. **Not now** leaves tracking off.

The suggestion compares the live raid with the groups you lead in that instance, including temporary replacements. When rosters tie, Wendigo checks the schedule, then your leadership assignment and roster membership. A scheduled raid counts from invite time until four hours after its start.

If the match is unclear or you want to change it, click **Open Raid**, select the team and numbered group, and click **Enable loot tracking**. Confirm the group in the prompt. Changes to the live roster never move an active session to a different group.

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
