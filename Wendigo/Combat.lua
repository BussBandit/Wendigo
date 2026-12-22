local _, W = ...
W.MAX_STATS = 1000
W.MAX_MATCHUPS = 10000
W.MAX_RECENT_KILLS = 100
W.MAX_RECENT_DEATHS = 100
W.MAX_PERIOD_STATS = 4000
W.MAX_PERIOD_MATCHUPS = 40000
W.MAX_KILL_DELETIONS = 5000
W.MAX_CORRECTIONS = 5000
local seen, recentKills, pendingKills, combatUnits = {}, {}, {}, {}
local seenCount = 0
local combatSerial = 0
local IDENTITY_LIFETIME = 600
W.combatStatus = { events = 0, honorEvents = 0, kills = 0, last = "No player kill event received this session." }
local deathSerial, waitingDeath, recapFingerprint = 0, false, nil

local function PublicString(value)
    return W.IsPublic(value) and type(value) == "string" and value ~= ""
end

function W.ResetCombat()
    seen, recentKills, pendingKills = {}, {}, {}
    seenCount = 0
    combatSerial = combatSerial + 1
    deathSerial, waitingDeath, recapFingerprint = deathSerial + 1, false, nil
end

function W.ValidStat(member, kills, deaths)
    return W.Normalize(member) == member and type(member) == "string"
        and type(kills) == "number" and kills >= 0 and kills <= 1000000000 and kills == math.floor(kills)
        and type(deaths) == "number" and deaths >= 0 and deaths <= 1000000000 and deaths == math.floor(deaths)
end

function W.StatCount()
    local indexed=W.SyncCount("stats")
    if indexed then return indexed end
    local count = 0
    if W.data then for _ in pairs(W.data.stats) do count = count + 1 end end
    return count
end

function W.MergeStat(member, kills, deaths)
    if not W.data or not W.ValidStat(member, kills, deaths) then return false end
    local old = W.data.stats[member]
    if not old and W.StatCount() >= W.MAX_STATS then return W.SyncFull("stats") end
    if old and old.kills >= kills and old.deaths >= deaths then return false end
    W.data.stats[member] = { kills = math.max(old and old.kills or 0, kills), deaths = math.max(old and old.deaths or 0, deaths) }
    W.SyncChanged("stats",member)
    return true
end

function W.GetStat(member)
    local stat = W.data and W.data.stats[member]
    return W.AdjustStat(member, "kills", stat and stat.kills or 0), W.AdjustStat(member, "deaths", stat and stat.deaths or 0)
end

function W.PeriodStart(period, stamp)
    stamp = stamp or GetServerTime()
    local day = math.floor(stamp / 86400)
    if period == "week" then return (day - (day + 3) % 7) * 86400 end
    if period == "month" then
        local utc = date("!*t", stamp)
        return (day - utc.day + 1) * 86400
    end
end

function W.PeriodStatKey(member, period, start)
    return member .. "|" .. period .. "|" .. start
end

function W.ValidPeriodStat(record)
    return type(record) == "table" and W.ValidStat(record.member, record.kills, record.deaths)
        and (record.period == "week" or record.period == "month")
        and type(record.start) == "number" and record.start >= 0 and record.start % 1 == 0
        and record.start <= W.PeriodStart(record.period)
        and W.PeriodStart(record.period, record.start) == record.start
end

local function RelevantPeriod(record)
    if not W.ValidPeriodStat(record) then return false end
    local current = W.PeriodStart(record.period)
    local previous = record.period == "week" and current - 604800 or W.PeriodStart("month", current - 1)
    return record.start >= previous
end

W.RelevantSyncPeriod=RelevantPeriod

function W.PeriodStatList()
    local list = {}
    if W.data then
        for _, record in pairs(W.data.periodStats) do
            if RelevantPeriod(record) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b)
        if a.period ~= b.period then return a.period < b.period end
        if a.start ~= b.start then return a.start < b.start end
        return a.member < b.member
    end)
    return list
end

function W.PrunePeriodStats()
    if not W.data then return end
    for key, record in pairs(W.data.periodStats) do
        if not RelevantPeriod(record) or key ~= W.PeriodStatKey(record.member, record.period, record.start) then W.data.periodStats[key] = nil;W.SyncChanged("periodStats",key) end
    end
end

function W.MergePeriodStat(record)
    if not W.data or not RelevantPeriod(record) then return false end
    local key = W.PeriodStatKey(record.member, record.period, record.start)
    local old = W.data.periodStats[key]
    if old and W.ValidPeriodStat(old) and old.kills >= record.kills and old.deaths >= record.deaths then return false end
    local count=W.SyncCount("periodStats")
    if not count then W.PrunePeriodStats() end
    if not old then
        if not count then
            count=0
            for _ in pairs(W.data.periodStats) do count = count + 1 end
        end
        if count >= W.MAX_PERIOD_STATS then return W.SyncFull("periodStats") end
    end
    W.data.periodStats[key] = { member = record.member, period = record.period, start = record.start,
        kills = math.max(old and old.kills or 0, record.kills), deaths = math.max(old and old.deaths or 0, record.deaths) }
    W.SyncChanged("periodStats",key)
    return true
end

function W.SeedPeriodStats()
    if not W.data or not W.player or W.data.periodSeeded[W.player] then return end
    local seeds = {}
    for _, kill in ipairs(W.DatedKillList()) do
        if kill.member == W.player then
            for _, period in ipairs({ "week", "month" }) do
                local start = W.PeriodStart(period, kill.timestamp)
                local key = W.PeriodStatKey(W.player, period, start)
                local seed = seeds[key] or { member = W.player, period = period, start = start, kills = 0, deaths = 0 }
                seed.kills = seed.kills + 1
                seeds[key] = seed
            end
        end
    end
    for _, death in ipairs(W.DatedDeathList()) do
        if death.member == W.player then
            for _, period in ipairs({ "week", "month" }) do
                local start = W.PeriodStart(period, death.timestamp)
                local key = W.PeriodStatKey(W.player, period, start)
                local seed = seeds[key] or { member = W.player, period = period, start = start, kills = 0, deaths = 0 }
                seed.deaths = seed.deaths + 1
                seeds[key] = seed
            end
        end
    end
    for _, seed in pairs(seeds) do W.MergePeriodStat(seed) end
    W.data.periodSeeded[W.player] = GetServerTime()
end

local function CountPeriod(field, timestamp)
    for _, period in ipairs({ "week", "month" }) do
        local start = W.PeriodStart(period, timestamp)
        local key = W.PeriodStatKey(W.player, period, start)
        local old = W.data.periodStats[key]
        local record = { member = W.player, period = period, start = start, kills = old and old.kills or 0, deaths = old and old.deaths or 0 }
        record[field] = record[field] + 1
        if W.MergePeriodStat(record) and W.BroadcastPeriodStat then W.BroadcastPeriodStat(W.data.periodStats[key]) end
    end
end

