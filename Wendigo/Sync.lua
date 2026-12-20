local _, W = ...
local PREFIX, VERSION = "WendigoGaming", "4"
local queue, edits, pending, incoming, snapshots, polls = {}, {}, {}, {}, {}, {}
local serial, nextSend, nextPoll = 0, 0, 0
local lastPoll = -100
local lastVersionSent, versionReplyQueued = -100, false
local recipeCompletions,recipeReports,recipeRetries={},{},{}
local dashboardPending, dashboardPolls = {}, {}
local recentPending, recentPolls, recentSnapshots, recentOutgoing = {}, {}, {}, nil
local periodPending, periodPolls, periodSnapshots, periodOutgoing = {}, {}, {}, nil
local deletionPending, deletionPolls, deletionSnapshots, deletionOutgoing = {}, {}, {}, nil
local deathStream = { startOp = "DS", endOp = "DE", update = "DL", row = "DR", limit = "MAX_RECENT_DEATHS",
    list = "RecentDeathList", serialize = "SerializeRecentDeath", deserialize = "DeserializeRecentDeath", merge = "MergeRecentDeath" }
local deathDeletionStream = { startOp = "DDS", endOp = "DDE", update = "DDL", row = "DDR", limit = "MAX_KILL_DELETIONS", admin = true,
    list = "DeathDeletionList", serialize = "SerializeDeathDeletion", deserialize = "DeserializeDeathDeletion", merge = "MergeDeathDeletion" }
local matchupStream = { startOp = "MS", endOp = "ME", update = "MU", row = "MR", limit = "MAX_PERIOD_MATCHUPS",
    list = "PeriodMatchList", serialize = "SerializePeriodMatch", deserialize = "DeserializePeriodMatch", merge = "MergePeriodMatch" }
local correctionStream = { startOp = "CS", endOp = "CE", update = "CU", row = "CR", limit = "MAX_CORRECTIONS", corrector = true,
    list = "CorrectionList", serialize = "SerializeCorrection", deserialize = "DeserializeCorrection", merge = "MergeCorrection" }
local workOrderStream = { startOp = "WOS", endOp = "WOE", update = "WO", row = "WOR", limit = "MAX_WORK_ORDERS", author = "owner", maxChunks = 12,
    list = "PublicWorkOrderList", serialize = "SerializeWorkOrder", deserialize = "DeserializeWorkOrder", merge = "MergeWorkOrder" }
local workClaimStream = { startOp = "WAS", endOp = "WAE", update = "WA", row = "WAR", limit = "MAX_WORK_CLAIMS",
    list = "PublicWorkClaimList", serialize = "SerializeWorkClaim", deserialize = "DeserializeWorkClaim", merge = "MergeWorkClaim" }
local recipeStream = { startOp="RS", endOp="RE", update="RU", row="RR", limit="MAX_RECIPE_PAGES", maxChunks=12,
    list="WorkRecipePageList",serialize="SerializeWorkRecipePage",deserialize="DeserializeWorkRecipePage",merge="MergeWorkRecipePage" }
local bountyStream={startOp="BOS",endOp="BOE",update="BO",row="BOR",limit="MAX_BOUNTIES",author="owner",maxChunks=12,
    list="BountyList",serialize="SerializeBounty",deserialize="DeserializeBounty",merge="MergeBounty"}
local bountyKillStream={startOp="BKS",endOp="BKE",update="BK",row="BKR",limit="MAX_BOUNTY_KILLS",maxChunks=12,
    list="BountyKillList",serialize="SerializeBountyKill",deserialize="DeserializeBountyKill",merge="MergeBountyKill"}
local bountySettlementStream={startOp="BSS",endOp="BSE",update="BS",row="BSR",limit="MAX_BOUNTIES",author="owner",maxChunks=96,
    list="BountySettlementList",serialize="SerializeBountySettlement",deserialize="DeserializeBountySettlement",merge="MergeBountySettlement"}
local bountyPaymentStream={startOp="BPS",endOp="BPE",update="BP",row="BPR",limit="MAX_BOUNTY_KILLS",author="owner",maxChunks=12,
    list="BountyPaymentList",serialize="SerializeBountyPayment",deserialize="DeserializeBountyPayment",merge="MergeBountyPayment"}
local suggestionStream={startOp="JSS",endOp="JSE",update="JS",row="JSR",limit="MAX_SUGGESTIONS",maxChunks=12,
    list="SuggestionList",serialize="SerializeSuggestion",deserialize="DeserializeSuggestion",merge="MergeSuggestion"}
local suggestionReviewStream={startOp="JRS",endOp="JRE",update="JR",row="JRR",limit="MAX_SUGGESTIONS",editor=true,author="actor",maxChunks=12,
    list="SuggestionReviewList",serialize="SerializeSuggestionReview",deserialize="DeserializeSuggestionReview",merge="MergeSuggestionReview"}
local lootConfigStream={startOp="LCS",endOp="LCE",update="LCU",row="LCR",limit="MAX_LOOT_CONFIGS",author="actor",maxChunks=64,
    list="LootConfigList",serialize="SerializeLootConfig",deserialize="DeserializeLootConfig",merge="MergeLootConfig"}
local lootMemberStream={startOp="LMS",endOp="LME",update="LMU",row="LMR",limit="MAX_LOOT_MEMBERS",author="actor",maxChunks=12,
    list="LootMemberList",serialize="SerializeLootMember",deserialize="DeserializeLootMember",merge="MergeLootMember"}
local lootEventStream={startOp="LES",endOp="LEE",update="LEU",row="LER",limit="MAX_LOOT_EVENTS",author="actor",maxChunks=12,
    list="LootEventList",serialize="SerializeLootEvent",deserialize="DeserializeLootEvent",merge="MergeLootEvent"}
 
local teamPackets,memberPackets={},{}
lootConfigStream.packets,lootMemberStream.packets=teamPackets,memberPackets
local rosterTurn, lastRosterSync, lastLootQuery = 0, -100, -100
local historyStreams, historyChunks, historyControls = { deathDeletionStream, deathStream, matchupStream, correctionStream, workOrderStream, workClaimStream, recipeStream,
    suggestionStream,suggestionReviewStream,bountyStream,bountyKillStream,bountySettlementStream,bountyPaymentStream,
    lootConfigStream,lootMemberStream,lootEventStream }, {}, {}
for _, stream in ipairs(historyStreams) do
    stream.pending, stream.polls, stream.snapshots = {}, {}, {}
    historyChunks[stream.update], historyChunks[stream.row] = stream, stream
    historyControls[stream.startOp], historyControls[stream.endOp] = stream, stream
end
local function Now() return GetTime() end

function W.MarkSync()
    if not W.data then return end
    W.lastSync = GetServerTime()
    W.data.lastSync = W.lastSync
    if W.RefreshSyncLabel then W.RefreshSyncLabel() end
    if W.RefreshWorkOrdersSyncLabel then W.RefreshWorkOrdersSyncLabel() end
end

