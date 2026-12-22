local _, W = ...
local PREFIX, VERSION = "WendigoGaming", "4"
local T=W.SyncTransport
local function Now() return GetTime() end
local serial,lastPoll,lastVersionSent,lastRosterSync=0,-100,-100,-100
local recipeReports, incoming, legacyCache = {}, {}, {}
local dashboardPolls, dashboardPending = {}, {}
local sentParts,partCursor={},0
local completed,completedRing,completeCursor={},{},0
local function RememberComplete(key)
    completeCursor=completeCursor%512+1
    local old=completedRing[completeCursor]
    if old then completed[old]=nil end
    completedRing[completeCursor],completed[key]=key,Now()+75
end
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
local lootSwapStream={startOp="LSS",endOp="LSE",update="LSU",row="LSR",limit="MAX_LOOT_MEMBERS",author="actor",maxChunks=12,
    list="LootSwapList",serialize="SerializeLootSwap",deserialize="DeserializeLootSwap",merge="MergeLootSwap"}
local lootPartyStream={startOp="LPS",endOp="LPE",update="LPU",row="LPR",limit="MAX_LOOT_MEMBERS",author="actor",maxChunks=32,
    list="LootPartyList",serialize="SerializeLootParty",deserialize="DeserializeLootParty",merge="MergeLootParty"}
local lootEventStream={startOp="LES",endOp="LEE",update="LEU",row="LER",limit="MAX_LOOT_EVENTS",author="actor",maxChunks=12,
    list="LootEventList",serialize="SerializeLootEvent",deserialize="DeserializeLootEvent",merge="MergeLootEvent"}
local raidScheduleStream={update="RGU",row="RGR",author="actor",maxChunks=12,
    list="RaidScheduleList",serialize="SerializeRaidSchedule",deserialize="DeserializeRaidSchedule",merge="MergeRaidSchedule"}
local raidResponseStream={update="RAU",row="RAR",author="member",maxChunks=12,
    list="RaidResponseList",serialize="SerializeRaidResponse",deserialize="DeserializeRaidResponse",merge="MergeRaidResponse"}
local pvpProfileStream={update="PVU",row="PVR",author="member",maxChunks=12,
    list="PvPProfileList",serialize="SerializePvPProfile",deserialize="DeserializePvPProfile",merge="MergePvPProfile"}
local pvpEventStream={update="PEU",row="PER",author="owner",maxChunks=12,
    list="PvPEventList",serialize="SerializePvPEvent",deserialize="DeserializePvPEvent",merge="MergePvPEvent"}
local pvpSignupStream={update="PSU",row="PSR",author="member",maxChunks=12,
    list="PvPSignupList",serialize="SerializePvPSignup",deserialize="DeserializePvPSignup",merge="MergePvPSignup"}
local baseStream={startOp="S",endOp="E",update="U",row="R",base=true}
local recentStream={startOp="F",endOp="G",update="K",row="L",limit="MAX_RECENT_KILLS",
    list="RecentKillList",serialize="SerializeRecentKill",deserialize="DeserializeRecentKill",merge="MergeRecentKill"}
local periodStream={startOp="I",endOp="O",update="P",row="Y",limit="MAX_PERIOD_STATS",
    list="PeriodStatList",serialize="SerializePeriodStat",deserialize="DeserializePeriodStat",merge="MergePeriodStat"}
local deletionStream={startOp="KS",endOp="KE",update="KD",row="KR",limit="MAX_KILL_DELETIONS",admin=true,
    list="KillDeletionList",serialize="SerializeKillDeletion",deserialize="DeserializeKillDeletion",merge="MergeKillDeletion"}
local streams={baseStream,recentStream,periodStream,deletionStream,deathDeletionStream,deathStream,matchupStream,
    correctionStream,workOrderStream,workClaimStream,recipeStream,suggestionStream,suggestionReviewStream,
    bountyStream,bountyKillStream,bountySettlementStream,bountyPaymentStream,lootConfigStream,lootMemberStream,
    lootEventStream,lootSwapStream,lootPartyStream,raidScheduleStream,raidResponseStream,
    pvpProfileStream,pvpEventStream,pvpSignupStream}
local chunks,controls={},{}
for _,stream in ipairs(streams) do
    stream.polls,stream.snapshots={},{}
    chunks[stream.update],chunks[stream.row]=stream,stream
    if stream.startOp then controls[stream.startOp],controls[stream.endOp]=stream,stream end
end
W.SyncStreams=streams