function W.PeriodLeaderboard(period)
    if period == "all" then return W.Leaderboard("kills") end
    local start = W.PeriodStart(period)
    if not start then return {} end
    local recent, deaths, members = {}, {}, {}
    for _, kill in ipairs(W.DatedKillList()) do
        if W.PeriodStart(period, kill.timestamp) == start then recent[kill.member] = (recent[kill.member] or 0) + 1 end
    end
    for _, death in ipairs(W.DatedDeathList()) do
        if W.PeriodStart(period, death.timestamp) == start then deaths[death.member] = (deaths[death.member] or 0) + 1 end
    end
    if W.data then
        for member in pairs(W.roster) do
            local stat = W.data.periodStats[W.PeriodStatKey(member, period, start)]
            members[#members + 1] = { name = member,
                kills = W.AdjustStat(member, "kills", math.max(stat and stat.kills or 0, recent[member] or 0), period, start),
                deaths = W.AdjustStat(member, "deaths", math.max(stat and stat.deaths or 0, deaths[member] or 0), period, start) }
        end
    end
    table.sort(members, function(a, b)
        if a.kills ~= b.kills then return a.kills > b.kills end
        return a.name < b.name
    end)
    return members
end

function W.ValidMatch(member, name, kind, kills, deaths)
    if not W.ValidStat(member, kills, deaths) or (kind ~= "player" and kind ~= "guild") then return false end
    local normalized
    if kind == "guild" then normalized = W.NormalizeGuild(name) else normalized = W.Normalize(name) end
    return type(name) == "string" and normalized == name
end

function W.MatchCount()
    local indexed=W.SyncCount("matchups")
    if indexed then return indexed end
    local count = 0
    if W.data then for _ in pairs(W.data.matchups) do count = count + 1 end end
    return count
end

function W.MatchKey(member, name, kind)
    return member .. "|" .. W.RecordKey(name, kind)
end

function W.MergeMatch(member, name, kind, kills, deaths)
    if not W.data or not W.ValidMatch(member, name, kind, kills, deaths) then return false end
    local key = W.MatchKey(member, name, kind)
    local old = W.data.matchups[key]
    if not old and W.MatchCount() >= W.MAX_MATCHUPS then return W.SyncFull("matchups") end
    if old and old.kills >= kills and old.deaths >= deaths then return false end
    W.data.matchups[key] = { member = member, name = name, kind = kind,
        kills = math.max(old and old.kills or 0, kills), deaths = math.max(old and old.deaths or 0, deaths) }
    W.SyncChanged("matchups",key)
    return true
end

function W.PeriodMatchKey(record)
    return W.MatchKey(record.member, record.name, record.kind) .. "|" .. record.period .. "|" .. record.start
end

function W.ValidPeriodMatch(record)
    return W.ValidPeriodStat(record) and W.ValidMatch(record.member, record.name, record.kind, record.kills, record.deaths)
end

function W.PrunePeriodMatches()
    if not W.data then return end
    for key, record in pairs(W.data.periodMatchups) do
        if not W.ValidPeriodMatch(record) or not RelevantPeriod(record) or key ~= W.PeriodMatchKey(record) then W.data.periodMatchups[key] = nil;W.SyncChanged("periodMatchups",key) end
    end
end

function W.PeriodMatchList()
    local list = {}
    if W.data then
        for _, record in pairs(W.data.periodMatchups) do
            if W.ValidPeriodMatch(record) and RelevantPeriod(record) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b) return W.PeriodMatchKey(a) < W.PeriodMatchKey(b) end)
    return list
end

function W.MergePeriodMatch(record)
    if not W.data or not W.ValidPeriodMatch(record) or not RelevantPeriod(record) then return false end
    local key = W.PeriodMatchKey(record)
    local old = W.data.periodMatchups[key]
    if old and old.kills >= record.kills and old.deaths >= record.deaths then return false end
    if not old then
        local count=W.SyncCount("periodMatchups")
        if not count then
            W.PrunePeriodMatches()
            count=0
            for _ in pairs(W.data.periodMatchups) do count = count + 1 end
        end
        if count >= W.MAX_PERIOD_MATCHUPS then return W.SyncFull("periodMatchups") end
    end
    W.data.periodMatchups[key] = { member = record.member, name = record.name, kind = record.kind, period = record.period, start = record.start,
        kills = math.max(old and old.kills or 0, record.kills), deaths = math.max(old and old.deaths or 0, record.deaths) }
    W.SyncChanged("periodMatchups",key)
    return true
end

 
 
function W.SeedMatchHistory()
    if not W.data then return end
    local lifetime, periods = {}, {}
    for _, item in ipairs(W.CombatHistoryList()) do
        local event, field = item.record, item.kind == "kill" and "kills" or "deaths"
        for _, kind in ipairs({ "player", "guild" }) do
            local name = kind == "player" and item.opponent or event.guild
            if name and name ~= "" then
                local key = W.MatchKey(event.member, name, kind)
                local total = lifetime[key] or { member = event.member, name = name, kind = kind, kills = 0, deaths = 0 }
                total[field] = total[field] + 1; lifetime[key] = total
                for _, period in ipairs({ "week", "month" }) do
                    local record = { member = event.member, name = name, kind = kind, period = period, start = W.PeriodStart(period, event.timestamp), kills = 0, deaths = 0 }
                    local pkey = W.PeriodMatchKey(record)
                    record = periods[pkey] or record
                    record[field] = record[field] + 1; periods[pkey] = record
                end
            end
        end
    end
    for _, record in pairs(lifetime) do W.MergeMatch(record.member, record.name, record.kind, record.kills, record.deaths) end
    for _, record in pairs(periods) do W.MergePeriodMatch(record) end
end

