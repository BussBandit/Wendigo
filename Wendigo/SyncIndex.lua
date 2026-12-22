local _, W = ...
local I={ordered={},byCode={},byField={}}
W.SyncIndex=I

 
 
local function Scope(code,field,kind,lane,label)
    local s={code=code,field=field,kind=kind,lane=lane,label=label,
        wire=(code=="RT" or code=="RV") and "R" or code}
    I.ordered[#I.ordered+1]=s
    s.lastByte=#I.ordered*8
    I.byField[field],I.byCode[code]=s,s
    return s
end
Scope("LCR","lootConfigs","LootConfig","current","Loot")
Scope("LMR","lootMembers","LootMember","roster","Loot")
Scope("LSR","lootSwaps","LootSwap","current","Loot")
Scope("LPR","lootParties","LootParty","current","Loot")
Scope("WOR","workOrders","WorkOrder","current","Work Orders")
Scope("WAR","workClaims","WorkClaim","current","Work Orders")
Scope("BOR","bounties","Bounty","current","Bounties")
Scope("JSR","blacklistSuggestions","Suggestion","normal","Suggestions")
Scope("JRR","suggestionReviews","SuggestionReview","normal","Suggestions")
Scope("R","records","Record","normal","Blacklist")
Scope("KR","killDeletions","KillDeletion","normal","Combat")
Scope("DDR","deathDeletions","KillDeletion","normal","Combat")
Scope("L","recentKills","RecentKill","normal","Combat")
Scope("DR","recentDeaths","RecentDeath","normal","Combat")
Scope("RT","stats","Stat","normal","Combat")
Scope("Y","periodStats","PeriodStat","normal","Combat")
Scope("CR","corrections","Correction","normal","Combat")
Scope("BKR","bountyKills","BountyKill","normal","Bounties")
Scope("BSR","bountySettlements","BountySettlement","normal","Bounties")
Scope("BPR","bountyPayments","BountyPayment","normal","Bounties")
Scope("RR","workRecipeBooks","WorkRecipePage","recipes","Recipes")
Scope("C","dashboard","Dashboard","archive","Blacklist")
Scope("LER","lootEvents","LootEvent","archive","Loot history")
Scope("RV","matchups","Match","archive","Combat")
Scope("MR","periodMatchups","PeriodMatch","archive","Combat")
I.z1Length=8*#I.ordered
Scope("RGR","raidSchedules","RaidSchedule","current","Raid schedules")
Scope("RAR","raidResponses","RaidResponse","normal","Raid schedules")
I.z2Length=8*#I.ordered
Scope("PVR","pvpProfiles","PvPProfile","normal","PvP")
Scope("PER","pvpEvents","PvPEvent","current","PvP")
Scope("PSR","pvpSignups","PvPSignup","normal","PvP")

local floor,format=math.floor,string.format
local MOD=2147483647
 
 
local function Fingerprint(text)
    local a,b,first,second=17,1,0,0
    for i=1,#text do
        local byte=text:byte(i)
        a=(a*65599+byte)%MOD
        b=(b+a)%65521
        first=first+byte
        second=second+first
    end
     
    return a,b,(first+10)%65521,(second+first+10)%65521
end
function I.Token(text)
    local a,b,first,second=Fingerprint(text)
    return format("%08x%04x",a,b),(a+b*257+1)%MOD,first,second
end
local function Hex(sum,n)
    return n==0 and "00000000" or format("%08x",1+(sum+n*7919)%(MOD-1))
end
local function Clear(s)
    s.pending,s.digest,s.filtered=nil,nil,nil
    s.keys,s.tokens,s.bins={}, {}, {}
    for i=0,15 do s.bins[i]={sum=0,count=0,items={}} end
    s.count,s.sum,s.ready,s.cursor,s.book,s.slot=0,0,false,nil,nil,nil
end
local bookPages,day,scopeIndex,scopeData,expires,orphanClaims
local loader=CreateFrame("Frame")
local function Resume()
    I.ready=false
    if not W.data then return end
    loader:SetScript("OnUpdate",function(self)
        if not W.data or I.ready then self:SetScript("OnUpdate",nil);return end
        if I.Step() then
            self:SetScript("OnUpdate",nil)
            W.ScheduleSyncCheck(0)
        end
    end)
end

local function Valid(s,key,r)
    if type(r)~="table" then return false end
    local op=s.code
    if op=="RT" then return W.ValidStat(key,r.kills,r.deaths) end
    if op=="RV" then return W.ValidMatch(r.member,r.name,r.kind,r.kills,r.deaths) end
    if op=="WOR" and r.recipient and r.recipient~="" then return false end
    if op=="WAR" then
        local parent=W.data.workOrders[r.orderID]
        if not parent or parent.recipient and parent.recipient~="" then return false end
    end
    if op=="LSR" and (type(r.expires)~="number" or r.expires<=GetServerTime()) then return false end
    if s.lastByte>I.z1Length and r.id~=key then return false end
    if op=="Y" or op=="MR" then
        if not W.RelevantSyncPeriod(r) then return false end
    end
    if op=="L" and W.GetKillDeletion(key) or op=="DR" and W.GetDeathDeletion(key) then return false end
    return W["Valid"..s.kind](r)
end

local function Serialize(s,key,r)
    if s.code=="RT" then return W.SerializeStat(key,r) end
    if s.code=="R" then return W.Serialize(r) end
    if s.code=="DDR" then return W.SerializeDeathDeletion(r) end
    return W["Serialize"..s.kind](r)
end

function I.Read(s,entry)
    if not entry or scopeData~=W.data or s.keys[entry.key]~=entry then return end
    local r=entry.record
    if s.code=="RR" then return W.CheckedRecipePage(r) end
    if W.data[s.field][entry.key]~=r then return end
    if Valid(s,entry.key,r) then return Serialize(s,entry.key,r) end
end

local function Update(s,key,r,checked)
    local old=s.keys[key]
    if s.code=="WAR" and r and r.orderID and not W.data.workOrders[r.orderID] then
        local list=orphanClaims[r.orderID] or {}
        list[key]=true;orphanClaims[r.orderID]=list
    end
    local valid
    if s.code=="RR" then
        checked=checked or W.CheckedRecipePage(r)
        valid=checked~=false and checked~=nil
    else valid=Valid(s,key,r) end
    if old and old.record==r and valid then return end
    s.digest=nil
    if old then
        local bin=s.bins[old.bin%16]
        bin.bins=nil
        bin.items[key],s.keys[key],s.tokens[old.token]=nil,nil,nil
        bin.sum,bin.count=(bin.sum-old.value)%MOD,bin.count-1
        s.sum,s.count=(s.sum-old.value)%MOD,s.count-1
    end
    if not valid then
        if r~=nil then s.filtered=true end
        return
    end
    local text=checked or Serialize(s,key,r)
    local token,value,first,second=I.Token(text)
     
     
    local group
    if s.code=="LMR" or s.code=="LSR" or s.code=="RGR" or s.code=="RAR" then group=r.team..":"..r.raid
    elseif s.code=="PSR" then group=r.event
    elseif s.code=="RR" then group=r.member..":"..r.professionID end
    local id=Fingerprint(tostring(key))%65536
    if group then id=Fingerprint(group)%256+(id%256)*256 end
    local bin=s.bins[id%16]
    bin.bins=nil
    local entry={key=key,record=r,bin=id,token=token,value=value,a=first,b=second,size=#text+1}
    s.keys[key],s.tokens[token],bin.items[key]=entry,entry,entry
    bin.sum,bin.count=(bin.sum+value)%MOD,bin.count+1
    s.sum,s.count=(s.sum+value)%MOD,s.count+1
    if s.code=="LSR" then expires=math.min(expires,r.expires)
    elseif s.code=="WOR" then expires=math.min(expires,r.createdAt+30*86400+1) end
end

local function Page(key,r,checked)
    checked=checked or W.CheckedRecipePage(r)
    if not checked or key~=r.member..":"..r.professionID then return end
    local s=I.byCode.RR
    local old=bookPages[key]
    if not old or old.revision~=r.revision then
        if old then for n=1,old.total do Update(s,key..format(":%03d",n),nil) end end
        bookPages[key]={revision=r.revision,total=r.total}
    end
    Update(s,key..format(":%03d",r.page),r,checked)
end

function W.SyncChanged(field,key,page,checked)
    local s=I.byField[field]
    if not s then return end
    W.InvalidateLegacy(s.code)
    if field=="workOrders" or field=="workClaims" then
        W.InvalidatePrivateOrders()
        if field=="workOrders" then W.InvalidateLegacy("WAR") end
    end
    if not W.data or scopeData~=W.data then return end
    local previous=s.keys[key]
    if page then Page(key,page,checked)
    else Update(s,key,W.data[field] and W.data[field][key]) end
    if field=="workOrders" and orphanClaims[key] and W.data.workOrders[key] then
        for claim in pairs(orphanClaims[key]) do Update(I.byCode.WAR,claim,W.data.workClaims[claim]) end
        orphanClaims[key]=nil
        if s.keys[key] then W.SyncEngine.Changed(I.byCode.WAR) end
    end
     
     
    if (field=="workOrders" or field=="workClaims") and previous==s.keys[key] then return end
    if W.SyncEngine then W.SyncEngine.Changed(s) end
end

local function Rebuild(s)
    Clear(s)
    W.InvalidateLegacy(s.code)
    scopeIndex=1
    Resume()
end

function I.Reset()
    W.InvalidateLootTotals()
    if W.data then W.EnsureRaidSchedules();W.EnsurePvP();W.PvP.Prune(GetServerTime()) end
    scopeData=W.data
    day,expires=floor(GetServerTime()/86400),math.huge
    bookPages,orphanClaims,scopeIndex={},{},1
    W.InvalidateLegacy()
    W.InvalidatePrivateOrders()
    for _,s in ipairs(I.ordered) do Clear(s) end
    Resume()
end

 
 
local function Step(s)
    local data=scopeData
    local records=data[s.field]
    if s.code=="RR" then
        if s.book then
            local current=(data.workRecipePending or {})[s.cursor] or (records or {})[s.cursor]
            if current==s.book and s.slot<s.book.total then
                s.slot=s.slot+1
                local r=current.pages[s.slot]
                if r then Page(s.cursor,r) end
                return
            end
            s.book=nil
        end
        if s.pending then records=data.workRecipePending end
    end
    if s.cursor and (not records or not records[s.cursor]) then s.cursor=nil end
    local key,r
    if records then key,r=next(records,s.cursor) end
    s.cursor=key
    if key then
        if s.code=="RR" then
            if s.pending or not (data.workRecipePending or {})[key] then
                if type(r)=="table" and type(r.pages)=="table" and type(r.total)=="number" and r.total<=512 then
                    s.book,s.slot=r,0
                end
            end
        else Update(s,key,r) end
    elseif s.code=="RR" and not s.pending then s.pending=true
    else s.ready=true end
end

function I.Step()
    if not W.data or scopeData~=W.data then return end
    local stamp=GetServerTime()
    if floor(stamp/86400)~=day then
        day=floor(stamp/86400)
        W.PvP.Prune(stamp)
        Rebuild(I.byCode.PER);Rebuild(I.byCode.PSR)
        Rebuild(I.byCode.Y);Rebuild(I.byCode.MR)
    end
    if stamp>=expires then
        expires=math.huge
        orphanClaims={}
        Rebuild(I.byCode.LSR);Rebuild(I.byCode.WOR);Rebuild(I.byCode.WAR)
        W.InvalidatePrivateOrders()
    end
    if I.ready then return true end
    local start=debugprofilestop and debugprofilestop()
    local pages=0
    for i=1,96 do
        local s=I.ordered[scopeIndex]
        if not s then I.ready=true;return true end
        if s.ready then scopeIndex=scopeIndex+1
        else
            if s.book then pages=pages+1 end
            Step(s)
        end
        if start and (pages>0 or i%4==0) and debugprofilestop()-start>=.9 then return end
        if not start and pages>=2 then return end
    end
end

 
 
function W.SyncCount(field)
    local s=I.byField[field]
    if W.receivingSync and s and s.ready and not s.filtered and scopeData==W.data
        and floor(GetServerTime()/86400)==day and GetServerTime()<expires then return s.count end
    return nil
end

local function Recent(a,b)
    if a.timestamp~=b.timestamp then return a.timestamp>b.timestamp end
    if a.member~=b.member then return a.member<b.member end
    return a.sequence>b.sequence
end
local function Deleted(a,b)
    if a.removedAt~=b.removedAt then return a.removedAt>b.removedAt end
    if a.member~=b.member then return a.member<b.member end
    return a.sequence>b.sequence
end
local legacySort={L=Recent,DR=Recent,KR=Deleted,DDR=Deleted,
    CR=function(a,b) return a.id<b.id end,
    Y=function(a,b)
        if a.period~=b.period then return a.period<b.period end
        if a.start~=b.start then return a.start<b.start end
        return a.member<b.member
    end}
local legacyBase={"R","RT","RV"}
 
 
function I.LegacyDigest(code)
    if not W.data or scopeData~=W.data then return end
    local count,a,b=0,1,0
    for _,key in ipairs(code=="R" and legacyBase or {code}) do
        local s=I.byCode[key]
        if not s or not s.ready then return end
        local keys={}
        for name in pairs(s.keys) do keys[#keys+1]=name end
        local compare=legacySort[key]
        if compare then
            table.sort(keys,function(x,y) return compare(s.keys[x].record,s.keys[y].record) end)
        else table.sort(keys) end
        for _,name in ipairs(keys) do
            local entry=s.keys[name]
            b=(b+a*entry.size+entry.b)%65521
            a=(a+entry.a)%65521
        end
        count=count+#keys
    end
    return format("%d-%d-%d",count,a,b)
end

function I.Hash(s)
    if not s.ready then return "--------" end
    if not s.digest then s.digest=Hex(s.sum,s.count) end
    return s.digest
end
function I.Manifest()
    local values={}
    for i,s in ipairs(I.ordered) do
        values[i]=s.code=="RR" and W.RecipeSyncPending() and "--------" or I.Hash(s)
    end
    return table.concat(values)
end
local function Split(node,depth)
    local bins={}
    local divisor=16^depth
    for key,entry in pairs(node.items) do
        local id=floor(entry.bin/divisor)%16
        local bin=bins[id]
        if not bin then bin={sum=0,count=0,items={}};bins[id]=bin end
        bin.sum,bin.count=(bin.sum+entry.value)%MOD,bin.count+1
        bin.items[key]=entry
    end
    node.bins=bins
end

function I.Node(s,path)
    local node=s
    for pos=1,#path do
        if not node.bins then Split(node,pos-1) end
        node=node.bins[tonumber(path:sub(pos,pos),16)]
        if not node then return end
    end
    return node
end

function I.Buckets(s,path)
    path=path or ""
    local node=I.Node(s,path)
    if not node then return string.rep("0",128) end
    if not node.bins then Split(node,#path) end
    local values={}
    for i=0,15 do
        local bin=node.bins[i]
        values[i+1]=bin and Hex(bin.sum,bin.count) or "00000000"
    end
    return table.concat(values)
end