function W.MarkSync()
    if not W.data then return end
    local now=GetServerTime()
    local old=W.lastSync
    W.lastSync,W.data.lastSync=now,now
    if not old or math.floor(old/60)~=math.floor(now/60) then
        if W.RefreshSyncLabel then W.RefreshSyncLabel() end
        if W.RefreshWorkOrdersSyncLabel then W.RefreshWorkOrdersSyncLabel() end
    end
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

 
 
function W.InvalidateLegacy(row)
    if not row then legacyCache={} else legacyCache[(row=="RT" or row=="RV") and "R" or row]=nil end
end
local function Digest(stream)
    local key=stream.row
    if not legacyCache[key] then
        legacyCache[key]=W.SyncIndex.LegacyDigest(key) or (stream.base and W.Digest() or StreamDigest(stream))
    end
    return legacyCache[key]
end

local function ID()
    serial=serial+1
    return math.floor(Now()*1000).."."..serial
end

local function Enqueue(message,lane,key,done,allowed)
    return T.Enqueue({message=VERSION.."|"..message,lane=lane or "check",key=key,done=done,allowed=allowed})
end

local function Packets(mode,id,text)
    local chunks,packets,start={},{},1
    while start<=#text do
        local cut=math.min(start+180,#text+1)
        while cut<=#text and text:byte(cut)>=128 and text:byte(cut)<192 do cut=cut-1 end
        chunks[#chunks+1]=text:sub(start,cut-1)
        start=cut
    end
    for index,chunk in ipairs(chunks) do
        packets[index]=table.concat({VERSION,mode,id,index,#chunks,chunk},"|")
    end
    return packets
end
 
 
function W.NoteSentPart(message,allowed)
    local op,id,index,total=message:match("^4|(%u+)|(z?%d+%.%d+)|(%d+)|(%d+)|")
    if not total or tonumber(total)<2 then return end
    partCursor=partCursor%384+1
    sentParts[partCursor]={op=op,id=id,index=index,message=message,expires=Now()+45,allowed=allowed}
end
function W.ResendSyncParts(f)
    if #f~=6 or not f[5]:match("^z?%d+%.%d+$") or #f[6]>50 or not f[6]:match("^[%d,]+$") then return end
    if f[3]~=W.player then
        local p=incoming[f[3]..":"..f[4]..":"..f[5]]
        if p and p.retry then
            for n in f[6]:gmatch("%d+") do
                if not p.chunks[tonumber(n)] then
                    p.retry=math.max(p.retry,Now()+2+math.random())
                    if p.queued then T.Cancel(p.queued);p.queued=nil end
                    break
                end
            end
        end
        return
    end
    local want={}
    for n in f[6]:gmatch("%d+") do want[n]=true end
    for _,part in pairs(sentParts) do
        if part.expires>=Now() and part.op==f[4] and part.id==f[5] and want[part.index] then
            local key="resend:"..part.op..":"..part.id..":"..part.index
            T.Enqueue({message=part.message,key=key,lane="current",allowed=part.allowed})
        end
    end
end
local function MissingParts(p,now)
    if not p.retry or now<p.retry or not W.SyncEngine.Peer(p.sender) then return end
    local want={}
    for n=1,p.total do if not p.chunks[n] then
        want[#want+1]=n
        if #want==12 then break end
    end end
    local request=table.concat({"ZP",p.sender,p.mode,p.id,table.concat(want,",")},"|")
    p.queued=request
    Enqueue(request,"check",request,nil,function() return incoming[p.key]==p and p.queued==request end)
    p.attempts=(p.attempts or 0)+1
    p.retry=p.attempts<3 and now+5 or nil
end
function W.SyncPartsPending(sender,wire)
    for _,p in pairs(incoming) do
        if p.sender==sender and p.wire==wire and p.retry then return true end
    end
end
W.SyncPackets=Packets
W.SyncPacketID=ID
local priorities={RU="recipes",T="normal",V="normal",P="normal",MU="normal",K="normal",DL="normal",BK="normal",PVU="normal"}
local function SendText(text,mode,id,callback,key,allowed)
    local packets
    local row=chunks[mode] and chunks[mode].row or mode=="V" and "RV" or "C"
    local permitted=mode~="C" and W.SyncEngine.Remember(row,text)
    local function Done(ok)
        if callback then callback(ok) end
        if ok and mode~="RU" and W.SyncAdvertise then W.SyncAdvertise(row,text) end
    end
    local index=0
    local job={lane=priorities[mode] or "live",key=key,replace=key~=nil,done=Done,
        allowed=function() return (not permitted or permitted()) and (not allowed or allowed()) end}
    job.produce=function(task)
        if not packets then packets=Packets(mode,id,text) end
        index=index+1
        task.last=index==#packets
        return packets[index]
    end
    if T.Enqueue(job) then return true end
    Done(false)
    return false
end

function W.BroadcastEdit(record)
    if not W.ValidRecord(record) then return false end
    return SendText(W.Serialize(record),"U",ID(),nil,"edit:"..W.RecordKey(record.name,W.Kind(record)))
end
function W.BroadcastStat(member,kills,deaths)
    local text=W.SerializeStat(member,{kills=kills,deaths=deaths})
    local permitted=W.SyncEngine.Remember("RT",text)
    return T.Enqueue({allowed=permitted,message=table.concat({VERSION,"T",member,kills,deaths},"|"),lane="normal",key="stat:"..member,replace=true,
        done=function(ok) if ok then W.SyncAdvertise("RT",text) end end})
end
function W.BroadcastMatch(r)
    SendText(W.SerializeMatch(r),"V",ID(),nil,"match:"..W.MatchKey(r.member,r.name,r.kind))
end
function W.BroadcastDashboard(r) SendText(W.SerializeDashboard(r),"B",ID()) end
function W.BroadcastRecentKill(r) SendText(W.SerializeRecentKill(r),"K",ID()) end
function W.BroadcastPeriodStat(r)
    SendText(W.SerializePeriodStat(r),"P",ID(),nil,"period:"..W.PeriodStatKey(r.member,r.period,r.start))
end
function W.BroadcastKillDeletion(r) SendText(W.SerializeKillDeletion(r),"KD",ID()) end
function W.BroadcastRecentDeath(r) SendText(W.SerializeRecentDeath(r),"DL",ID()) end
function W.BroadcastPeriodMatch(r)
    SendText(W.SerializePeriodMatch(r),"MU",ID(),nil,"pm:"..W.PeriodMatchKey(r))
end
function W.BroadcastDeathDeletion(r) SendText(W.SerializeDeathDeletion(r),"DDL",ID()) end
function W.BroadcastCorrection(r) SendText(W.SerializeCorrection(r),"CU",ID()) end
function W.BroadcastWorkOrder(r)
    if r.recipient and r.recipient~="" then return W.SendPrivateWorkOrder(r) end
    SendText(W.SerializeWorkOrder(r),"WO",ID(),nil,"wo:"..r.id)
end
function W.BroadcastWorkClaim(r)
    local order=W.data and W.data.workOrders[r.orderID]
    if not order then return end
    if order.recipient and order.recipient~="" then return W.SendPrivateWorkClaim(r,order) end
    SendText(W.SerializeWorkClaim(r),"WA",ID(),nil,"claim:"..r.orderID..":"..r.member)
end

function W.BroadcastWorkRecipePage(record,serialized)
    if not W.RecipeSharingAllowed() or record.member~=W.player then return false end
    local book=record.member..":"..record.professionID
    local key=book..":"..record.revision
    local report=recipeReports[key]
    if not report then
        report={remaining=record.total,pages={}}
        recipeReports[key]=report
    end
    if report.pages[record.page] then return true end
    report.pages[record.page]=true
    local function Current()
        local current=W.data.workRecipePending[book] or W.data.workRecipeBooks[book]
        return W.RecipeSharingAllowed() and current and current.revision==record.revision
    end
    local function Done(ok)
        if not ok then report.failed=true end
        report.remaining=report.remaining-1
        if report.remaining>0 then return end
        recipeReports[key]=nil
        if Current() then
            if report.failed then W.recipeSyncError="Some recipe data could not be sent. Automatic repair is pending."
            else W.recipeSyncError=nil;W.MarkRecipeSync("sent") end
            W.ScheduleSyncCheck(2)
        end
        if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions(true) end
    end
    return SendText(serialized or W.SerializeWorkRecipePage(record),"RU",ID(),Done,nil,Current)
end
function W.BroadcastRecipeDelta(record,message)
    local book=record.member..":"..record.professionID
    local key=book..":"..record.revision
    local function Current()
        local current=W.data.workRecipeBooks[book]
        return W.RecipeSharingAllowed() and current and current.revision==record.revision
    end
    W.SyncEngine.Remember("RR",W.SerializeWorkRecipePage(record))
    recipeReports[key]={remaining=1}
    local ok=T.Enqueue({message=message,lane="live",allowed=Current,done=function(sent)
        recipeReports[key]=nil
        if Current() then
            if sent then W.recipeSyncError=nil;W.MarkRecipeSync("sent")
            else W.recipeSyncError="Recipe update delayed. Automatic repair is pending." end
            W.ScheduleSyncCheck(3)
        end
    end})
    if not ok then recipeReports[key]=nil end
    return ok
end
function W.RecipeSyncPending() return W.RecipeSharingAllowed() and next(recipeReports)~=nil or false end
function W.RequestRecipeSync() return W.ScheduleSyncCheck(.25) end
function W.BroadcastBounty(record) SendText(W.SerializeBounty(record),bountyStream.update,ID()) end
function W.BroadcastBountyKill(record) SendText(W.SerializeBountyKill(record),bountyKillStream.update,ID()) end
function W.BroadcastBountySettlement(record) SendText(W.SerializeBountySettlement(record),bountySettlementStream.update,ID()) end
function W.BroadcastBountyPayment(record) SendText(W.SerializeBountyPayment(record),bountyPaymentStream.update,ID()) end
function W.BroadcastSuggestion(record) SendText(W.SerializeSuggestion(record),suggestionStream.update,ID()) end
function W.BroadcastSuggestionReview(record) SendText(W.SerializeSuggestionReview(record),suggestionReviewStream.update,ID()) end
function W.BroadcastLootConfig(record) SendText(W.SerializeLootConfig(record),lootConfigStream.update,ID()) end
function W.BroadcastLootMember(record) SendText(W.SerializeLootMember(record),lootMemberStream.update,ID(),nil,"member:"..record.id) end
function W.BroadcastLootSwap(record) SendText(W.SerializeLootSwap(record),lootSwapStream.update,ID()) end
function W.BroadcastLootParty(record)
     
    local data=W.data
    C_Timer.After(.35,function()
        if W.data==data and data.lootParties[record.id]==record and W.player==record.actor
            and W.CanEditLootRoster(record.team,record.raid,record.actor) then
            SendText(W.SerializeLootParty(record),lootPartyStream.update,ID(),nil,"party:"..record.id)
        end
    end)
end
function W.BroadcastLootEvent(record) SendText(W.SerializeLootEvent(record),lootEventStream.update,ID()) end
function W.BroadcastRaidSchedule(record)
    return SendText(W.SerializeRaidSchedule(record),raidScheduleStream.update,ID(),nil,"schedule:"..record.id)
end
function W.BroadcastRaidResponse(record)
    return SendText(W.SerializeRaidResponse(record),raidResponseStream.update,ID(),nil,"response:"..record.id)
end
function W.BroadcastPvPProfile(r)
    return SendText(W.SerializePvPProfile(r),pvpProfileStream.update,ID(),nil,"pvp:"..r.id)
end
function W.BroadcastPvPEvent(r)
    return SendText(W.SerializePvPEvent(r),pvpEventStream.update,ID(),nil,"event:"..r.id)
end
function W.BroadcastPvPSignup(r)
    return SendText(W.SerializePvPSignup(r),pvpSignupStream.update,ID(),nil,"signup:"..r.id)
end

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

local function BaseRows()
    local rows={}
    for _,bucket in ipairs({"records","stats","matchups"}) do
        local keys={}
        for key in pairs(W.data[bucket]) do keys[#keys+1]=key end
        table.sort(keys)
        for _,key in ipairs(keys) do rows[#rows+1]={bucket,key,W.data[bucket][key]} end
    end
    return rows
end
local function LegacyRow(stream,r)
    if not stream.base then return W[stream.serialize](r) end
    if r[1]=="records" then return W.Serialize(r[3]) end
    if r[1]=="stats" then return W.SerializeStat(r[2],r[3]) end
    return W.SerializeMatch(r[3])
end

local function SendHistoryStream(stream,subset)
    if not W.data then return false end
    local key="old:"..stream.row
    if T.Has(key) and not subset then return true end
    local list=subset or (stream.base and BaseRows() or W[stream.list]())
    if #list==0 then return true end
    if stream==lootConfigStream then
        table.sort(list,function(a,b) return a.revision>b.revision end)
    elseif stream==lootMemberStream and stream.requesters then
        list=PrioritizeMembers(list,stream.requesters)
        stream.requesters=nil
    end
    local id,digest=ID(),Digest(stream)
    local row,index,packets=0,0,nil
    local lane=stream==lootMemberStream and "roster" or
        (stream==lootConfigStream or stream==lootPartyStream or stream==lootSwapStream) and "current" or "legacy"
    if not subset then stream.queued=digest end
    local queued=T.Enqueue({key=subset and key..":"..id or key,lane=lane,done=function(ok)
        if ok and not subset then stream.offered,stream.offeredAt=digest,Now() end
    end,produce=function(job)
        if row==0 then
            if not subset then stream.queued=nil end
            row=1
            return table.concat({VERSION,stream.startOp,id,digest,#list},"|")
        end
        if not packets then
            if not list[row] then
                job.last=true
                return table.concat({VERSION,stream.endOp,id,digest},"|")
            end
            packets=Packets(stream.row,id..":"..row,LegacyRow(stream,list[row]))
            index=1
        end
        local message=packets[index]
        if index==#packets then row=row+1;packets=nil else index=index+1 end
        return message
    end})
    if not queued and not subset then stream.queued=nil end
    return queued
end

local function LootQuery()
    local function Query(op,stream)
        local digest=Digest(stream)
        if digest~="0-1-0" then Enqueue(op.."|"..digest,"check",op) end
    end
    Query("LPQ",lootPartyStream)
    Query("LSQ",lootSwapStream)
    Enqueue("LQ|"..Digest(lootConfigStream).."|"..Digest(lootMemberStream).."|"..Digest(lootEventStream),"check","LQ")
end

function W.RequestLootSync()
    if not W.data or not W.CanViewLoot() then return end
    if W.SyncEngine then W.SyncEngine.FocusLoot() end
end

function W.SyncLootRoster(teamID,raid)
    if not W.CanEditLootRoster(teamID,raid) then return false,"Select a group you lead." end
    if Now()-lastRosterSync<20 then return false,"Please wait before syncing again." end
    lastRosterSync=Now()
    W.RequestLootSync()
     
     
    local configs,rows,swaps,included={},{},{},{}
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
    for _,r in ipairs(W.LootSwapList()) do
        if r.team==teamID and r.raid==raid then swaps[#swaps+1]=r;Include(r.grant) end
    end
    local party=W.data.lootParties[teamID..":"..raid]
    if party and W.ValidLootParty(party) then Include(party.grant) else party=nil end
    if not SendHistoryStream(lootConfigStream,configs) or not SendHistoryStream(lootMemberStream,rows)
        or party and not SendHistoryStream(lootPartyStream,{party})
        or #swaps>0 and not SendHistoryStream(lootSwapStream,swaps) then
        return false,"Sync queue full. Try again shortly."
    end
    return true,"Roster sync queued."
end

local queries={
    {"H",baseStream},{"Q",recentStream},{"M",periodStream},{"KQ",deletionStream},
    {"DX",deathStream,deathDeletionStream},{"MQ",matchupStream},{"CQ",correctionStream},
    {"WQ",workOrderStream,workClaimStream},{"RQ",recipeStream},
    {"BQ",bountyStream,bountyKillStream,bountySettlementStream,bountyPaymentStream},
    {"JQ",suggestionStream,suggestionReviewStream}
}
local queryByOp={}
for _,query in ipairs(queries) do queryByOp[query[1]]=query end
queryByOp.LQ={"LQ",lootConfigStream,lootMemberStream,lootEventStream}
queryByOp.LPQ={"LPQ",lootPartyStream}
queryByOp.LSQ={"LSQ",lootSwapStream}

function W.ResetSync()
    T.Reset()
    sentParts,partCursor={},0
    completed,completedRing,completeCursor={},{},0
    recipeReports,incoming,legacyCache={},{},{}
    dashboardPending,dashboardPolls={},{}
    lastPoll,lastVersionSent,lastRosterSync=-100,-100,-100
    for _,stream in ipairs(streams) do
        stream.polls,stream.snapshots,stream.pending,stream.requesters={},{},nil,nil
        stream.observed,stream.lastReturn,stream.deferred={},-100,nil
        stream.offered,stream.offeredAt,stream.queued=nil,nil,nil
    end
    W.initialPoll,W.recipeSyncError,W.syncState=nil,nil,"Waiting for guild peers"
    local stamp=W.data and W.data.lastSync
    W.lastSync=type(stamp)=="number" and stamp>=1 and stamp%1==0 and stamp<=GetServerTime()+300 and stamp or nil
    W.ResetPrivateOrders()
    W.SyncEngine.Reset()
    if W.RefreshSyncLabel then W.RefreshSyncLabel() end
end

function W.SyncVersionCheck()
    if not W.settings.checkForUpdates then return end
    Enqueue("VQ|"..(W.isRelease and W.version or "0.0.0"),"check","VQ",function(ok)
        if ok then lastVersionSent=Now() end
    end,function() return W.settings.checkForUpdates end)
end

 
function W.LegacyPoll(manual)
    if not W.data or not W.roster[W.player] or not manual and Now()-lastPoll<15 then return end
    if not W.SyncIndex.ready then W.SyncEngine.LegacyRetry(1,manual);return end
    lastPoll=Now()
    for _,query in ipairs(queries) do
        local fields={query[1]}
        for i=2,#query do fields[i]=Digest(query[i]) end
        Enqueue(table.concat(fields,"|"),"check",query[1])
    end
    Enqueue("D|"..W.DashboardDigest(),"check","D")
    if next(W.data.lootConfigs or {}) or W.CanViewLoot() then LootQuery() end
    W.PollPrivateOrders(true)
    if manual then
         
         
        for _,stream in ipairs(streams) do
            for member,hash in pairs(stream.observed or {}) do
                if W.SyncEngine.LegacyActive(member) and hash~=Digest(stream) and not Digest(stream):match("^0%-") then
                    stream.pending={digest=Digest(stream),due=Now()+1+math.random()*2}
                    break
                end
            end
        end
    end
end

function W.Poll(manual)
    if manual then return W.SyncAll() end
    return W.ScheduleSyncCheck(0)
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

local function ReceiveChunk(sender,mode,id,index,total,chunk)
    index,total=tonumber(index),tonumber(total)
    local dashboard=mode=="B" or mode=="C"
    local stream=chunks[mode]
    if not index or not total or index%1~=0 or total%1~=0 or index<1 or index>total or
        total>(stream and stream.maxChunks or (dashboard and 12 or 6)) or #chunk>180 then return end
    local row=stream and mode==stream.row
    local repair=(row or mode=="C") and id:match("^z%d+%.%d+$")~=nil
    local snapshot,recordIndex
    if repair then
        if not W.SyncEngine.Peer(sender) then return end
        W.SyncEngine.Progress(sender,mode)
    elseif row then
        local snapshotID,number=id:match("^([^:]+):(%d+)$")
        recordIndex=tonumber(number)
        snapshot=stream.snapshots[sender]
        if not snapshot or snapshot.id~=snapshotID or not recordIndex or recordIndex<1
            or recordIndex>snapshot.count or snapshot.seen[recordIndex] then return end
        snapshot.expires=Now()+60
    elseif mode=="U" and not W.CanEdit(sender) or mode=="B" and not W.CanManageDashboard(sender)
        or stream and ((stream.admin and not W.CanManageDashboard(sender)) or
        (stream.corrector and not W.CanCorrectStats(sender)) or (stream.editor and not W.CanEdit(sender))) then return end
    local key=sender..":"..mode..":"..id
    if total>1 and completed[key] and completed[key]>Now() then return end
    local packet=incoming[key]
    if not packet then
        local count=0
        for _ in pairs(incoming) do count=count+1 end
        if count>=32 then W.ScheduleSyncCheck(6);return end
        packet={total=total,chunks={},key=key}
        if total>1 and not snapshot and id:match("^z?%d+%.%d+$") then
            packet.sender,packet.mode,packet.id=sender,mode,id
            packet.wire=stream and stream.row or mode=="V" and "R" or "C"
        end
        incoming[key]=packet
    end
    if packet.total~=total or packet.chunks[index] then return end
    packet.chunks[index]=chunk
    if packet.sender then
        if packet.queued then T.Cancel(packet.queued);packet.queued=nil end
        local delay=index==total and .55 or repair and 6 or total>6 and 4 or 2.5
        packet.jitter=packet.jitter or W.SyncEngine.PartDelay(sender)
        packet.retry=Now()+delay+packet.jitter
    end
    packet.expires=Now()+30
    for i=1,total do if not packet.chunks[i] then return end end
    incoming[key]=nil
    if total>1 then RememberComplete(key) end
    local text=table.concat(packet.chunks)
    local changed=false
    if dashboard then
        local record=W.DeserializeDashboard(text)
        if not record or mode=="B" and (record.actor~=sender or record.rank~=W.roster[sender].rank) then return end
        changed=W.MergeDashboard(record)
        dashboardPending[W.DashboardDigest()]=nil
    elseif mode=="U" or mode=="R" or mode=="V" then
        local member,kills,deaths=DeserializeStat(text)
        local match=not member and DeserializeMatch(text)
        local record=not member and not match and W.Deserialize(text)
        if not member and not match and not record then return end
        if mode=="U" and (not record or record.actor~=sender or record.rank~=W.roster[sender].rank) then return end
        if mode=="V" and (not match or match.member~=sender) then return end
        if member then changed=W.MergeStat(member,kills,deaths)
        elseif match then changed=W.MergeMatch(match.member,match.name,match.kind,match.kills,match.deaths)
        else changed=W.Merge(record) end
        if changed and record then W.SyncRefresh("blacklist") end
    elseif stream then
        local record=W[stream.deserialize](text)
        if not record then return end
        if stream==workOrderStream and record.recipient and record.recipient~="" then return end
        if stream==workClaimStream then
            local order=W.data.workOrders[record.orderID]
            if order and order.recipient and order.recipient~="" then return end
        end
        if mode==stream.update then
            if stream.admin or stream.corrector or stream.editor then
                if record.actor~=sender or ((stream.admin or stream.editor) and record.rank~=W.roster[sender].rank) then return end
            elseif record[stream.author or "member"]~=sender then return end
        end
        changed=W[stream.merge](record,mode==stream.update)
    end
    W.MarkSync()
    if snapshot then snapshot.seen[recordIndex]=true;snapshot.received=snapshot.received+1 end
    if repair then W.SyncEngine.Repaired(sender,mode,text,changed) end
    if changed then
        if not stream or stream.base or stream==periodStream or stream==recentStream or stream==deletionStream
            or stream==deathStream or stream==deathDeletionStream or stream==matchupStream or stream==correctionStream then
            W.SyncRefresh("combat")
        end
        if stream~=recipeStream then W.SyncEngine.RemoteChange(sender) end
    end
end

local function ValidDigest(value)
    return value and #value<=30 and value:match("^%d+%-%d+%-%d+$")
end
local function ReceiveHistoryQuery(stream,digest,sender)
    if not ValidDigest(digest) then return end
    W.MarkSync()
    if not W.SyncIndex.ready then
        stream.deferred=stream.deferred or {}
        stream.deferred[sender]=digest
        return
    end
    local previous=stream.observed[sender]
    stream.observed[sender]=digest
    if stream.polls[sender] and Now()-stream.polls[sender]<15 then return end
    stream.polls[sender]=Now()
    local own=Digest(stream)
    if digest==own or own:match("^0%-") then return end
     
     
    local count=tonumber(own:match("^%d+"))
    local theirs=tonumber(digest:match("^%d+"))
    if previous and stream.offered==own and Now()-stream.offeredAt<15
        and theirs>tonumber(previous:match("^%d+")) and theirs<count then return end
    for _,transfer in pairs(stream.snapshots) do
        if transfer.digest==own and transfer.count==count then return end
    end
    local snapshot=stream.snapshots[sender]
    if snapshot and snapshot.digest==digest and snapshot.count>tonumber(own:match("^%d+")) then return end
    if stream==lootMemberStream then
        stream.requesters=stream.requesters or {};stream.requesters[sender]=true
    end
    if not stream.pending and not T.Has("old:"..stream.row) then
        stream.pending={digest=own,due=Now()+W.SyncEngine.LegacyDelay(sender)}
    end
end

local function ReceiveControl(stream,op,fields,sender)
    if op==stream.startOp and #fields==5 then
        local count=tonumber(fields[5])
        local limit=stream.base and W.MAX_RECORDS+W.MAX_STATS+W.MAX_MATCHUPS or W[stream.limit]
        if #fields[3]>32 or not ValidDigest(fields[4]) or not count or count%1~=0 or count<0 or count>limit then return end
        if not BeginTransfer(stream.snapshots,sender,fields,count) then return end
        W.SyncEngine.ExpectLoot(stream.row,count)
        if tonumber(fields[4]:match("^%d+"))==count then
            if stream.pending and stream.pending.digest==fields[4] then
                stream.pending,stream.requesters=nil,nil
            end
            if stream.queued==fields[4] then
                T.Cancel("old:"..stream.row)
                stream.queued=nil
            end
        end
    elseif op==stream.endOp and #fields==4 then
        local snapshot=stream.snapshots[sender]
        if not snapshot or snapshot.id~=fields[3] or snapshot.digest~=fields[4] then return end
        W.MarkSync()
        stream.snapshots[sender]=nil
        if snapshot.received==snapshot.count and tonumber(snapshot.digest:match("^%d+"))==snapshot.count then
            stream.offered,stream.offeredAt=snapshot.digest,Now()
        end
        if snapshot.received~=snapshot.count then
            W.SyncEngine.LegacyRetry()
        elseif Digest(stream)~=snapshot.digest and not W.SyncEngine.Peer(sender) and Now()-stream.lastReturn>30 then
             
             
            stream.lastReturn=Now()
            stream.pending={digest=Digest(stream),due=Now()+1+math.random()*2}
        end
    end
end

local function Receive(prefix,message,channel,sender)
    if not W.IsPublic(prefix) or not W.IsPublic(channel) or not W.IsPublic(sender) then return end
    if prefix~=PREFIX or channel~="GUILD" or not W.data or not W.IsPublic(message)
        or type(message)~="string" or #message>255 then return end
    sender=W.Normalize(sender)
    if not sender or sender==W.player or not W.roster[sender] then return end
    local fields=Split(message)
    if fields[1]~=VERSION or not fields[2] then return end
    local op=fields[2]
    T.stats.received=T.stats.received+1
    if op:sub(1,1)=="Z" then
        W.SyncEngine.Receive(op,fields,sender)
    elseif (op=="VQ" or op=="VR") and #fields==3 then
        if not W.settings.checkForUpdates or not W.ParseVersion(fields[3]) then return end
        if fields[3]~="0.0.0" and not W.CheckPeerVersion(fields[3]) then return end
        W.MarkSync()
        if W.isRelease and op=="VQ" and Now()-lastVersionSent>=20 then
            Enqueue("VR|"..W.version,"check","VR",function(ok)
                if ok then lastVersionSent=Now() end
            end,function() return W.isRelease and W.settings.checkForUpdates end)
        end
    elseif queryByOp[op] and #fields==#queryByOp[op]+1 then
        local q=queryByOp[op]
        for i=2,#q do if not ValidDigest(fields[i+1]) then return end end
        W.SyncEngine.LegacyPeer(sender,op)
        for i=2,#q do ReceiveHistoryQuery(q[i],fields[i+1],sender) end
        if op=="LQ" then
            if next(W.data.lootSwaps or {}) then ReceiveHistoryQuery(lootSwapStream,"0-1-0",sender) end
            if next(W.data.lootParties or {}) then ReceiveHistoryQuery(lootPartyStream,"0-1-0",sender) end
        end
    elseif controls[op] then
        ReceiveControl(controls[op],op,fields,sender)
    elseif op=="D" and #fields==3 and ValidDigest(fields[3]) then
        W.MarkSync()
        if dashboardPolls[sender] and Now()-dashboardPolls[sender]<20 then return end
        dashboardPolls[sender]=Now()
        local digest=W.DashboardDigest()
        if fields[3]~=digest and not dashboardPending[digest] then dashboardPending[digest]=Now()+1+math.random()*2 end
    elseif op=="T" and #fields==5 then
        if fields[3]~=sender or not W.ValidStat(sender,tonumber(fields[4]),tonumber(fields[5])) then return end
        W.MarkSync()
        if W.MergeStat(sender,tonumber(fields[4]),tonumber(fields[5])) then
            W.SyncRefresh("combat",true);W.SyncEngine.RemoteChange(sender)
        end
    elseif (chunks[op] or op=="V" or op=="B" or op=="C") and #fields>=6 then
        if #fields[3]>48 then return end
        ReceiveChunk(sender,op,fields[3],fields[4],fields[5],table.concat(fields,"|",6))
    end
end
function W.Receive(...)
    local wasReceiving=W.receivingSync
    W.receivingSync=true
    local ok,err=pcall(Receive,...)
    W.receivingSync=wasReceiving
    if not ok then error(err,0) end
end

function W.StartSync()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local frame=CreateFrame("Frame")
    frame:RegisterEvent("CHAT_MSG_ADDON")
    frame:SetScript("OnEvent",function(_,_,...) W.Receive(...) end)
    C_Timer.NewTicker(.25,function()
        local now=Now()
        if not W.data or not W.roster[W.player] then
            W.SyncEngine.StatusTick(now)
            return
        end
        for key,packet in pairs(incoming) do
            if packet.expires<now then incoming[key]=nil;W.ScheduleSyncCheck(1)
            elseif packet.retry then MissingParts(packet,now) end
        end
        for _,stream in ipairs(streams) do
            for key,snapshot in pairs(stream.snapshots) do
                if snapshot.expires<now then stream.snapshots[key]=nil;W.SyncEngine.LegacyRetry() end
            end
            if stream.deferred and W.SyncIndex.ready then
                for sender,digest in pairs(stream.deferred) do
                    if W.roster[sender] then ReceiveHistoryQuery(stream,digest,sender) end
                end
                stream.deferred=nil
            end
            if stream.pending and now>=stream.pending.due and W.SyncIndex.ready then
                if SendHistoryStream(stream) then stream.pending=nil end
            end
        end
        for digest,due in pairs(dashboardPending) do
            if now>=due then
                for _,key in ipairs({"message","priority"}) do
                    local r=W.GetDashboard(key)
                    if r then SendText(W.SerializeDashboard(r),"C",ID()) end
                end
                dashboardPending[digest]=nil
            end
        end
        W.SyncEngine.Tick(now)
        T.Tick(now)
        W.SyncEngine.StatusTick(now)
    end)
end