function W.MatchLeaderboard(name, kind, period)
    local list = {}
    if not W.data or (period ~= "all" and period ~= "week" and period ~= "month") then return list end
    local start = period ~= "all" and W.PeriodStart(period)
    local source = period == "all" and W.data.matchups or W.data.periodMatchups
    for _, record in pairs(source) do
        if record.name == name and record.kind == kind and (period == "all" or (record.period == period and record.start == start))
            and (record.kills > 0 or record.deaths > 0) then
            local kills = W.AdjustStat(record.member, "kills", record.kills, period, start, name, kind)
            local deaths = W.AdjustStat(record.member, "deaths", record.deaths, period, start, name, kind)
            if kills > 0 or deaths > 0 then list[#list + 1] = { name = record.member, kills = kills, deaths = deaths } end
        end
    end
    table.sort(list, function(a, b)
        if a.kills ~= b.kills then return a.kills > b.kills end
        if a.deaths ~= b.deaths then return a.deaths < b.deaths end
        return a.name < b.name
    end)
    return list
end

function W.GuildTotal(name, kind)
    local kills, deaths = 0, 0
    if W.data then
        for _, match in pairs(W.data.matchups) do
            if match.name == name and match.kind == (kind or "player") then
                kills = kills + W.AdjustStat(match.member, "kills", match.kills, "all", 0, name, kind)
                deaths = deaths + W.AdjustStat(match.member, "deaths", match.deaths, "all", 0, name, kind)
            end
        end
    end
    return kills, deaths
end

function W.RatioText(name, kind, compact)
    local kills, deaths = W.GuildTotal(name, kind)
    if compact and kills==0 and deaths==0 then return "—" end
    return string.format("%d / %d (%s)", kills, deaths, deaths > 0 and string.format("%.2f", kills / deaths) or "N/A")
end

function W.RecentKillKey(record)
    return record.member .. ":" .. record.sequence
end

function W.ValidRecentKill(record)
    return type(record) == "table" and W.ValidStat(record.member, record.sequence, 0) and record.sequence >= 1
        and type(record.timestamp) == "number" and record.timestamp >= 1 and record.timestamp % 1 == 0
        and record.timestamp <= GetServerTime() + 300
        and type(record.victim) == "string" and W.Normalize(record.victim) == record.victim
        and type(record.guild) == "string" and (record.guild == "" or W.NormalizeGuild(record.guild) == record.guild)
        and (record.source == "kill" or record.source == "honor")
end

function W.ValidRecentDeath(record)
    return type(record) == "table" and W.ValidStat(record.member, 0, record.sequence) and record.sequence >= 1
        and type(record.timestamp) == "number" and record.timestamp >= 1 and record.timestamp % 1 == 0
        and record.timestamp <= GetServerTime() + 300
        and type(record.killer) == "string" and W.Normalize(record.killer) == record.killer
        and type(record.guild) == "string" and (record.guild == "" or W.NormalizeGuild(record.guild) == record.guild)
        and record.source == "recap"
end

function W.ValidKillDeletion(record)
    return type(record) == "table" and W.ValidStat(record.member, record.sequence, 0) and record.sequence >= 1
        and type(record.actor) == "string" and W.Normalize(record.actor) == record.actor
        and type(record.rank) == "string" and #record.rank <= 40 and W.Clean(record.rank, 40) == record.rank
        and W.DashboardAllowedRank(record.rank)
        and type(record.revision) == "number" and record.revision >= 1 and record.revision <= 1099511627776 and record.revision % 1 == 0
        and type(record.removedAt) == "number" and record.removedAt >= 1 and record.removedAt <= GetServerTime() + 300 and record.removedAt % 1 == 0
        and type(record.timestamp) == "number" and record.timestamp >= 1 and record.timestamp <= record.removedAt + 300 and record.timestamp % 1 == 0
end

local function HistoryStores(kind)
    if kind == "death" then return W.data.deathDeletions, W.data.recentDeaths, W.ValidRecentDeath end
    return W.data.killDeletions, W.data.recentKills, W.ValidRecentKill
end

local function GetHistoryDeletion(kind, key)
    if not W.data then return end
    local store = HistoryStores(kind)
    local deletion = store[key]
    if W.ValidKillDeletion(deletion) then return deletion end
end

function W.GetKillDeletion(key) return GetHistoryDeletion("kill", key) end
function W.GetDeathDeletion(key) return GetHistoryDeletion("death", key) end

local function HistoryDeletionList(kind)
    local list = {}
    if W.data then
        local store = HistoryStores(kind)
        for key, record in pairs(store) do
            if W.ValidKillDeletion(record) and key == W.RecentKillKey(record) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b)
        if a.removedAt ~= b.removedAt then return a.removedAt > b.removedAt end
        if a.member ~= b.member then return a.member < b.member end
        return a.sequence > b.sequence
    end)
    return list
end

function W.KillDeletionList() return HistoryDeletionList("kill") end
function W.DeathDeletionList() return HistoryDeletionList("death") end

local function MergeHistoryDeletion(kind, record)
    if not W.data or not W.ValidKillDeletion(record) then return false end
    local deletions, history = HistoryStores(kind)
    local key = W.RecentKillKey(record)
    local old = GetHistoryDeletion(kind, key)
    if old then
        local newer
        if record.revision ~= old.revision then newer = record.revision > old.revision
        elseif record.actor ~= old.actor then newer = record.actor > old.actor
        elseif record.removedAt ~= old.removedAt then newer = record.removedAt > old.removedAt
        elseif record.timestamp ~= old.timestamp then newer = record.timestamp > old.timestamp
        else newer = record.rank > old.rank end
        if not newer then return false end
    elseif (W.SyncCount(kind=="death" and "deathDeletions" or "killDeletions") or #HistoryDeletionList(kind)) >= W.MAX_KILL_DELETIONS then
        return W.SyncFull(kind=="death" and "deathDeletions" or "killDeletions")
    end
    W.SeedMatchHistory()
    deletions[key] = record
    history[key] = nil
    W.SyncChanged(kind=="death" and "deathDeletions" or "killDeletions",key)
    W.SyncChanged(kind=="death" and "recentDeaths" or "recentKills",key)
    W.data.clock = math.max(W.data.clock, record.revision)
    return true
end

function W.MergeKillDeletion(record) return MergeHistoryDeletion("kill", record) end
function W.MergeDeathDeletion(record) return MergeHistoryDeletion("death", record) end

function W.DeleteHistoryRecord(kind, member, sequence)
    if not W.CanManageDashboard() then W.Print("Only Warchief and Chieftain can delete combat history."); return false end
    if kind ~= "kill" and kind ~= "death" then return false end
    if not W.ValidStat(member, sequence, 0) or sequence < 1 then return false end
    local _, history, validate = HistoryStores(kind)
    local key = member .. ":" .. sequence
    local entry = history[key]
    if not validate(entry) or GetHistoryDeletion(kind, key) then W.Print("That history record is no longer available."); return false end
    if #HistoryDeletionList(kind) >= W.MAX_KILL_DELETIONS then
        W.Print("History removal storage is full. Existing removals are retained to prevent old records returning.")
        return false
    end
    local record = { member = member, sequence = sequence, timestamp = entry.timestamp, actor = W.player,
        rank = W.roster[W.player].rank, revision = W.data.clock + 1, removedAt = GetServerTime() }
    if not MergeHistoryDeletion(kind, record) then return false end
    local broadcast = kind == "death" and W.BroadcastDeathDeletion or W.BroadcastKillDeletion
    if broadcast then broadcast(record) end
    if W.RefreshUI then W.RefreshUI() end
    W.Print("Removed " .. W.DisplayName(entry.victim or entry.killer) .. " from combat history. K/D totals are unchanged.")
    return true
end

function W.DeleteRecentKill(member, sequence) return W.DeleteHistoryRecord("kill", member, sequence) end
function W.DeleteRecentDeath(member, sequence) return W.DeleteHistoryRecord("death", member, sequence) end

function W.RecentKillList(limit)
    local list = {}
    if W.data and W.data.recentKills then
        for _, record in pairs(W.data.recentKills) do
            if W.ValidRecentKill(record) and not W.GetKillDeletion(W.RecentKillKey(record)) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b)
        if a.timestamp ~= b.timestamp then return a.timestamp > b.timestamp end
        if a.member ~= b.member then return a.member < b.member end
        return a.sequence > b.sequence
    end)
    if limit then for index = #list, limit + 1, -1 do list[index] = nil end end
    return list