local function Split(text)
    local fields = {}
    for field in (text .. "|"):gmatch("(.-)|") do fields[#fields + 1] = field end
    return fields
end

 
local function Escape(text) return (text:gsub("%%", "%%25"):gsub("|", "%%7C")) end
local function Unescape(text) return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end

function W.Serialize(record)
    return table.concat({ record.name, record.actor, record.rank, tostring(record.revision),
        record.deleted and "1" or "0", Escape(record.reason), W.Kind(record),
        record.createdBy or "", tostring(record.createdAt or 0), tostring(record.updatedAt or 0) }, "|")
end

function W.Deserialize(text)
    local fields = Split(text)
    if (#fields ~= 6 and #fields ~= 7 and #fields ~= 10) or (fields[5] ~= "0" and fields[5] ~= "1") then return end
    local record = { name = fields[1], actor = fields[2], rank = fields[3], revision = tonumber(fields[4]),
        deleted = fields[5] == "1", reason = Unescape(fields[6]), kind = fields[7] or "player" }
    if #fields == 10 then
        if fields[8] ~= "" then record.createdBy = fields[8] end
        if fields[9] ~= "0" then record.createdAt = tonumber(fields[9]); if not record.createdAt then return end end
        if fields[10] ~= "0" then record.updatedAt = tonumber(fields[10]); if not record.updatedAt then return end end
    end
    if W.ValidRecord(record) then return record end
end

function W.SerializeStat(member, stat)
    return table.concat({ "@stats", member, tostring(stat.kills), tostring(stat.deaths) }, "|")
end

function W.SerializeCorrection(record)
    return table.concat({ "@correction", record.actor, tostring(record.id), tostring(record.revision), record.member, record.field,
        tostring(record.delta), record.period, tostring(record.start), tostring(record.sequence), tostring(record.eventTime),
        record.opponent, record.guild, tostring(record.updatedAt), record.active and "1" or "0" }, "|")
end

function W.DeserializeCorrection(text)
    local fields = Split(text)
    if #fields ~= 15 or fields[1] ~= "@correction" or (fields[15] ~= "0" and fields[15] ~= "1") then return end
    local record = { actor = fields[2], id = tonumber(fields[3]), revision = tonumber(fields[4]), member = fields[5], field = fields[6],
        delta = tonumber(fields[7]), period = fields[8], start = tonumber(fields[9]), sequence = tonumber(fields[10]), eventTime = tonumber(fields[11]),
        opponent = fields[12], guild = fields[13], updatedAt = tonumber(fields[14]), active = fields[15] == "1" }
    if W.ValidCorrection(record) then return record end
end

local function DeserializeStat(text)
    local fields = Split(text)
    if #fields ~= 4 or fields[1] ~= "@stats" then return end
    local kills, deaths = tonumber(fields[3]), tonumber(fields[4])
    if W.ValidStat(fields[2], kills, deaths) then return fields[2], kills, deaths end
end

function W.SerializeMatch(match)
    return table.concat({ "@match", match.member, match.kind, match.name, tostring(match.kills), tostring(match.deaths) }, "|")
end

local function DeserializeMatch(text)
    local fields = Split(text)
    if #fields ~= 6 or fields[1] ~= "@match" then return end
    local kills, deaths = tonumber(fields[5]), tonumber(fields[6])
    if W.ValidMatch(fields[2], fields[4], fields[3], kills, deaths) then
        return { member = fields[2], name = fields[4], kind = fields[3], kills = kills, deaths = deaths }
    end
end

function W.SerializeDashboard(record)
    return table.concat({ "@dashboard", record.key, record.actor, record.rank, tostring(record.revision),
        tostring(record.updatedAt), record.targetKind, (Escape(record.value):gsub("\n", "%%0A")) }, "|")
end

function W.SerializePeriodMatch(record)
    return table.concat({ "@pmatch", record.member, record.kind, record.name, record.period, tostring(record.start), tostring(record.kills), tostring(record.deaths) }, "|")
end

function W.DeserializePeriodMatch(text)
    local fields = Split(text)
    if #fields ~= 8 or fields[1] ~= "@pmatch" then return end
    local record = { member = fields[2], kind = fields[3], name = fields[4], period = fields[5], start = tonumber(fields[6]), kills = tonumber(fields[7]), deaths = tonumber(fields[8]) }
    if W.ValidPeriodMatch(record) then return record end
end

function W.DeserializeDashboard(text)
    local fields = Split(text)
    if #fields ~= 8 or fields[1] ~= "@dashboard" then return end
    local record = { key = fields[2], actor = fields[3], rank = fields[4], revision = tonumber(fields[5]),
        updatedAt = tonumber(fields[6]), targetKind = fields[7], value = Unescape(fields[8]) }
    if W.ValidDashboard(record) then return record end
end

function W.DashboardDigest()
    local count, a, b = 0, 1, 0
    for _, key in ipairs({ "message", "priority" }) do
        local record = W.GetDashboard(key)
        if record then
            count = count + 1
            local text = W.SerializeDashboard(record) .. "\n"
            for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
        end
    end
    return string.format("%d-%d-%d", count, a, b)
end

function W.SerializeRecentKill(record)
    return table.concat({ "@kill", record.member, tostring(record.sequence), tostring(record.timestamp),
        record.victim, record.guild, record.source }, "|")
end

function W.DeserializeRecentKill(text)
    local fields = Split(text)
    if #fields ~= 7 or fields[1] ~= "@kill" then return end
    local record = { member = fields[2], sequence = tonumber(fields[3]), timestamp = tonumber(fields[4]),
        victim = fields[5], guild = fields[6], source = fields[7] }
    if W.ValidRecentKill(record) then return record end
end

function W.SerializeRecentDeath(record)
    return table.concat({ "@death", record.member, tostring(record.sequence), tostring(record.timestamp), record.killer, record.guild, record.source }, "|")
end

function W.DeserializeRecentDeath(text)
    local fields = Split(text)
    if #fields ~= 7 or fields[1] ~= "@death" then return end
    local record = { member = fields[2], sequence = tonumber(fields[3]), timestamp = tonumber(fields[4]), killer = fields[5], guild = fields[6], source = fields[7] }
    if W.ValidRecentDeath(record) then return record end
end

function W.RecentKillDigest()
    local list, a, b = W.RecentKillList(), 1, 0
    for _, record in ipairs(list) do
        local text = W.SerializeRecentKill(record) .. "\n"
        for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
    end
    return string.format("%d-%d-%d", #list, a, b)
end

function W.SerializePeriodStat(record)
    return table.concat({ "@period", record.member, record.period, tostring(record.start), tostring(record.kills), tostring(record.deaths) }, "|")
end

function W.DeserializePeriodStat(text)
    local fields = Split(text)
    if #fields ~= 6 or fields[1] ~= "@period" then return end
    local record = { member = fields[2], period = fields[3], start = tonumber(fields[4]), kills = tonumber(fields[5]), deaths = tonumber(fields[6]) }
    if W.ValidPeriodStat(record) then return record end
end

function W.PeriodStatDigest()
    local list, a, b = W.PeriodStatList(), 1, 0
    for _, record in ipairs(list) do
        local text = W.SerializePeriodStat(record) .. "\n"
        for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
    end
    return string.format("%d-%d-%d", #list, a, b)
end

function W.SerializeKillDeletion(record)
    return table.concat({ "@killdel", record.member, tostring(record.sequence), record.actor, record.rank,
        tostring(record.revision), tostring(record.removedAt), tostring(record.timestamp) }, "|")
end

local function DeserializeHistoryDeletion(text, tag)
    local fields = Split(text)
    if #fields ~= 8 or fields[1] ~= tag then return end
    local record = { member = fields[2], sequence = tonumber(fields[3]), actor = fields[4], rank = fields[5],
        revision = tonumber(fields[6]), removedAt = tonumber(fields[7]), timestamp = tonumber(fields[8]) }
    if W.ValidKillDeletion(record) then return record end
end

function W.DeserializeKillDeletion(text) return DeserializeHistoryDeletion(text, "@killdel") end
function W.DeserializeDeathDeletion(text) return DeserializeHistoryDeletion(text, "@deathdel") end

function W.SerializeDeathDeletion(record)
    return table.concat({ "@deathdel", record.member, tostring(record.sequence), record.actor, record.rank,
        tostring(record.revision), tostring(record.removedAt), tostring(record.timestamp) }, "|")
end

local function StreamDigest(stream)
    local list, a, b = W[stream.list](), 1, 0
    for _, record in ipairs(list) do
        local text = W[stream.serialize](record) .. "\n"
        for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
    end
    return string.format("%d-%d-%d", #list, a, b)
end

function W.RecentDeathDigest() return StreamDigest(deathStream) end
function W.DeathDeletionDigest() return StreamDigest(deathDeletionStream) end
function W.PeriodMatchDigest() return StreamDigest(matchupStream) end
function W.CorrectionDigest() return StreamDigest(correctionStream) end
function W.WorkOrderDigest() return StreamDigest(workOrderStream) end
function W.WorkClaimDigest() return StreamDigest(workClaimStream) end
function W.WorkRecipeDigest() return StreamDigest(recipeStream) end
function W.BountyDigest() return StreamDigest(bountyStream) end
function W.BountyKillDigest() return StreamDigest(bountyKillStream) end
function W.BountySettlementDigest() return StreamDigest(bountySettlementStream) end
function W.BountyPaymentDigest() return StreamDigest(bountyPaymentStream) end
function W.SuggestionDigest() return StreamDigest(suggestionStream) end
function W.SuggestionReviewDigest() return StreamDigest(suggestionReviewStream) end

function W.KillDeletionDigest()
    local list, a, b = W.KillDeletionList(), 1, 0
    for _, record in ipairs(list) do
        local text = W.SerializeKillDeletion(record) .. "\n"
        for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
    end
    return string.format("%d-%d-%d", #list, a, b)
end

function W.Digest()
    local keys, a, b = {}, 1, 0
    if not W.data then return "0" end
    for key in pairs(W.data.records) do keys[#keys + 1] = key end
    table.sort(keys)
    local serialized = {}
    for _, key in ipairs(keys) do
        serialized[#serialized + 1] = W.Serialize(W.data.records[key])
    end
    local members = {}
    for member in pairs(W.data.stats) do members[#members + 1] = member end
    table.sort(members)
    for _, member in ipairs(members) do serialized[#serialized + 1] = W.SerializeStat(member, W.data.stats[member]) end
    local matchKeys = {}
    for key in pairs(W.data.matchups) do matchKeys[#matchKeys + 1] = key end
    table.sort(matchKeys)
    for _, key in ipairs(matchKeys) do serialized[#serialized + 1] = W.SerializeMatch(W.data.matchups[key]) end
    for _, value in ipairs(serialized) do
        local text = value .. "\n"
        for i = 1, #text do a = (a + text:byte(i)) % 65521; b = (b + a) % 65521 end
    end
    return string.format("%d-%d-%d", #serialized, a, b)
end

local function Enqueue(message, urgent, packets)
     
    if #queue + #edits + #teamPackets + #memberPackets >= (W.MAX_RECORDS + W.MAX_STATS + W.MAX_MATCHUPS) * 6 + 100 or #message + #VERSION + 1 > 255 then return false end
    local destination = packets or (urgent and edits or queue)
    destination[#destination + 1] = VERSION .. "|" .. message
    return true
end

local function ID()
    serial = serial + 1
    return tostring(math.floor(Now() * 1000)) .. "." .. serial
end

local function SendText(text, mode, id,collect, destination)
    local chunks, start = {}, 1
    while start <= #text do
        local cut = math.min(start + 180, #text + 1)
        while cut <= #text and text:byte(cut) >= 128 and text:byte(cut) < 192 do cut = cut - 1 end
        chunks[#chunks + 1] = text:sub(start, cut - 1)
        start = cut
    end
    local ending,packets=nil,collect and {}
    for i, chunk in ipairs(chunks) do
        local stream = historyChunks[mode]
        local message=table.concat({ mode, id, tostring(i), tostring(#chunks), chunk }, "|")
        if not Enqueue(message, mode == "U" or mode == "V" or mode == "B" or mode == "K" or mode == "P" or mode == "KD" or (stream and mode == stream.update), destination) then return nil,packets end
        ending=VERSION.."|"..message
        if packets then packets[#packets+1]=ending end
    end
    return ending,packets
end

function W.BroadcastEdit(record)
    if not W.ValidRecord(record) then return false end
    SendText(W.Serialize(record), "U", ID())
end

function W.BroadcastStat(member, kills, deaths)
    Enqueue(table.concat({ "T", member, tostring(kills), tostring(deaths) }, "|"), true)
end

function W.BroadcastMatch(match)
    SendText(W.SerializeMatch(match), "V", ID())
end

function W.BroadcastDashboard(record)
    SendText(W.SerializeDashboard(record), "B", ID())
end

local function SendDashboard()
    for _, key in ipairs({ "message", "priority" }) do
        local record = W.GetDashboard(key)
        if record then SendText(W.SerializeDashboard(record), "C", ID()) end
    end
end

function W.BroadcastRecentKill(record)
    SendText(W.SerializeRecentKill(record), "K", ID())
end

local function SendRecentKills()
    if not W.data or #queue + #edits > 0 or recentOutgoing then return false end
    local id, digest, list = ID(), W.RecentKillDigest(), W.RecentKillList()
    Enqueue("F|" .. id .. "|" .. digest .. "|" .. #list)
    for index, record in ipairs(list) do SendText(W.SerializeRecentKill(record), "L", id .. ":" .. index) end
    local ending = "G|" .. id .. "|" .. digest
    Enqueue(ending)
    recentOutgoing = { digest = digest, ending = VERSION .. "|" .. ending }
    return true
end

function W.BroadcastPeriodStat(record)
    SendText(W.SerializePeriodStat(record), "P", ID())
end

local function SendPeriodStats()
    if not W.data or #queue + #edits > 0 or periodOutgoing then return false end
    local id, digest, list = ID(), W.PeriodStatDigest(), W.PeriodStatList()
    Enqueue("I|" .. id .. "|" .. digest .. "|" .. #list)
    for index, record in ipairs(list) do SendText(W.SerializePeriodStat(record), "Y", id .. ":" .. index) end
    local ending = "O|" .. id .. "|" .. digest
    Enqueue(ending)
    periodOutgoing = { digest = digest, ending = VERSION .. "|" .. ending }
    return true
end

function W.BroadcastKillDeletion(record)
    SendText(W.SerializeKillDeletion(record), "KD", ID())
end

local function SendKillDeletions()
    if not W.data or #queue + #edits > 0 or deletionOutgoing then return false end
    local id, digest, list = ID(), W.KillDeletionDigest(), W.KillDeletionList()
    Enqueue("KS|" .. id .. "|" .. digest .. "|" .. #list)
    for index, record in ipairs(list) do SendText(W.SerializeKillDeletion(record), "KR", id .. ":" .. index) end
    local ending = "KE|" .. id .. "|" .. digest
    Enqueue(ending)
    deletionOutgoing = { digest = digest, ending = VERSION .. "|" .. ending }
    return true
end

function W.BroadcastRecentDeath(record) SendText(W.SerializeRecentDeath(record), deathStream.update, ID()) end
function W.BroadcastPeriodMatch(record) SendText(W.SerializePeriodMatch(record), matchupStream.update, ID()) end
function W.BroadcastDeathDeletion(record) SendText(W.SerializeDeathDeletion(record), deathDeletionStream.update, ID()) end
function W.BroadcastCorrection(record) SendText(W.SerializeCorrection(record), correctionStream.update, ID()) end
function W.BroadcastWorkOrder(record)
    if record.recipient and record.recipient~="" then return W.SendPrivateWorkOrder(record) end
    SendText(W.SerializeWorkOrder(record), workOrderStream.update, ID())
end
function W.BroadcastWorkClaim(record)
    local order=W.data and W.data.workOrders[record.orderID]
    if order and order.recipient and order.recipient~="" then return W.SendPrivateWorkClaim(record,order) end
    SendText(W.SerializeWorkClaim(record), workClaimStream.update, ID())
end
function W.BroadcastWorkRecipePage(record)
    if not W.RecipeSharingAllowed() or record.member~=W.player then return false end
    local key=W.guildKey..":"..record.member..":"..record.professionID..":"..record.revision
    local report=recipeReports[key]
    if not report then
        report={key=key,guild=W.guildKey,member=W.player,pages={},count=0,total=record.total,remaining=0,failed=false};recipeReports[key]=report
    end
    if not report.pages[record.page] then report.pages[record.page]=true;report.count=report.count+1 end
    local ending,packets=SendText(W.SerializeWorkRecipePage(record),recipeStream.update,ID(),true)
    if not ending then report.failed=true;W.recipeSyncError="Recipe sharing could not be queued completely. Please sync recipes again." end
    for _,message in ipairs(packets or {}) do recipeCompletions[message]=report;report.remaining=report.remaining+1 end
    if report.remaining==0 and report.failed then recipeReports[key]=nil end
    return ending~=nil
end
local function RecipePacketDone(message,success)
    local report=recipeCompletions[message]
    if not report then return end
    recipeCompletions[message],recipeRetries[message]=nil,nil
    report.remaining=report.remaining-1
    if not success then report.failed=true end
    if report.remaining==0 and (report.count>=report.total or report.failed) then
        recipeReports[report.key]=nil
        if report.guild==W.guildKey and report.member==W.player then
            if not report.failed then W.MarkRecipeSync("sent")
            else W.recipeSyncError="Some recipe data could not be sent. Please sync recipes again." end
        end
        if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions() end
        if W.RefreshOnboarding then W.RefreshOnboarding() end
    end
end
function W.RecipeSyncPending()
    if not W.RecipeSharingAllowed() then return false end
    for _,record in pairs(recipeCompletions) do if record.guild==W.guildKey and record.member==W.player then return true end end
    return false
end
function W.RequestRecipeSync() return Enqueue("RQ|"..W.WorkRecipeDigest(),true) end
function W.BroadcastBounty(record) SendText(W.SerializeBounty(record),bountyStream.update,ID()) end
function W.BroadcastBountyKill(record) SendText(W.SerializeBountyKill(record),bountyKillStream.update,ID()) end
function W.BroadcastBountySettlement(record) SendText(W.SerializeBountySettlement(record),bountySettlementStream.update,ID()) end
function W.BroadcastBountyPayment(record) SendText(W.SerializeBountyPayment(record),bountyPaymentStream.update,ID()) end
function W.BroadcastSuggestion(record) SendText(W.SerializeSuggestion(record),suggestionStream.update,ID()) end
function W.BroadcastSuggestionReview(record) SendText(W.SerializeSuggestionReview(record),suggestionReviewStream.update,ID()) end
function W.BroadcastLootConfig(record) SendText(W.SerializeLootConfig(record),lootConfigStream.update,ID()) end
function W.BroadcastLootMember(record) SendText(W.SerializeLootMember(record),lootMemberStream.update,ID()) end
function W.BroadcastLootEvent(record) SendText(W.SerializeLootEvent(record),lootEventStream.update,ID()) end

local function PrioritizeMembers(list,requesters)
    local groups={}
    for _,team in ipairs(W.LootTeams(nil,true)) do
        for _,raid in ipairs(W.LootRaidGroups(team)) do
            for _,name in ipairs(W.LootGroupLeaders(team,raid[1])) do
                if requesters[name] then
                    groups[team.key]=groups[team.key] or {}
                    groups[team.key][raid[1]]=true
                end
            end
        end
    end
    local first,rest={},{}
    for _,r in ipairs(list) do
        local rows=groups[r.team] and groups[r.team][r.raid] and first or rest
        rows[#rows+1]=r
    end
    for _,r in ipairs(rest) do first[#first+1]=r end
    return first
end

local function SendHistoryStream(stream,subset)
    local packets=stream.packets
    if not W.data or (not packets and #queue + #edits > 0) then return false end
     
     
    if not subset and (stream.outgoing or packets and #packets>0) then return false end
    local id, digest, list = ID(), StreamDigest(stream), subset or W[stream.list]()
    if packets and #list==0 then return true end
    if stream==lootConfigStream then
        table.sort(list,function(a,b) return a.revision>b.revision end)
    elseif stream==lootMemberStream and not subset and stream.requesters then
        list=PrioritizeMembers(list,stream.requesters)
        stream.requesters=nil
    end
    local before=packets and #packets
    if not Enqueue(stream.startOp .. "|" .. id .. "|" .. digest .. "|" .. #list,false,packets) then return false end
    for index, record in ipairs(list) do
        if not SendText(W[stream.serialize](record),stream.row,id..":"..index,false,packets) and packets then
            for i=#packets,before+1,-1 do packets[i]=nil end
            return false
        end
    end
    local ending = stream.endOp .. "|" .. id .. "|" .. digest
    if not Enqueue(ending,false,packets) then
        if packets then for i=#packets,before+1,-1 do packets[i]=nil end end
        return false
    end
    if not subset then stream.outgoing = { digest = digest, ending = VERSION .. "|" .. ending } end
    return true
end

local function LootQuery(urgent)
    if Enqueue("LQ|"..StreamDigest(lootConfigStream).."|"..StreamDigest(lootMemberStream).."|"..StreamDigest(lootEventStream),urgent) then
        lastLootQuery=Now()
    end
end

function W.RequestLootSync()
    if not W.data or not W.CanViewLoot() then return end
     
    for i,message in ipairs(queue) do
        if message:match("^"..VERSION.."|LQ|") then
            table.remove(queue,i)
            LootQuery(true)
            return
        end
    end
    if Now()-lastLootQuery>=20 then LootQuery(true) end
end

function W.SyncLootRoster(teamID,raid)
    if not W.CanEditLootRoster(teamID,raid) then return false,"Select a group you lead." end
    if Now()-lastRosterSync<20 then return false,"Please wait before syncing again." end
    lastRosterSync=Now()
    W.RequestLootSync()
     
     
    local configs,rows,included={},{},{}
    local function Include(id)
        local r=W.data.lootConfigs[id]
        if not r or included[id] or not W.ValidLootConfig(r) then return end
        included[id]=true
        configs[#configs+1]=r
        if r.kind=="layout" then Include(r.baseID);Include(r.grant) end
    end
    Include(W.LootConfig(teamID).id)
    for _,r in ipairs(W.LootMemberList()) do
        if r.team==teamID and r.raid==raid then rows[#rows+1]=r;Include(r.grant) end
    end
    if not SendHistoryStream(lootConfigStream,configs) or not SendHistoryStream(lootMemberStream,rows) then
        return false,"Sync queue full. Try again shortly."
    end
    return true,"Roster sync queued."
end

function W.ResetSync()
    recipeCompletions,recipeReports,recipeRetries={},{},{};W.recipeSyncError=nil
    queue, edits, pending, incoming, snapshots, polls = {}, {}, {}, {}, {}, {}
    teamPackets,memberPackets={},{}
    lootConfigStream.packets,lootMemberStream.packets=teamPackets,memberPackets
    lootMemberStream.requesters=nil
    rosterTurn,lastRosterSync,lastLootQuery=0,-100,-100
    dashboardPending, dashboardPolls = {}, {}
    recentPending, recentPolls, recentSnapshots, recentOutgoing = {}, {}, {}, nil
    periodPending, periodPolls, periodSnapshots, periodOutgoing = {}, {}, {}, nil
    deletionPending, deletionPolls, deletionSnapshots, deletionOutgoing = {}, {}, {}, nil
    for _, stream in ipairs(historyStreams) do stream.pending, stream.polls, stream.snapshots, stream.outgoing = {}, {}, {}, nil end
    W.initialPoll, W.syncState = nil, "Waiting for guild peers"
    local stamp = W.data and W.data.lastSync
    W.lastSync = type(stamp) == "number" and stamp >= 1 and stamp % 1 == 0 and stamp <= GetServerTime() + 300 and stamp or nil
    if W.RefreshSyncLabel then W.RefreshSyncLabel() end
    lastPoll = -100
    lastVersionSent, versionReplyQueued = -100, false
end

function W.Poll(manual)
    if not W.data or not W.roster[W.player] then
        if manual then W.Print("Waiting for your guild roster."); W.RequestRoster() end
        return
    end
    if Now() - lastPoll < 15 then
        if manual then W.Print("A sync check was just sent. Please wait a few seconds.") end
        return
    end
    lastPoll, nextPoll = Now(), Now() + 300
     
    if W.settings.checkForUpdates then Enqueue("VQ|" .. (W.isRelease and W.version or "0.0.0")) end
    Enqueue("H|" .. W.Digest())
     
    Enqueue("D|" .. W.DashboardDigest())
    Enqueue("Q|" .. W.RecentKillDigest())
    Enqueue("M|" .. W.PeriodStatDigest())
    Enqueue("KQ|" .. W.KillDeletionDigest())
    Enqueue("DX|" .. W.RecentDeathDigest() .. "|" .. W.DeathDeletionDigest())
    Enqueue("MQ|" .. W.PeriodMatchDigest())
    Enqueue("CQ|" .. W.CorrectionDigest())
    Enqueue("WQ|" .. W.WorkOrderDigest() .. "|" .. W.WorkClaimDigest())
    Enqueue("RQ|" .. W.WorkRecipeDigest())
    Enqueue("BQ|"..W.BountyDigest().."|"..W.BountyKillDigest().."|"..W.BountySettlementDigest().."|"..W.BountyPaymentDigest())
    Enqueue("JQ|"..W.SuggestionDigest().."|"..W.SuggestionReviewDigest())
    if #W.LootConfigList()>0 or W.CanViewLoot() then LootQuery(manual==true) end
    if W.PollPrivateOrders then W.PollPrivateOrders() end
    W.syncState = "Checking online guild members"
    if manual then W.Print("Checking online guild members for guild addon updates.") end
    if W.RefreshUI then W.RefreshUI() end
end

local function SendSnapshot()
    if not W.data or #queue + #edits > 0 then return false end
    local id, digest = ID(), W.Digest()
    local keys, entries = {}, {}
    for key in pairs(W.data.records) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do entries[#entries + 1] = W.Serialize(W.data.records[key]) end
    local members = {}
    for member in pairs(W.data.stats) do members[#members + 1] = member end
    table.sort(members)
    for _, member in ipairs(members) do entries[#entries + 1] = W.SerializeStat(member, W.data.stats[member]) end
    local matchKeys = {}
    for key in pairs(W.data.matchups) do matchKeys[#matchKeys + 1] = key end
    table.sort(matchKeys)
    for _, key in ipairs(matchKeys) do entries[#entries + 1] = W.SerializeMatch(W.data.matchups[key]) end
    Enqueue("S|" .. id .. "|" .. digest .. "|" .. #entries)
    for index, text in ipairs(entries) do SendText(text, "R", id .. ":" .. index) end
    Enqueue("E|" .. id .. "|" .. digest)
    return true
end

local function BeginTransfer(store, sender, fields, count)
    local previous = store[sender]
    if previous and previous.id == fields[3] then return false end
    local active = 0
    for _ in pairs(store) do active = active + 1 end
    if active >= 8 and not previous then return false end
     
     
    store[sender] = { id = fields[3], digest = fields[4], count = count, received = 0, seen = {}, expires = Now() + 60 }
    W.MarkSync()
    return true
end

local function ReceiveChunk(sender, mode, id, index, total, chunk)
    index, total = tonumber(index), tonumber(total)
    local dashboard = mode == "B" or mode == "C"
    local stream = historyChunks[mode]
    if not index or not total or index % 1 ~= 0 or total % 1 ~= 0 or index < 1 or index > total or total > (stream and stream.maxChunks or (dashboard and 12 or 6)) or total < 1 or #chunk > 180 then return end
    if mode == "U" and not W.CanEdit(sender) then return end
    if mode == "B" and not W.CanManageDashboard(sender) then return end
    if mode == "KD" and not W.CanManageDashboard(sender) then return end
    if stream and stream.admin and mode == stream.update and not W.CanManageDashboard(sender) then return end
    if stream and stream.corrector and mode == stream.update and not W.CanCorrectStats(sender) then return end
    if stream and stream.editor and mode==stream.update and not W.CanEdit(sender) then return end
    local snapshot, recordIndex
    if mode == "R" or mode == "L" or mode == "Y" or mode == "KR" or (stream and mode == stream.row) then
        local snapshotID, number = id:match("^([^:]+):(%d+)$")
        recordIndex = tonumber(number)
        if mode == "R" then snapshot = snapshots[sender]
        elseif mode == "Y" then snapshot = periodSnapshots[sender]
        elseif mode == "KR" then snapshot = deletionSnapshots[sender]
        elseif stream then snapshot = stream.snapshots[sender]
        else snapshot = recentSnapshots[sender] end
        if not snapshot or snapshot.id ~= snapshotID or not recordIndex or recordIndex < 1 or recordIndex > snapshot.count then return end
        if snapshot.seen[recordIndex] then return end
        snapshot.expires = Now() + 60
    end
    local key = sender .. ":" .. mode .. ":" .. id
    local packet = incoming[key]
    if not packet then
        local count = 0
        for _ in pairs(incoming) do count = count + 1 end
        if count >= 32 then return end
        packet = { total = total, chunks = {}, expires = Now() + 30 }
        incoming[key] = packet
    end
    if packet.total ~= total then return end
    packet.chunks[index] = chunk
    packet.expires=Now()+30  
    for i = 1, total do if not packet.chunks[i] then return end end
    incoming[key] = nil
    local text = table.concat(packet.chunks)
    if stream then
        local record = W[stream.deserialize](text)
        if not record then return end
        if stream==workOrderStream and record.recipient and record.recipient~="" then return end
        if stream==workClaimStream then
            local order=W.data.workOrders[record.orderID]
            if order and order.recipient and order.recipient~="" then return end
        end
        if mode == stream.update then
            if stream.admin or stream.corrector or stream.editor then
                if record.actor ~= sender or ((stream.admin or stream.editor) and record.rank ~= W.roster[sender].rank) then return end
            elseif record[stream.author or "member"] ~= sender then return end
        end
        W.MarkSync()
        if snapshot then snapshot.seen[recordIndex] = true; snapshot.received = snapshot.received + 1 end
        if W[stream.merge](record, mode == stream.update) then
            W.lastSync, W.syncState = GetServerTime(), (stream == workOrderStream or stream == workClaimStream) and "Received guild work orders"
                or (stream==lootConfigStream or stream==lootMemberStream or stream==lootEventStream) and "Received guild loot records" or "Received guild combat history"
            if W.RefreshUI then W.RefreshUI() end
        end
        return
    end
    if mode == "KD" or mode == "KR" then
        local record = W.DeserializeKillDeletion(text)
        if not record or (mode == "KD" and (record.actor ~= sender or record.rank ~= W.roster[sender].rank)) then return end
        W.MarkSync()
        if snapshot then snapshot.seen[recordIndex] = true; snapshot.received = snapshot.received + 1 end
         
        if W.MergeKillDeletion(record) then
            W.lastSync, W.syncState = GetServerTime(), "Received kill-history removals"
            if W.RefreshUI then W.RefreshUI() end
        end
        return
    end
    if mode == "P" or mode == "Y" then
        local record = W.DeserializePeriodStat(text)
        if not record or (mode == "P" and record.member ~= sender) then return end
        W.MarkSync()
        if snapshot then snapshot.seen[recordIndex] = true; snapshot.received = snapshot.received + 1 end
        if W.MergePeriodStat(record) then
            W.lastSync, W.syncState = GetServerTime(), "Received weekly/monthly guild totals"
            if W.RefreshUI then W.RefreshUI() end
        end
        return
    end
    if mode == "K" or mode == "L" then
        local record = W.DeserializeRecentKill(text)
        if not record or (mode == "K" and record.member ~= sender) then return end
        W.MarkSync()
        if snapshot then snapshot.seen[recordIndex] = true; snapshot.received = snapshot.received + 1 end
         
        if W.MergeRecentKill(record) then
            W.lastSync, W.syncState = GetServerTime(), "Received recent guild kills"
            if W.RefreshUI then W.RefreshUI() end
        end
        return
    end
    if dashboard then
        local record = W.DeserializeDashboard(text)
        if not record or (mode == "B" and (record.actor ~= sender or record.rank ~= W.roster[sender].rank)) then return end
        W.MarkSync()
         
        if W.MergeDashboard(record) then
            W.lastSync, W.syncState = GetServerTime(), "Received guild dashboard updates"
            if W.RefreshUI then W.RefreshUI() end
        end
        dashboardPending[W.DashboardDigest()] = nil
        return
    end
    local member, kills, deaths = DeserializeStat(text)
    local match = not member and DeserializeMatch(text)
    local record = not member and not match and W.Deserialize(text)
    if not member and not match and not record then return end
    if mode == "U" and (member or match or record.actor ~= sender or record.rank ~= W.roster[sender].rank) then return end
    if mode == "V" and (not match or match.member ~= sender) then return end
    W.MarkSync()
     
     
    if snapshot then snapshot.seen[recordIndex] = true; snapshot.received = snapshot.received + 1 end
    local changed
    if member then changed = W.MergeStat(member, kills, deaths)
    elseif match then changed = W.MergeMatch(match.member, match.name, match.kind, match.kills, match.deaths)
    else changed = W.Merge(record) end
    if changed then
        W.lastSync, W.syncState = GetServerTime(), "Received guild addon updates"
        if member or match then
            if W.RefreshUI then W.RefreshUI() end
        else
            W.Notify()
        end
    end
end

local function ReceiveHistoryQuery(stream, digest, sender)
    if not digest:match("^%d+%-%d+%-%d+$") then return end
    W.MarkSync()
    if stream.polls[sender] and Now() - stream.polls[sender] < 20 then return end
    stream.polls[sender] = Now()
    local own = StreamDigest(stream)
    if digest==own or (stream.packets and own:match("^0%-")) then return end
    if stream.outgoing and stream.outgoing.digest==own then return end
    if stream.packets then
         
         
        local incomingRoster=stream.snapshots[sender]
        if incomingRoster and incomingRoster.digest==digest and incomingRoster.count>tonumber(own:match("^%d+")) then return end
        if not stream.pending[own] then stream.pending={} end
    end
    if stream==lootMemberStream then
        stream.requesters=stream.requesters or {}
        stream.requesters[sender]=true
    end
    if not stream.pending[own] then stream.pending[own] = Now() + 2 + math.random() * 5 end
end

local function ReceiveHistoryControl(stream, op, fields, sender)
    if op == stream.startOp and #fields == 5 then
        local count = tonumber(fields[5])
        if #fields[3] > 32 or not fields[4]:match("^%d+%-%d+%-%d+$") or not count or count % 1 ~= 0 or count < 0 or count > W[stream.limit] then return end
        if not BeginTransfer(stream.snapshots, sender, fields, count) then return end
        if not stream.packets or tonumber(fields[4]:match("^%d+"))==count then
            stream.pending[fields[4]] = nil
            if stream.packets and not next(stream.pending) then stream.requesters=nil end
        end
    elseif op == stream.endOp and #fields == 4 then
        local snapshot = stream.snapshots[sender]
        if not snapshot or snapshot.id ~= fields[3] or snapshot.digest ~= fields[4] then return end
        W.MarkSync()
        stream.snapshots[sender] = nil
        if snapshot.received ~= snapshot.count or StreamDigest(stream) ~= snapshot.digest then nextPoll = math.min(nextPoll, Now() + 20) end
    end
end

function W.Receive(prefix, message, channel, sender)
    if prefix ~= PREFIX or channel ~= "GUILD" or not W.data or not W.IsPublic(message) or type(message) ~= "string" or #message > 255 then return end
    sender = W.Normalize(sender)
    if not sender or sender == W.player or not W.roster[sender] then return end
    local fields = Split(message)
    if fields[1] ~= VERSION then return end
    local op = fields[2]
    if (op == "VQ" or op == "VR") and #fields == 3 then
        if not W.settings.checkForUpdates then return end
        if not W.ParseVersion(fields[3]) then return end
        if fields[3]~="0.0.0" and not W.CheckPeerVersion(fields[3]) then return end
        W.MarkSync()
        if W.isRelease and op == "VQ" and not versionReplyQueued and Now() - lastVersionSent >= 20 then
            versionReplyQueued = true
            Enqueue("VR|" .. W.version)
        end
        return
    elseif op == "DX" and #fields == 4 then
        ReceiveHistoryQuery(deathStream, fields[3], sender)
        ReceiveHistoryQuery(deathDeletionStream, fields[4], sender)
        return
    elseif op == "MQ" and #fields == 3 then
        ReceiveHistoryQuery(matchupStream, fields[3], sender)
        return
    elseif op == "RQ" and #fields == 3 then
        ReceiveHistoryQuery(recipeStream,fields[3],sender)
        return
    elseif op == "WQ" and #fields == 4 then
        ReceiveHistoryQuery(workOrderStream, fields[3], sender)
        ReceiveHistoryQuery(workClaimStream, fields[4], sender)
        return
    elseif op == "CQ" and #fields == 3 then
        ReceiveHistoryQuery(correctionStream, fields[3], sender)
        return
    elseif op=="BQ" and #fields==6 then
        for i,stream in ipairs({bountyStream,bountyKillStream,bountySettlementStream,bountyPaymentStream}) do ReceiveHistoryQuery(stream,fields[i+2],sender) end
        return
    elseif op=="JQ" and #fields==4 then
        ReceiveHistoryQuery(suggestionStream,fields[3],sender)
        ReceiveHistoryQuery(suggestionReviewStream,fields[4],sender)
        return
    elseif op=="LQ" and #fields==5 then
        for i,stream in ipairs({lootConfigStream,lootMemberStream,lootEventStream}) do ReceiveHistoryQuery(stream,fields[i+2],sender) end
        return
    elseif historyControls[op] then
        ReceiveHistoryControl(historyControls[op], op, fields, sender)
        return
    end
    if op == "H" and #fields == 3 then
        if not fields[3]:match("^%d+%-%d+%-%d+$") then return end
        W.MarkSync()
        if polls[sender] and Now() - polls[sender] < 20 then return end
        polls[sender] = Now()
        local digest = W.Digest()
        if fields[3] == digest then
            if Now() - lastPoll < 30 then W.syncState = "Matches an online guild peer" end
        elseif not pending[digest] then
            pending[digest] = Now() + 2 + math.random() * 5
        end
    elseif op == "D" and #fields == 3 then
        if not fields[3]:match("^%d+%-%d+%-%d+$") then return end
        W.MarkSync()
        if dashboardPolls[sender] and Now() - dashboardPolls[sender] < 20 then return end
        dashboardPolls[sender] = Now()
        local digest = W.DashboardDigest()
        if fields[3] ~= digest and not dashboardPending[digest] then dashboardPending[digest] = Now() + 2 + math.random() * 5 end
    elseif op == "Q" and #fields == 3 then
        if not fields[3]:match("^%d+%-%d+%-%d+$") then return end
        W.MarkSync()
        if recentPolls[sender] and Now() - recentPolls[sender] < 20 then return end
        recentPolls[sender] = Now()
        local digest = W.RecentKillDigest()
        if fields[3] ~= digest and not recentPending[digest] and (not recentOutgoing or recentOutgoing.digest ~= digest) then recentPending[digest] = Now() + 2 + math.random() * 5 end
    elseif op == "M" and #fields == 3 then
        if not fields[3]:match("^%d+%-%d+%-%d+$") then return end
        W.MarkSync()
        if periodPolls[sender] and Now() - periodPolls[sender] < 20 then return end
        periodPolls[sender] = Now()
        local digest = W.PeriodStatDigest()
        if fields[3] ~= digest and not periodPending[digest] and (not periodOutgoing or periodOutgoing.digest ~= digest) then periodPending[digest] = Now() + 2 + math.random() * 5 end
    elseif op == "KQ" and #fields == 3 then
        if not fields[3]:match("^%d+%-%d+%-%d+$") then return end
        W.MarkSync()
        if deletionPolls[sender] and Now() - deletionPolls[sender] < 20 then return end
        deletionPolls[sender] = Now()
        local digest = W.KillDeletionDigest()
        if fields[3] ~= digest and not deletionPending[digest] and (not deletionOutgoing or deletionOutgoing.digest ~= digest) then deletionPending[digest] = Now() + 2 + math.random() * 5 end
    elseif op == "KS" and #fields == 5 then
        local count = tonumber(fields[5])
        if #fields[3] > 32 or not fields[4]:match("^%d+%-%d+%-%d+$") or not count or count % 1 ~= 0 or count < 0 or count > W.MAX_KILL_DELETIONS then return end
        if not BeginTransfer(deletionSnapshots, sender, fields, count) then return end
        deletionPending[fields[4]] = nil
    elseif op == "KE" and #fields == 4 then
        local snapshot = deletionSnapshots[sender]
        if not snapshot or snapshot.id ~= fields[3] or snapshot.digest ~= fields[4] then return end
        W.MarkSync()
        deletionSnapshots[sender] = nil
        if snapshot.received ~= snapshot.count or W.KillDeletionDigest() ~= snapshot.digest then nextPoll = math.min(nextPoll, Now() + 20) end
    elseif op == "I" and #fields == 5 then
        local count = tonumber(fields[5])
        if #fields[3] > 32 or not fields[4]:match("^%d+%-%d+%-%d+$") or not count or count % 1 ~= 0 or count < 0 or count > W.MAX_PERIOD_STATS then return end
        if not BeginTransfer(periodSnapshots, sender, fields, count) then return end
        periodPending[fields[4]] = nil
    elseif op == "O" and #fields == 4 then
        local snapshot = periodSnapshots[sender]
        if not snapshot or snapshot.id ~= fields[3] or snapshot.digest ~= fields[4] then return end
        W.MarkSync()
        periodSnapshots[sender] = nil
        if snapshot.received ~= snapshot.count or W.PeriodStatDigest() ~= snapshot.digest then nextPoll = math.min(nextPoll, Now() + 20) end
    elseif op == "F" and #fields == 5 then
        local count = tonumber(fields[5])
        if #fields[3] > 32 or not fields[4]:match("^%d+%-%d+%-%d+$") or not count or count % 1 ~= 0 or count < 0 or count > W.MAX_RECENT_KILLS then return end
        if not BeginTransfer(recentSnapshots, sender, fields, count) then return end
        recentPending[fields[4]] = nil
    elseif op == "G" and #fields == 4 then
        local snapshot = recentSnapshots[sender]
        if not snapshot or snapshot.id ~= fields[3] or snapshot.digest ~= fields[4] then return end
        W.MarkSync()
        recentSnapshots[sender] = nil
        if snapshot.received ~= snapshot.count or W.RecentKillDigest() ~= snapshot.digest then nextPoll = math.min(nextPoll, Now() + 20) end
    elseif op == "S" and #fields == 5 then
        local count = tonumber(fields[5])
        if #fields[3] > 32 or not fields[4]:match("^%d+%-%d+%-%d+$") or not count or count % 1 ~= 0 or count < 0 or count > W.MAX_RECORDS + W.MAX_STATS + W.MAX_MATCHUPS then return end
        if not BeginTransfer(snapshots, sender, fields, count) then return end
         
        pending[fields[4]] = nil
    elseif op == "T" and #fields == 5 then
        if fields[3] ~= sender then return end
        if not W.ValidStat(sender, tonumber(fields[4]), tonumber(fields[5])) then return end
        W.MarkSync()
        if W.MergeStat(sender, tonumber(fields[4]), tonumber(fields[5])) and W.RefreshUI then W.RefreshUI() end
    elseif (op == "U" or op == "R" or op == "V" or op == "B" or op == "C" or op == "K" or op == "L" or op == "P" or op == "Y" or op == "KD" or op == "KR" or historyChunks[op]) and #fields >= 6 then
        if #fields[3] > 48 then return end
        ReceiveChunk(sender, op, fields[3], fields[4], fields[5], table.concat(fields, "|", 6))
    elseif op == "E" and #fields == 4 then
        local snapshot = snapshots[sender]
        if not snapshot or snapshot.id ~= fields[3] or snapshot.digest ~= fields[4] then return end
        W.MarkSync()
        snapshots[sender] = nil
        if snapshot.received == snapshot.count then
            W.lastSync, W.syncState = GetServerTime(), "Merged a guild peer's blacklist"
             
            if W.Digest() ~= snapshot.digest then nextPoll = math.min(nextPoll, Now() + 20) end
        else
            W.syncState = "Incomplete transfer; retrying"
            nextPoll = math.min(nextPoll, Now() + 20)
        end
        if W.RefreshUI then W.RefreshUI() end
    end
end

function W.StartSync()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("CHAT_MSG_ADDON")
    frame:SetScript("OnEvent", function(_, _, ...) W.Receive(...) end)
    local retries = { Now() + 20, Now() + 60 }
    C_Timer.NewTicker(0.25, function()
        local now = Now()
        for key, packet in pairs(incoming) do if packet.expires < now then incoming[key] = nil end end
        for key, snapshot in pairs(snapshots) do
            if snapshot.expires < now then snapshots[key] = nil; nextPoll = math.min(nextPoll, now + 20) end
        end
        for key, snapshot in pairs(recentSnapshots) do
            if snapshot.expires < now then recentSnapshots[key] = nil; nextPoll = math.min(nextPoll, now + 20) end
        end
        for key, snapshot in pairs(periodSnapshots) do
            if snapshot.expires < now then periodSnapshots[key] = nil; nextPoll = math.min(nextPoll, now + 20) end
        end
        for key, snapshot in pairs(deletionSnapshots) do
            if snapshot.expires < now then deletionSnapshots[key] = nil; nextPoll = math.min(nextPoll, now + 20) end
        end
        for _, stream in ipairs(historyStreams) do
            for key, snapshot in pairs(stream.snapshots) do
                if snapshot.expires < now then stream.snapshots[key] = nil; nextPoll = math.min(nextPoll, now + 20) end
            end
        end
        if not W.data or not W.roster[W.player] then return end
        for digest, due in pairs(pending) do
            if now >= due and SendSnapshot() then pending[digest] = nil end
        end
        for digest, due in pairs(dashboardPending) do
            if now >= due then SendDashboard(); dashboardPending[digest] = nil end
        end
        for digest, due in pairs(deletionPending) do
            if now >= due and SendKillDeletions() then deletionPending[digest] = nil end
        end
        for _, stream in ipairs(historyStreams) do
            for digest, due in pairs(stream.pending) do if now >= due and SendHistoryStream(stream) then stream.pending[digest] = nil end end
        end
        for digest, due in pairs(periodPending) do
            if now >= due and SendPeriodStats() then periodPending[digest] = nil end
        end
        for digest, due in pairs(recentPending) do
            if now >= due and SendRecentKills() then recentPending[digest] = nil end
        end
        local rosterPending=#teamPackets+#memberPackets>0
        if (#queue + #edits > 0 or rosterPending) and now >= nextSend then
            local destination = #edits > 0 and edits or queue
            if rosterPending and #edits==0 then
                 
                rosterTurn=rosterTurn%3+1
                if rosterTurn~=3 or #queue==0 then
                    destination=(#memberPackets==0 or (#teamPackets>0 and rosterTurn==1)) and teamPackets or memberPackets
                end
            end
            local message = destination[1]
            if not W.RecipeSharingAllowed() and message:match("^"..VERSION.."|RU|") then
                RecipePacketDone(message,false);table.remove(destination,1);return
            end
            if not W.isRelease and message:match("^"..VERSION.."|VQ|") then
                message=VERSION.."|VQ|0.0.0";destination[1]=message
            end
            if (not W.settings.checkForUpdates and message:match("^" .. VERSION .. "|V[QR]|"))
                or (not W.isRelease and message:match("^" .. VERSION .. "|VR|")) then
                table.remove(destination,1);versionReplyQueued=false;return
            end
            local result = C_ChatInfo.SendAddonMessage(PREFIX, message, "GUILD")
            local success = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0
            if result == success then W.MarkSync() end
            local throttled = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddonMessageThrottle
            if recipeCompletions[message] and result~=success and result~=throttled and (recipeRetries[message] or 0)<2 then
                recipeRetries[message]=(recipeRetries[message] or 0)+1;nextSend=now+2;return
            end
            if not throttled or result ~= throttled then
                table.remove(destination, 1)
                RecipePacketDone(message,result==success)
                if message:match("^" .. VERSION .. "|V[QR]|") then
                    if result == success then lastVersionSent = now end
                    if message:match("^" .. VERSION .. "|VR|") then versionReplyQueued = false end
                end
                if recentOutgoing and message == recentOutgoing.ending then recentOutgoing = nil end
                if periodOutgoing and message == periodOutgoing.ending then periodOutgoing = nil end
                if deletionOutgoing and message == deletionOutgoing.ending then deletionOutgoing = nil end
                for _, stream in ipairs(historyStreams) do if stream.outgoing and message == stream.outgoing.ending then stream.outgoing = nil end end
            end
            nextSend = now + (rosterPending and result==success and .5 or 1.1)
        end
        if #queue + #edits + #teamPackets + #memberPackets == 0 and now >= nextPoll then W.Poll() end
        for i, due in ipairs(retries) do
            if now >= due then retries[i] = math.huge; W.Poll() end
        end
    end)
end