end

function W.DatedKillList()
     
     
    local list = W.RecentKillList()
    for _, record in ipairs(W.KillDeletionList()) do
        list[#list + 1] = { member = record.member, sequence = record.sequence, timestamp = record.timestamp }
    end
    return list
end

function W.PruneRecentKills()
    if not W.data then return end
    for key, record in pairs(W.data.recentKills) do
        if not W.ValidRecentKill(record) or key ~= W.RecentKillKey(record) or W.GetKillDeletion(key) then W.data.recentKills[key] = nil;W.SyncChanged("recentKills",key) end
    end
    local list = W.RecentKillList()
    for index = W.MAX_RECENT_KILLS + 1, #list do local key=W.RecentKillKey(list[index]);W.data.recentKills[key] = nil;W.SyncChanged("recentKills",key) end
end

function W.MergeRecentKill(record)
    if not W.data or not W.ValidRecentKill(record) then return false end
    local key = W.RecentKillKey(record)
    if W.GetKillDeletion(key) then return false end
    local old = W.data.recentKills[key]
    if old and W.ValidRecentKill(old) then
        local newer
        if record.timestamp ~= old.timestamp then newer = record.timestamp > old.timestamp
        elseif record.victim ~= old.victim then newer = record.victim > old.victim
        elseif record.guild ~= old.guild then newer = record.guild > old.guild
        else newer = record.source > old.source end
        if not newer then return false end
    end
    W.data.recentKills[key] = record
    W.SeedMatchHistory()
    W.PruneRecentKills()
    W.SyncChanged("recentKills",key)
    return W.data.recentKills[key] == record
end

function W.RecentDeathList(limit)
    local list = {}
    if W.data then
        for _, record in pairs(W.data.recentDeaths) do
            if W.ValidRecentDeath(record) and not W.GetDeathDeletion(W.RecentKillKey(record)) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b)
        if a.timestamp ~= b.timestamp then return a.timestamp > b.timestamp end
        if a.member ~= b.member then return a.member < b.member end
        return a.sequence > b.sequence
    end)
    if limit then for index = #list, limit + 1, -1 do list[index] = nil end end
    return list
end

function W.DatedDeathList()
    local list = W.RecentDeathList()
    for _, record in ipairs(W.DeathDeletionList()) do
        list[#list + 1] = { member = record.member, sequence = record.sequence, timestamp = record.timestamp }
    end
    return list
end

function W.PruneRecentDeaths()
    if not W.data then return end
    for key, record in pairs(W.data.recentDeaths) do
        if not W.ValidRecentDeath(record) or key ~= W.RecentKillKey(record) or W.GetDeathDeletion(key) then W.data.recentDeaths[key] = nil;W.SyncChanged("recentDeaths",key) end
    end
    local list = W.RecentDeathList()
    for index = W.MAX_RECENT_DEATHS + 1, #list do local key=W.RecentKillKey(list[index]);W.data.recentDeaths[key] = nil;W.SyncChanged("recentDeaths",key) end
end

function W.MergeRecentDeath(record)
    if not W.data or not W.ValidRecentDeath(record) then return false end
    local key = W.RecentKillKey(record)
    if W.GetDeathDeletion(key) then return false end
    local old = W.data.recentDeaths[key]
    if old and W.ValidRecentDeath(old) then
        local newer
        if record.timestamp ~= old.timestamp then newer = record.timestamp > old.timestamp
        elseif record.killer ~= old.killer then newer = record.killer > old.killer
        else newer = record.guild > old.guild end
        if not newer then return false end
    end
    W.data.recentDeaths[key] = record
    W.SeedMatchHistory()
    W.PruneRecentDeaths()
    W.SyncChanged("recentDeaths",key)
    return W.data.recentDeaths[key] == record
end

function W.CombatHistoryList(filter, query)
    local list = {}
    query = string.lower(query or "")
    for _, kind in ipairs({ "kill", "death" }) do
        if not filter or filter == "all" or filter == kind then
            local entries = kind == "kill" and W.RecentKillList() or W.RecentDeathList()
            for _, record in ipairs(entries) do
                local opponent = record.victim or record.killer
                local text = W.DisplayName(record.member) .. " " .. W.DisplayName(opponent) .. " " .. W.DisplayName(record.guild, "guild")
                if query == "" or string.lower(text):find(query, 1, true) then
                    list[#list + 1] = { kind = kind, record = record, opponent = opponent }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.record.timestamp ~= b.record.timestamp then return a.record.timestamp > b.record.timestamp end
        if a.record.member ~= b.record.member then return a.record.member < b.record.member end
        if a.kind ~= b.kind then return a.kind < b.kind end
        return a.record.sequence > b.record.sequence
    end)
    return list
end

local function Count(field, matches, timestamp, identity)
    if not W.data or not W.roster[W.player] then return false end
    local raw = W.data.stats[W.player]
    local kills, deaths = raw and raw.kills or 0, raw and raw.deaths or 0
    if field == "kills" then kills = kills + 1 else deaths = deaths + 1 end
    if not W.MergeStat(W.player, kills, deaths) then return false end
    if W.BroadcastStat then W.BroadcastStat(W.player, kills, deaths) end
    CountPeriod(field, timestamp or GetServerTime())
    local targets, unique = {}, {}
    local function Target(name, kind)
        if not name then return end
        local key = W.RecordKey(name, kind)
        if not unique[key] then targets[#targets + 1] = { name = name, kind = kind }; unique[key] = true end
    end
    for _, record in ipairs(matches) do Target(record.name, W.Kind(record)) end
    if identity then Target(identity.name, "player"); Target(identity.guild, "guild") end
    for _, record in ipairs(targets) do
        local kind = W.Kind(record)
        local key = W.MatchKey(W.player, record.name, kind)
        local old = W.data.matchups[key]
        local k, d = old and old.kills or 0, old and old.deaths or 0
        if field == "kills" then k = k + 1 else d = d + 1 end
        if W.MergeMatch(W.player, record.name, kind, k, d) and W.BroadcastMatch then
            W.BroadcastMatch(W.data.matchups[key])
        end
        for _, period in ipairs({ "week", "month" }) do
            local stat = { member = W.player, name = record.name, kind = kind, period = period, start = W.PeriodStart(period, timestamp), kills = 0, deaths = 0 }
            local previous = W.data.periodMatchups[W.PeriodMatchKey(stat)]
            stat.kills, stat.deaths = previous and previous.kills or 0, previous and previous.deaths or 0
            stat[field] = stat[field] + 1
            if W.MergePeriodMatch(stat) and W.BroadcastPeriodMatch then W.BroadcastPeriodMatch(W.data.periodMatchups[W.PeriodMatchKey(stat)]) end
        end
    end
    if W.RefreshUI then W.RefreshUI() end
    return true
end

 
function W.ObserveCombatUnit(unit)
    local player = UnitIsPlayer(unit)
    if not W.IsPublic(player) or not player then return end
    local guid = UnitGUID(unit)
    if not PublicString(guid) or not guid:match("^Player%-") then return end
    local name = W.UnitName(unit)
    if not name then return end
    local now, cached = GetTime(), seen[guid]
    local guild, guildTime = W.UnitGuild(unit), now
    if not guild and cached and cached.name == name and cached.guildTime and now - cached.guildTime <= IDENTITY_LIFETIME then
        guild, guildTime = cached.guild, cached.guildTime
    end
    local faction = W.UnitFaction(unit)
    if not cached and seenCount < 512 then
        cached = {}
        seen[guid] = cached
        seenCount = seenCount + 1
    end
    if cached then
        cached.name, cached.guild, cached.guildTime = name, guild, guildTime
        cached.time, cached.faction = now, faction
    end
    return name, guild, faction
end

function W.ObservedUnitGuild(unit)
    local guid=UnitGUID(unit)
    if not PublicString(guid) then return end
    local entry=seen[guid]
    if entry and entry.guildTime and GetTime()-entry.guildTime<=IDENTITY_LIFETIME and W.UnitName(unit)==entry.name then return entry.guild end
end

local function ObserveVisibleUnits()
    for _, unit in ipairs({ "target", "mouseover", "focus", "softenemy" }) do W.ObserveCombatUnit(unit) end
    for unit in pairs(combatUnits) do W.ObserveCombatUnit(unit) end
end

local function Identity(guid)
    if not PublicString(guid) or not guid:match("^Player%-") then return end
    local cached = seen[guid]
    if cached and GetTime() - cached.time <= IDENTITY_LIFETIME then
        return { name = cached.name, guild = cached.guildTime and GetTime() - cached.guildTime <= IDENTITY_LIFETIME and cached.guild or nil, faction=cached.faction }
    end
    if GetPlayerInfoByGUID then
        local ok, _, _, _, _, _, name, realm = pcall(GetPlayerInfoByGUID, guid)
        if ok and PublicString(name) and W.IsPublic(realm) then
            if not realm or realm == "" then realm = W.realm end
            local key = type(realm) == "string" and W.Normalize(name .. "-" .. realm:gsub("%s", ""))
            if key then return { name = key } end
        end
    end
end

local function IdentityMatches(identity)
    if not identity or not W.ModuleEnabled("blacklist") then return end
    local matches = {}
    local player = W.Find(identity.name)
    local guild = identity.guild and W.Find(identity.guild, "guild")
    if player then matches[#matches + 1] = player end
    if guild then matches[#matches + 1] = guild end
    if #matches > 0 then return matches end
end

local function Matches(guid, sourceName)
    if not PublicString(guid) or not guid:match("^Player%-") then return end
    local identity = Identity(guid)
    if not identity and PublicString(sourceName) then
        local name = W.Normalize(sourceName)
        if name then identity = { name = name } end
    end
    return IdentityMatches(identity), identity
end

local function RecentlyCounted(identity, guid)
    local now = GetTime()
    return (guid and recentKills[guid] and now - recentKills[guid] < 5)
        or (identity and recentKills["name:" .. identity.name] and now - recentKills["name:" .. identity.name] < 5)
end

local function RecordedKill(identity, guid, source, timestamp)
    if guid then recentKills[guid] = GetTime() end
    if identity then recentKills["name:" .. identity.name] = GetTime() end
    W.combatStatus.kills = W.combatStatus.kills + 1
    if identity then
        local sequence = W.data.stats[W.player].kills
        local record = { member = W.player, sequence = sequence, timestamp = timestamp or GetServerTime(),
            victim = identity.name, guild = identity.guild or "", source = source }
        if W.MergeRecentKill(record) and W.BroadcastRecentKill then W.BroadcastRecentKill(record) end
        if W.RefreshUI then W.RefreshUI() end
    end
    W.combatStatus.last = "Recorded blacklist kill" .. (source == "honor" and " credit" or "") .. ": " .. W.DisplayName(identity and identity.name) .. (source == "honor" and " (honorable kill)" or "")
    W.Print(W.combatStatus.last .. ".")
end

local function EligibleEntries()
    local eligible = {}
    if not W.ModuleEnabled("blacklist") then return eligible end
    for key, record in pairs(W.data.records) do if not record.deleted then eligible[key] = true end end
    return eligible
end

local function EligibleMatches(matches, eligible)
    local allowed = {}
    for _, record in ipairs(matches or {}) do
        if eligible[W.RecordKey(record.name, W.Kind(record))] then allowed[#allowed + 1] = record end
    end
    return allowed
end

function W.OnPartyKill(attacker, victim)
    W.combatStatus.events = W.combatStatus.events + 1
    if not PublicString(attacker) or not PublicString(victim) then
        W.combatStatus.last = "Kill event skipped: the client did not expose readable kill identities."
        return
    end
    if not victim:match("^Player%-") then return end
    local player, pet = UnitGUID("player"), UnitGUID("pet")
    if not PublicString(player) then W.combatStatus.last = "Kill event skipped: your GUID was unavailable."; return end
    if attacker ~= player and (not PublicString(pet) or attacker ~= pet) then
        W.combatStatus.last = "Player kill belongs to another party member."
        return
    end
     
    if (recentKills[victim] and GetTime() - recentKills[victim] < 5) or pendingKills[victim] then return end
    if not W.data then W.combatStatus.last = "Kill event skipped: no active guild blacklist."; return end
    local eligible = EligibleEntries()
    local pending = { guild = W.guildKey, serial = combatSerial, timestamp = GetServerTime() }
    pending.bounties=W.BountyEligible(pending.timestamp)
    pendingKills[victim] = pending
    local function Try(attempt)
        if pendingKills[victim] ~= pending or pending.guild ~= W.guildKey or pending.serial ~= combatSerial then return end
        ObserveVisibleUnits()
        local identity = Identity(victim)
        if RecentlyCounted(identity, victim) then pendingKills[victim] = nil; return end
        local allowed = EligibleMatches(IdentityMatches(identity), eligible)
        local bounty=W.RecordBountyKill(identity,"kill",pending.timestamp,pending.bounties)
        if #allowed > 0 and Count("kills", allowed, pending.timestamp, identity) then
            pendingKills[victim] = nil
            RecordedKill(identity, victim, "kill", pending.timestamp)
            return
        elseif bounty then
            pendingKills[victim]=nil;recentKills[victim]=GetTime();recentKills["name:"..identity.name]=GetTime()
            W.combatStatus.last="Recorded bounty kill credit: "..W.DisplayName(identity.name);return
        end
        W.combatStatus.last = #allowed > 0 and "Kill waiting for your guild roster." or "Kill waiting for a matching full player name or guild."
        if attempt < 4 then
            if attempt == 1 and not W.roster[W.player] then W.RequestRoster() end
            C_Timer.After(({ 0.25, 0.75, 1.5 })[attempt], function() Try(attempt + 1) end)
        else
            pendingKills[victim] = nil
            W.combatStatus.last = #allowed > 0 and "Kill skipped: your guild roster did not load." or "Kill skipped: no readable matching player/guild blacklist entry."
        end
    end
    Try(1)
end

local function PlainChat(text)
    return text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
end

local function HonorPattern(format)
     
    local parts, position, argument, captures, nameCapture = { "^" }, 1, 0, 0, nil
    format = PlainChat(format)
    while position <= #format do
        local char = format:sub(position, position)
        if char == "%" then
            if format:sub(position + 1, position + 1) == "%" then
                parts[#parts + 1], position = "%%", position + 2
            else
                local number, spec, finish = format:sub(position):match("^%%(%d+)%$([sd])()")
                if not number then
                    spec, finish = format:sub(position):match("^%%([sd])()")
                    argument = argument + 1
                    number = argument
                end
                if not spec then return end
                captures = captures + 1
                if tonumber(number) == 1 and spec == "s" then nameCapture = captures end
                parts[#parts + 1] = spec == "d" and "(%d+)" or "(.-)"
                position = position + finish - 1
            end
        else
            parts[#parts + 1] = char:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
            position = position + 1
        end
    end
    parts[#parts + 1] = "$"
    if nameCapture then return table.concat(parts), nameCapture end
end

local function HonorVictim(message)
    message = PlainChat(message)
    for _, key in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1", "COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1" }) do
        local format = _G[key]
        if PublicString(format) then
            local pattern, nameCapture = HonorPattern(format)
            if pattern then
                local values = { message:match(pattern) }
                local name = values[nameCapture]
                if PublicString(name) then return W.Trim(name):gsub("^%[(.-)%]$", "%1") end
            end
        end
    end
end

local function HonorIdentity(name)
    local realmSuffix = "-" .. string.lower(W.realm)
    if string.lower(name):sub(-#realmSuffix) == realmSuffix then
        local fullName = name:sub(1, -#realmSuffix - 1)
        if fullName:find("[%s%-]") then name = fullName end
    end
    local key = W.Normalize(name)
    if not key then return end
    local exact, exactGUID, partial, partialGUID, ambiguous
     
     
    local short = (not name:find("[%s%-]") or key:sub(-#W.realm - 1) == "-" .. string.lower(W.realm)) and key:match("^([^%-]+)")
    for guid, cached in pairs(seen) do
        if GetTime() - cached.time <= IDENTITY_LIFETIME then
            if cached.name == key then exact, exactGUID = Identity(guid), guid end
            if short and cached.name:match("^([^%-]+)") == short then
                if partialGUID and partialGUID ~= guid then ambiguous = true end
                partial, partialGUID = Identity(guid), guid
            end
        end
    end
    if exact then return exact, exactGUID end
    if W.Find(key) or W.HasBountyTarget(key) then return { name = key } end
    if short and not ambiguous then return partial, partialGUID end
end

function W.OnHonorGain(message)
    W.combatStatus.honorEvents = W.combatStatus.honorEvents + 1
    if not PublicString(message) then W.combatStatus.last = "Honor message skipped: unreadable client-restricted text."; return end
    if not W.data then return end
    local name = HonorVictim(message)
    if not name then W.combatStatus.last = "Honor message received without a recognized named victim."; return end
    local key = "honor:" .. string.lower(name)
    if pendingKills[key] then return end
    local eligible, pending = EligibleEntries(), { guild = W.guildKey, serial = combatSerial, timestamp = GetServerTime() }
    pending.bounties=W.BountyEligible(pending.timestamp)
    pendingKills[key] = pending
    local function Try(attempt)
        if pendingKills[key] ~= pending or pending.guild ~= W.guildKey or pending.serial ~= combatSerial then return end
        ObserveVisibleUnits()
        local identity, guid = HonorIdentity(name)
        if RecentlyCounted(identity, guid) then pendingKills[key] = nil; return end
        local allowed = EligibleMatches(IdentityMatches(identity), eligible)
        local bounty=W.RecordBountyKill(identity,"honor",pending.timestamp,pending.bounties)
        if #allowed > 0 and Count("kills", allowed, pending.timestamp, identity) then
            pendingKills[key] = nil
            RecordedKill(identity, guid, "honor", pending.timestamp)
            return
        elseif bounty then
            pendingKills[key]=nil;if guid then recentKills[guid]=GetTime() end;recentKills["name:"..identity.name]=GetTime()
            W.combatStatus.last="Recorded bounty kill credit: "..W.DisplayName(identity.name);return
        end
        W.combatStatus.last = #allowed > 0 and "Honor kill waiting for your guild roster." or "Honor kill waiting for an unambiguous matching player/guild identity."
        if attempt < 4 then
            if attempt == 1 and not W.roster[W.player] then W.RequestRoster() end
            C_Timer.After(({ 0.25, 0.75, 1.5 })[attempt], function() Try(attempt + 1) end)
        else
            pendingKills[key] = nil
            W.combatStatus.last = #allowed > 0 and "Honor kill skipped: your guild roster did not load." or "Honor kill skipped: no unambiguous matching player/guild identity."
        end
    end
    Try(1)
end

function W.PrintCombatStatus()
    W.Print("Kill event: " .. (W.killEventAvailable and "registered" or "unavailable") .. " | Events: " .. W.combatStatus.events .. " | Honor messages: " .. W.combatStatus.honorEvents .. (W.honorEventAvailable and " (registered)" or " (unavailable)") .. " | Blacklist kills recorded this session: " .. W.combatStatus.kills)
    W.Print(W.combatStatus.last)
end

local function ReadKillingBlow(deathTime)
    if not C_DeathRecap or not C_DeathRecap.GetRecapEvents then return end
    local ok, entries = pcall(C_DeathRecap.GetRecapEvents)
    if not ok or not W.IsPublic(entries) or type(entries) ~= "table" then return end
    local latest, latestTime
    for _, entry in ipairs(entries) do
        if W.IsPublic(entry) and type(entry) == "table" then
            local stamp, overkill = entry.timestamp, entry.overkill
            if W.IsPublic(stamp) and W.IsPublic(overkill) and type(stamp) == "number" and type(overkill) == "number"
                and overkill >= 0 and stamp >= deathTime - 3 and stamp <= deathTime + 5 then
                if not latestTime or stamp > latestTime then latest, latestTime = entry, stamp end
            end
        end
    end
    if not latest then return end
    local guid = latest.sourceGUID
    if not PublicString(guid) then return end
    return guid, tostring(latestTime) .. ":" .. guid, latest.sourceName
end

function W.OnPlayerDead()
    if not W.ModuleEnabled("blacklist") then return end
    if waitingDeath then return end
    waitingDeath = true
    deathSerial = deathSerial + 1
    local serial, guild, deathTime = deathSerial, W.guildKey, GetServerTime()
    local function Try(attempt)
        if serial ~= deathSerial or guild ~= W.guildKey then return end
        local guid, fingerprint, sourceName = ReadKillingBlow(deathTime)
        if guid and fingerprint ~= recapFingerprint then
             
            recapFingerprint = fingerprint
            local matches, identity = Matches(guid, sourceName)
            if identity and W.RecordPersonalDeath then W.RecordPersonalDeath(identity,deathTime,fingerprint) end
            if matches and Count("deaths", matches, deathTime, identity) and identity then
                local sequence = W.data.stats[W.player].deaths
                local record = { member = W.player, sequence = sequence, timestamp = deathTime,
                    killer = identity.name, guild = identity.guild or "", source = "recap" }
                if W.MergeRecentDeath(record) and W.BroadcastRecentDeath then W.BroadcastRecentDeath(record) end
                if W.RefreshUI then W.RefreshUI() end
            end
            return
        end
        if attempt < 3 then C_Timer.After(attempt == 1 and 0.7 or 1, function() Try(attempt + 1) end) end
    end
    C_Timer.After(0.3, function() Try(1) end)
end

function W.Leaderboard(sort)
    local members = {}
    if W.data then
        for name in pairs(W.roster) do
            local kills, deaths = W.GetStat(name)
            members[#members + 1] = { name = name, kills = kills, deaths = deaths }
        end
    end
    table.sort(members, function(a, b)
        if sort == "kills" or sort == "deaths" then
            if a[sort] ~= b[sort] then return a[sort] > b[sort] end
        end
        return a.name < b.name
    end)
    return members
end

 
 
local correctionData, adjustmentCache, correctedEvents

function W.ValidCorrection(record)
    if type(record) ~= "table" or not W.StatCorrectorIdentity(record.actor)
        or not W.ValidStat(record.member, 0, 0) or (record.field ~= "kills" and record.field ~= "deaths") then return false end
    local function Integer(value, low, high)
        return type(value) == "number" and value >= low and value <= high and value % 1 == 0
    end
    if not Integer(record.id, 1, 1099511627776) or not Integer(record.revision, record.id, 1099511627776)
        or not Integer(record.delta, -1000000000, 1000000000) or record.delta == 0
        or not Integer(record.updatedAt, 1, GetServerTime() + 300) or type(record.active) ~= "boolean"
        or not Integer(record.sequence, 0, 1000000000) or not Integer(record.eventTime, 0, GetServerTime() + 300)
        or type(record.opponent) ~= "string" or (record.opponent ~= "" and W.Normalize(record.opponent) ~= record.opponent)
        or type(record.guild) ~= "string" or (record.guild ~= "" and W.NormalizeGuild(record.guild) ~= record.guild) then return false end
    if record.period == "all" then
        if record.start ~= 0 then return false end
    elseif record.period == "week" or record.period == "month" then
        if not Integer(record.start, 0, W.PeriodStart(record.period)) or W.PeriodStart(record.period, record.start) ~= record.start then return false end
    else return false end
    if record.sequence > 0 then
        return record.period == "all" and record.delta == -1 and record.eventTime > 0
    end
    return record.eventTime == 0 and record.opponent == "" and record.guild == ""
end

function W.CorrectionList()
    local list = {}
    if W.data then
        for key, record in pairs(W.data.corrections) do
            if W.ValidCorrection(record) and key == tostring(record.id) then list[#list + 1] = record end
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

function W.PruneCorrections()
    if not W.data then return end
    for key, record in pairs(W.data.corrections) do
        if not W.ValidCorrection(record) or key ~= tostring(record.id) then W.data.corrections[key] = nil;W.SyncChanged("corrections",key)
        else W.data.clock = math.max(W.data.clock, record.revision) end
    end
    correctionData = nil
end

function W.MergeCorrection(record)
    if not W.data or not W.ValidCorrection(record) then return false end
    local key, old = tostring(record.id), W.data.corrections[tostring(record.id)]
    if old then
        if record.revision < old.revision then return false end
        if record.revision == old.revision and W.SerializeCorrection(record) <= W.SerializeCorrection(old) then return false end
    elseif (W.SyncCount("corrections") or #W.CorrectionList()) >= W.MAX_CORRECTIONS then return W.SyncFull("corrections") end
    W.data.corrections[key] = record
    W.data.clock = math.max(W.data.clock, record.revision)
    correctionData = nil
    W.SyncChanged("corrections",key)
    return true
end

local function AdjustmentKey(member, field, period, start, name, kind)
    return table.concat({ member, field, period or "all", tostring(start or 0), kind or "", name or "" }, "|")
end

local function CorrectedEventKey(member, field, sequence)
    return member .. "|" .. field .. "|" .. sequence
end

local function BuildAdjustments()
    if correctionData == W.data and adjustmentCache then return end
    correctionData, adjustmentCache, correctedEvents = W.data, {}, {}
    local function Add(record, period, start, name, kind)
        local key = AdjustmentKey(record.member, record.field, period, start, name, kind)
        adjustmentCache[key] = (adjustmentCache[key] or 0) + record.delta
    end
     
     
    local events = {}
    for _, record in ipairs(W.CorrectionList()) do
        if record.active then
            if record.sequence == 0 then Add(record, record.period, record.start)
            else
                local key = CorrectedEventKey(record.member, record.field, record.sequence)
                local old = events[key]
                if not old or record.revision > old.revision or (record.revision == old.revision and record.id > old.id) then events[key] = record end
            end
        end
    end
    for key, record in pairs(events) do
        correctedEvents[key] = true
        for _, period in ipairs({ "all", "week", "month" }) do
            local start = period == "all" and 0 or W.PeriodStart(period, record.eventTime)
            Add(record, period, start)
            if record.opponent ~= "" then Add(record, period, start, record.opponent, "player") end
            if record.guild ~= "" then Add(record, period, start, record.guild, "guild") end
        end
    end
end

function W.AdjustStat(member, field, raw, period, start, name, kind)
    BuildAdjustments()
    return math.max(0, math.min(1000000000, raw + (adjustmentCache[AdjustmentKey(member, field, period, start, name, kind)] or 0)))
end

function W.IsEventCorrected(member, field, sequence)
    BuildAdjustments()
    return correctedEvents[CorrectedEventKey(member, field, sequence)] == true
end

local function ResolveCorrectionMember(name)
    name = W.Trim(name):gsub('^"(.-)"$', "%1")
    local normalized, found = W.Normalize(name)
    if normalized and W.roster[normalized] then return normalized end
    local display = string.lower(W.DisplayName(normalized or name))
    for member in pairs(W.roster) do
        if string.lower(W.DisplayName(member)) == display then
            if found then return end
            found = member
        end
    end
    return found
end

function W.CorrectStats(member, field, total, period)
    if not W.CanCorrectStats() then W.Print("Only Buss Bandito can issue stat corrections."); return false end
    member, period = ResolveCorrectionMember(member), period or "all"
    if not member or (field ~= "kills" and field ~= "deaths") or not W.ValidStat(member, total, 0)
        or (period ~= "all" and period ~= "week" and period ~= "month") then
        W.Print("Use /wg correct First Last kills|deaths NEW_TOTAL [all|week|month]. The player must be in your guild roster."); return false
    end
    local kills, deaths = W.GetStat(member)
    local current = field == "kills" and kills or deaths
    if period ~= "all" then
        for _, row in ipairs(W.PeriodLeaderboard(period)) do if row.name == member then current = row[field]; break end end
    end
    local delta = total - current
    if delta == 0 then W.Print(W.DisplayName(member) .. " already has " .. total .. " " .. field .. " (" .. period .. ")."); return true end
    local changes, linked = {}, 0
    if delta < 0 and period == "all" then
        local events = field == "kills" and W.DatedKillList() or W.DatedDeathList()
        table.sort(events, function(a, b)
            if a.timestamp ~= b.timestamp then return a.timestamp > b.timestamp end
            return a.sequence > b.sequence
        end)
        for _, event in ipairs(events) do
            if event.member == member and not W.IsEventCorrected(member, field, event.sequence) and linked < -delta then
                changes[#changes + 1] = { delta = -1, sequence = event.sequence, eventTime = event.timestamp, opponent = event.victim or event.killer or "", guild = event.guild or "" }
                linked = linked + 1
            end
        end
    end
    if delta + linked ~= 0 then changes[#changes + 1] = { delta = delta + linked, sequence = 0, eventTime = 0, opponent = "", guild = "" } end
    if #W.CorrectionList() + #changes > W.MAX_CORRECTIONS or W.data.clock + #changes > 1099511627776 then
        W.Print("Stat correction storage is full. Existing corrections are retained to prevent stale totals returning."); return false
    end
    local first = W.data.clock + 1
    for index, record in ipairs(changes) do
        record.id, record.revision, record.actor = first + index - 1, first + index - 1, W.player
        record.member, record.field, record.period = member, field, period
        record.start, record.updatedAt, record.active = period == "all" and 0 or W.PeriodStart(period), GetServerTime(), true
        if not W.ValidCorrection(record) then W.Print("Could not validate this correction."); return false end
    end
    for _, record in ipairs(changes) do
        W.MergeCorrection(record)
        if W.BroadcastCorrection then W.BroadcastCorrection(record) end
    end
    W.Print("Corrected " .. W.DisplayName(member) .. " to " .. total .. " " .. field .. " (" .. period .. "). Correction ID" .. (#changes > 1 and "s " or " ") .. first .. (#changes > 1 and ("-" .. (first + #changes - 1)) or "") .. ".")
    if linked > 0 then W.Print("Excluded " .. linked .. " newest known event(s) from K/D, including their dated and known opponent totals. History entries remain visible for review.") end
    if delta + linked ~= 0 then W.Print("The remaining adjustment applies only to " .. period .. " member totals; no fight date or opponent is inferred.") end
    W.Notify()
    return true
end

function W.UndoCorrection(id)
    if not W.CanCorrectStats() then W.Print("Only Buss Bandito can undo stat corrections."); return false end
    local old = W.data.corrections[tostring(id)]
    if not old or not W.ValidCorrection(old) or not old.active then W.Print("That active correction ID was not found. Use /wg correct list."); return false end
    if W.data.clock >= 1099511627776 then return false end
    local record = {}
    for key, value in pairs(old) do record[key] = value end
    record.revision, record.updatedAt, record.active, record.actor = W.data.clock + 1, GetServerTime(), false, W.player
    if not W.MergeCorrection(record) then return false end
    if W.BroadcastCorrection then W.BroadcastCorrection(record) end
    W.Print("Undid stat correction " .. record.id .. ". Future combat and the original counters are preserved.")
    W.Notify()
    return true
end

function W.HandleStatCorrection(text)
    W.RefreshRoster()
    if not W.CanCorrectStats() then W.Print("Only Buss Bandito can issue stat corrections."); return end
    local undo = text:match("^undo%s+(%d+)$")
    if undo then W.UndoCorrection(tonumber(undo)); return end
    if text == "list" then
        local list = W.CorrectionList()
        if #list == 0 then W.Print("No stat corrections are recorded for this guild.") end
        for index = #list, math.max(1, #list - 9), -1 do
            local record = list[index]
            W.Print("#" .. record.id .. " " .. W.DisplayName(record.member) .. " " .. record.field .. " " .. string.format("%+d", record.delta) .. " (" .. record.period .. ", " .. (record.active and "active" or "undone") .. ") by " .. W.DisplayName(record.actor) .. ".")
        end
        return
    end
    local member, field, total, period = text:match("^(.-)%s+(%a+)%s+(%d+)%s+(%a+)$")
    if not member then member, field, total = text:match("^(.-)%s+(%a+)%s+(%d+)$") end
    if not member then
        W.Print("/wg correct First Last kills|deaths NEW_TOTAL [all|week|month]; /wg correct list; /wg correct undo ID."); return
    end
    W.CorrectStats(member, string.lower(field), tonumber(total), period and string.lower(period) or "all")
end

function W.StartCombat()
    local frame = CreateFrame("Frame")
     
    W.killEventAvailable = pcall(frame.RegisterEvent, frame, "PARTY_KILL")
    W.honorEventAvailable = pcall(frame.RegisterEvent, frame, "CHAT_MSG_COMBAT_HONOR_GAIN")
    for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD" }) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent", function(_, event, a, b)
        if event == "PARTY_KILL" then W.OnPartyKill(a, b)
        elseif event == "CHAT_MSG_COMBAT_HONOR_GAIN" then W.OnHonorGain(a)
        elseif event == "PLAYER_DEAD" then W.OnPlayerDead()
        elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then waitingDeath = false
        elseif event == "NAME_PLATE_UNIT_ADDED" and PublicString(a) then combatUnits[a] = true; W.ObserveCombatUnit(a)
        elseif event == "NAME_PLATE_UNIT_REMOVED" and PublicString(a) then combatUnits[a] = nil
        elseif event == "PLAYER_ENTERING_WORLD" then
            combatUnits = {}
            if C_NamePlate and C_NamePlate.GetNamePlates then
                for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
                    if not (plate.IsForbidden and plate:IsForbidden()) then
                        local unit = plate.namePlateUnitToken
                        if PublicString(unit) then combatUnits[unit] = true end
                    end
                end
            end
            ObserveVisibleUnits()
        elseif event == "PLAYER_TARGET_CHANGED" then W.ObserveCombatUnit("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then W.ObserveCombatUnit("focus")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then W.ObserveCombatUnit("mouseover") end
    end)
    ObserveVisibleUnits()
    C_Timer.NewTicker(5, function()
        ObserveVisibleUnits()
        local now = GetTime()
        for guid, entry in pairs(seen) do
            if now - entry.time > IDENTITY_LIFETIME then seen[guid] = nil; seenCount = seenCount - 1 end
        end
        for guid, stamp in pairs(recentKills) do if now - stamp > 5 then recentKills[guid] = nil end end
    end)
end
