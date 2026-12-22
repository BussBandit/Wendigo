local _,W=...
local T,I=W.SyncTransport,W.SyncIndex
local E={}
W.SyncEngine=E
local state,dirty,awardRefresh
local NONE,UNKNOWN="00000000","--------"
local emptyExtension={[I.z1Length]=string.rep(NONE,#I.ordered-I.z1Length/8),
    [I.z2Length]=string.rep(NONE,#I.ordered-I.z2Length/8)}
local function Now() return GetTime() end

 
 
local lastCombatRefresh=-1
function W.SyncRefresh(area,live)
    if live and area=="combat" and Now()-lastCombatRefresh>=.3 then
        lastCombatRefresh=Now()
        W.RefreshUI()
        return
    end
    if area=="awards" and not live and W.LootHistoryPending() then
         
         
        if not awardRefresh then
            local batch={}
            awardRefresh=batch
            C_Timer.After(1.25,function()
                if awardRefresh~=batch then return end
                awardRefresh=nil
                W.SyncRefresh("awards",true)
            end)
        end
        return
    end
    if area=="awards" or area=="loot" then awardRefresh=nil end
    if dirty then dirty[area]=true;return end
    local batch={[area]=true}
    dirty=batch
    C_Timer.After(.3,function()
        if dirty~=batch then return end
        dirty=nil
        if batch.blacklist then W.Scan();W.RefreshLFG() end
        if batch.suggestions then W.RefreshSuggestions() end
        if (batch.pvp or batch.pvpEvents) and W.RefreshPvP then
            W.RefreshPvP(batch.pvp and (batch.pvpEvents and "all" or "profiles") or "events")
        end
        if batch.blacklist or batch.combat or batch.suggestions then W.RefreshUI() end
        if batch.loot or batch.awards then W.RefreshLootUI()
        elseif batch.schedules or batch.raidReplies then W.RefreshLootUI("schedules") end
        if batch.loot or batch.awards then W.RefreshLootOptions(true)
        elseif (batch.schedules or batch.raidReplies) and W.RefreshRaidSchedules then W.RefreshRaidSchedules() end
        if batch.loot then W.RefreshMainWindow() end
        if batch.recipes or batch.orders then W.RefreshWorkOrdersUI() end
        if batch.recipes then W.RefreshRecipeSyncOptions(true);W.RefreshOnboarding() end
        if batch.loot or batch.awards or batch.orders or batch.recipes then W.RefreshGuildDashboard()
        elseif (batch.pvpEvents or batch.schedules) and W.RefreshHomeAgenda then
            W.RefreshHomeAgenda(nil,batch.schedules and (batch.pvpEvents and "all" or "raids") or "pvp")
        end
    end)
end

function E.Reset()
    dirty,awardRefresh,lastCombatRefresh=nil,nil,-1
    state={peers={},older={},need={},send={},missing={},requests={},blocked={},stalled={},announce={},
        verified={},nextCheck=0,nextLegacy=math.huge,nextStatus=0,nextVersion=0,cleanAt=0,
        lastManual=-100,lastFocus=-100,lastLegacy=-100,repairs=0,misses=0}
    I.Reset()
    local pending=W.data and W.data.syncPending
    local mine=type(pending)=="table" and pending[W.player]
    if type(mine)=="table" then
        state.recover=mine
        for _ in pairs(mine) do state.pendingCount=(state.pendingCount or 0)+1 end
    end
end
 
 
local ledgerLimits={LER="MAX_LOOT_EVENTS",LCR="MAX_LOOT_CONFIGS"}
function E.ExpectLoot(code,total)
    local limit=ledgerLimits[code]
    if not limit or not W.data or total<1 or total>W[limit] then return end
    local s=I.byCode[code]
    if s.ready and total<=s.count then return end
    local expected=W.data.syncLootExpected
    if type(expected)~="table" then expected={};W.data.syncLootExpected=expected end
    if type(expected[code])~="number" or total>expected[code] then expected[code]=total end
    state.nextStatus,state.verified[code],state.matched=0,nil,nil
end
local function MissingLoot(code)
    local expected=W.data and W.data.syncLootExpected
    if type(expected)~="table" then return false end
    local n=expected[code]
    local s=I.byCode[code]
    if type(n)=="number" and n>=1 and n<=W[ledgerLimits[code]] and (not s.ready or s.count<n) then return true end
    expected[code]=nil
    if not next(expected) then W.data.syncLootExpected=nil end
    return false
end
function W.SyncFull(field)
    local s=I.byField[field]
    if state and s and W.receivingSync then
        state.blocked[s.code]=s.label
        state.need[s.code],state.verified[s.code],state.matched=nil,nil,nil
    end
    return false
end
function W.ScheduleSyncCheck(delay)
    if not state then return false end
    state.nextCheck=math.min(state.nextCheck,Now()+(delay or 0))
    return true
end

function E.Peer(sender)
    local stamp=state and state.peers[sender]
    return stamp and W.roster[sender] and Now()-stamp<600
end
function E.CanDelta()
    return state and next(state.peers)~=nil and not next(state.older)
end
function E.LegacyRetry(delay,manual)
    state.nextLegacy=math.min(state.nextLegacy,Now()+(delay or 16))
    state.forceLegacy=manual or state.forceLegacy
end
function E.LegacyActive(sender) return state.older[sender] and not E.Peer(sender) and W.roster[sender] end
function E.LegacyPeer(sender,op)
    if E.Peer(sender) then
        if op=="H" and not state.forceLegacy then state.nextLegacy,state.lastLegacy=math.huge,Now() end
        return
    end
    if not state.older[sender] and Now()-state.lastLegacy>=15 then state.nextLegacy=math.min(state.nextLegacy,Now()+E.LegacyDelay(sender)) end
    state.older[sender]=Now()
end
local function PrunePeers(now)
    for _,peers in ipairs({state.peers,state.older}) do
        for name,stamp in pairs(peers) do
            if now-stamp>420 or not W.roster[name] or W.roster[name].offline then peers[name]=nil end
        end
    end
    if state.matchedPeer and not state.peers[state.matchedPeer] then
        state.matchedPeer,state.matched,state.verified,state.nextStatus=nil,nil,{},0
        if next(state.peers) then W.ScheduleSyncCheck(1+math.random()*2) end
    end
end
function E.RosterChanged(old)
    if not state or not old then return end
    PrunePeers(Now())
    for who,entry in pairs(W.roster) do
        if who~=W.player and not entry.offline and (not old[who] or old[who].offline) then
            W.ScheduleSyncCheck(2+math.random()*2)
            break
        end
    end
end
function E.FocusLoot()
    if Now()-state.lastFocus<10 then return end
    state.lastFocus=Now()
    if not state.lastVerified or Now()-state.lastVerified>15 then W.ScheduleSyncCheck(.25) end
end

 
 
 
local function Spread(sender)
    for member in pairs(state.peers) do
        if member~=sender and member<W.player then return .65+math.random()*1.15 end
    end
    return .1
end
E.PartDelay=Spread
function E.LegacyDelay(sender)
     
     
    local ahead=0
    for member in pairs(state.peers) do
        if member~=sender and member<W.player then
            ahead=ahead+1
            if ahead==4 then return 6+math.random()*2 end
        end
    end
    return 1+ahead*1.25+math.random()*.2
end
local function Send(body,key,lane,done,allowed,delay)
    return T.Enqueue({message="4|"..body,lane=lane or "check",key=key,done=done,allowed=allowed,delay=delay})
end
local function Manifest(op)
    local snapshot=I.Manifest()
     
    if op=="ZA" and state.lastAnswer==snapshot and Now()-state.lastAnswerAt<.5 then return end
     
     
    if I.byCode.PVR.count>0 or I.byCode.PER.count>0 or I.byCode.PSR.count>0 then
        Send(op.."|3|"..snapshot,op.."3")
    end
    if I.byCode.RGR.count>0 or I.byCode.RAR.count>0 then
        Send(op.."|2|"..snapshot:sub(1,I.z2Length),op.."2")
    end
    return Send(op.."|1|"..snapshot:sub(1,I.z1Length),op,"check",function(ok)
        if not ok then return end
        if op=="ZQ" then
            state.checkAt=Now()
            if not next(state.peers) then state.discovery=Now()+4 end
        end
        state.sentSummary=snapshot
    end)
end

function E.Changed(s)
    if not state then return end
    state.verified[s.code],state.stalled[s.code]=nil,nil
    state.matched,state.awaitingExtension=nil,nil
    state.nextStatus=0
    if not W.receivingSync then
        W.ScheduleSyncCheck(22)
        state.localCheck=Now()+3
    end
end
function E.RemoteChange(sender)
    if state and E.Peer(sender) then state.confirm=Now()+2+Spread(sender) end
end
function E.Progress(sender,mode)
    if not state or not state.peers[sender] then return end
    state.peers[sender]=Now()
    local need=state.need[mode]
    if need and need.source==sender then need.untilAt=Now()+15 end
    if mode=="R" then
        if state.need.RT then state.need.RT.untilAt=Now()+15 end
        if state.need.RV then state.need.RV.untilAt=Now()+15 end
    end
end
function E.Repaired(sender,mode,text,changed)
    local code=mode
    if mode=="R" then
        if text:sub(1,7)=="@stats|" then code="RT" elseif text:sub(1,7)=="@match|" then code="RV" end
    end
    local need=state.need[code]
    if need then need.untilAt=Now()+15 end
    if changed then state.repairs=state.repairs+1 end
    if changed or need then state.confirm=Now()+2+Spread(sender) end
end

 
 
function W.SyncAdvertise(code,text)
    local s=I.byCode[code]
    if not state or not s then return end
    local token=I.Token(text)
    if s.tokens[token] then
        state.announce[code]=state.announce[code] or {}
        state.announce[code][token]=true
        state.adDue=state.adDue or Now()+1.5
    end
    W.ScheduleSyncCheck(5)
end
 
 
local function Permit(s,entry)
    local r=entry.record
    local code=s.code
    if code=="RR" then return r.member==W.player and W.RecipeSharingAllowed() end
    if s.lastByte>I.z1Length and W.data[s.field][r.id]~=r then return false end
    if s.lastByte>I.z2Length then return W.PvP.CanParticipate() and (r.member or r.owner)==W.player end
    if code=="RAR" then return r.member==W.player and W.CanRaidRespond(r.schedule,r.start,r.member) end
    if r.actor then
        local me=W.roster[W.player]
        if not me or r.actor~=W.player or r.rank and r.rank~=me.rank then return false end
        if code=="R" or code=="JRR" then return W.CanEdit(r.actor) end
        if code=="KR" or code=="DDR" or code=="C" then return W.CanManageDashboard(W.player) end
        if code=="CR" then return W.CanCorrectStats(W.player) end
        if code=="LCR" then return W.LootAdmin(r.actor) or r.kind=="layout" and W.CanConfigureLootTeam(r.key,r.actor) end
        if code=="LMR" or code=="LSR" or code=="LPR" or code=="RGR" then return W.CanEditLootRoster(r.team,r.raid,r.actor) end
        if code=="LER" then return W.CanManageLootGroup(r.team,r.raid,r.actor) end
    end
    if code=="RT" then return entry.key==W.player end
    return (r.owner or r.member)==W.player
end

function E.Remember(code,text)
    local s=I.byCode[code]
    if not s or not state or not W.data or not W.player then return end
    local token=I.Token(text)
    local entry=s.tokens[token]
    if not entry then return end
    if type(W.data.syncPending)~="table" then W.data.syncPending={} end
    local queue=W.data.syncPending[W.player]
    if type(queue)~="table" then queue={} end
    W.data.syncPending[W.player]=queue
    local id=code.."|"..entry.key
    if queue[id] or (state.pendingCount or 0)<512 then
        if not queue[id] then state.pendingCount=(state.pendingCount or 0)+1 end
        queue[id]=token
    end
    return function() return Permit(s,entry) end
end

local function Recover()
    local queue=state.recover
    state.recover=nil
    for id,token in pairs(queue) do
        local code,key
        if type(id)=="string" then code,key=id:match("^(%u+)|(.*)$") end
        local s=I.byCode[code]
        local entry=s and s.keys[key]
        if entry and entry.token==token and Permit(s,entry) then
            state.announce[code]=state.announce[code] or {}
            state.announce[code][token]=true
            state.adDue=Now()+1.5
        else
            queue[id]=nil
            state.pendingCount=state.pendingCount-1
        end
    end
end
local function Acknowledge(width)
    if type(W.data.syncPending)=="table" and W.data.syncPending[W.player] then
        if width then
            local pending=W.data.syncPending[W.player]
            for key in pairs(pending) do
                local code=type(key)=="string" and key:match("^(%u+)|")
                if I.byCode[code] and I.byCode[code].lastByte<=width then
                    pending[key]=nil
                    state.pendingCount=state.pendingCount-1
                end
            end
            if next(pending) then return end
        end
        W.data.syncPending[W.player]=nil
        if not next(W.data.syncPending) then W.data.syncPending=nil end
    end
    state.pendingCount,state.recover=0,nil
end
local function Advertise()
    local list={}
    for code,tokens in pairs(state.announce) do
        for token in pairs(tokens) do
            if I.byCode[code].tokens[token] then list[#list+1]=code..token end
        end
    end
    state.adDue,state.announce=nil,{}
    if #list==0 then return end
    if #list>14 then W.ScheduleSyncCheck(1);return end
    Send("ZV|"..table.concat(list,","))
end

 
 
local function Supply(s,token)
    local key="row:"..s.code..token
    if T.Has(key) or T.Has("full:"..s.code) then return end
    local entry=s.tokens[token]
    if not entry then return end
    local messages,index
    T.Enqueue({lane=s.lane=="archive" and "normal" or "current",key=key,
        produce=function(job)
            if not messages then
                local text=I.Read(s,entry)
                if not text then return end
                messages=W.SyncPackets(s.wire,"z"..W.SyncPacketID(),text)
                index=0
            end
            index=index+1
            job.last=index==#messages
            return messages[index]
        end})
end

local function Inventory(s,path,items)
    local key="inventory:"..s.code..":"..path
    local cursor
    T.Enqueue({lane="check",key=key,produce=function(job)
        local list={}
        if cursor and not items[cursor] then cursor=nil end
        for i=1,18 do
            local entry
            cursor,entry=next(items,cursor)
            if not cursor then job.last=true;break end
            list[#list+1]=entry.token
        end
        if #list>0 then return "4|ZI|"..s.code.."|"..table.concat(list) end
    end})
end

local function Compare(s,path)
    path=path or ""
    local node=I.Node(s,path)
    if not node or node.count==0 then return end
    if node.count<=(path=="" and 18 or 36) or #path==4 then
        Inventory(s,path,node.items or s.keys)
    else
        local scope=s.code..(path~="" and "|"..path or "")
        Send("ZB|"..scope.."|"..I.Buckets(s,path),"bins:"..scope)
    end
end

local function PriorityRows(s,requester)
    if s.code~="LMR" and s.code~="LCR" and s.code~="WOR" then return end
    local rows,leads={},{}
    for _,entry in pairs(s.keys) do
        local r=entry.record
        local group=s.code=="LMR" and r.team..":"..r.raid
        if group and leads[group]==nil then leads[group]=W.IsLootGroupLeader(r.team,r.raid,requester) end
        if s.code=="LCR" or group and leads[group]
            or s.code=="WOR" and r.status=="open" and r.expiresAt>GetServerTime() then
            rows[#rows+1]=entry
        end
    end
    if s.code=="LCR" then table.sort(rows,function(a,b) return a.record.revision<b.record.revision end) end
    return rows
end

 
local function SupplyAll(s,requester)
    local key="full:"..s.code
    if not s.ready or s.count==0 or T.Has(key) or s.code=="RR" and W.RecipeSyncPending() then return end
    local digest,count=I.Hash(s),s.count
    local cursor,packets,index,priority
    local seen={}
    local first=true
    local function NextEntry()
        if priority and #priority>0 then return table.remove(priority) end
        if cursor and not s.keys[cursor] then cursor=nil end
        local entry
        repeat
            cursor,entry=next(s.keys,cursor)
        until not cursor or not seen[cursor]
        return entry
    end
    T.Enqueue({lane=s.lane,key=key,rotate=true,done=function(ok)
        if ok then state.send[s.code]=Now() end
    end,produce=function(job)
        if first then
            first=false
            priority=PriorityRows(s,requester)
            return table.concat({"4","ZS",s.code,digest,count},"|")
        end
        while not packets do
            local entry=NextEntry()
            if not entry then
                job.last=true
                return "4|ZE|"..s.code.."|"..digest
            end
            seen[entry.key]=true
            local text=I.Read(s,entry)
            if text then packets=W.SyncPackets(s.wire,"z"..W.SyncPacketID(),text);index=1 end
        end
        local message=packets[index]
        if index==#packets then packets=nil else index=index+1 end
        return message
    end})
end

local function NeedToken(sender,s,token)
    if not s or not s.ready or s.tokens[token] or state.blocked[s.code] then return end
    local key=s.code..token
    if state.missing[key] then return end
    local preferred=state.need[s.code]
    if preferred and preferred.source==sender and preferred.full then return end
    local delay=Spread(sender)
    if W.SyncPartsPending(sender,s.wire) then delay=4 end
    state.missing[key]={s=s,token=token,source=sender,due=Now()+delay}
end
local function SendRequests(now)
    local queue={}
    for key,r in pairs(state.missing) do
        local need=state.need[r.s.code]
        if r.s.tokens[r.token] or state.blocked[r.s.code] or need and need.source==r.source and need.full then state.missing[key]=nil
        elseif now>=r.due then
            state.missing[key]=nil
            local id=r.source.."|"..r.s.code
            queue[id]=queue[id] or {}
            local list=queue[id]
            list[#list+1]=r.token
            if #list>=10 then Send("ZN|"..id.."|"..table.concat(list));queue[id]=nil end
            state.confirm=now+7
        end
    end
    for id,list in pairs(queue) do Send("ZN|"..id.."|"..table.concat(list)) end
    for sender,request in pairs(state.requests) do
        if request.due<=now then
            local parts={}
            for _,s in ipairs(I.ordered) do
                local need=state.need[s.code]
                if need and need.source==sender and not need.asked and I.Hash(s)~=need.hash then
                    need.asked,need.full=true,s.count==0
                    parts[#parts+1]=s.code..(need.full and "*" or "?")
                end
            end
            if #parts>0 then Send("ZG|"..sender.."|"..table.concat(parts,",")) end
            state.requests[sender]=nil
        end
    end
end

local function Stalled(s,need,now)
    if not s.ready or need.initial~=I.Hash(s) then return end
    local old=state.stalled[s.code]
    local retries=old and old.hash==need.hash and old.retries+1 or 1
     
     
    local delay=retries<2 and 0 or math.min(120,8*2^math.min(4,retries-2))
    state.stalled[s.code]={hash=need.hash,source=need.source,retries=retries,untilAt=now+delay}
end

local function ReceiveSummary(op,sender,summary)
    local now=Now()
    local own=I.Manifest()
    local width=#summary
    local base=width==I.z1Length
     
     
    local suffix=emptyExtension[width]
    local partial=suffix and own:sub(width+1)~=suffix
    if suffix and not partial then summary=summary..suffix end
    if op=="ZQ" then
        if base and W.PrivatePeerHello then W.PrivatePeerHello(sender) end
        if base and not state.reply then state.reply,state.replyTo=now+.25,sender end
    elseif own==summary then
        state.lastAnswer,state.lastAnswerAt=own,now
        state.reply=nil
         
         
        if base then T.Cancel("ZA") end
        if width<=I.z2Length then T.Cancel("ZA2") end
        T.Cancel("ZA3")
    end
    local match=I.ready and not W.RecipeSyncPending() and own==summary and not MissingLoot("LER") and not MissingLoot("LCR")
    for i,s in ipairs(I.ordered) do
        local hash=summary:sub(i*8-7,i*8)
        if hash~="" and hash~=UNKNOWN and s.ready and not (s.code=="RR" and W.RecipeSyncPending()) then
            local need=state.need[s.code]
            local stalled=state.stalled[s.code]
            if I.Hash(s)==hash then
                if not ledgerLimits[s.code] or not MissingLoot(s.code) then state.verified[s.code]=GetServerTime() end
                state.blocked[s.code]=nil
                if not stalled or stalled.hash==hash then state.stalled[s.code]=nil end
                if need and (need.hash==hash or need.source==sender) then state.need[s.code]=nil end
            elseif hash~=NONE and not state.blocked[s.code] and (not need or need.untilAt<=now) and not T.Has("full:"..s.code)
                and (not state.send[s.code] or now-state.send[s.code]>2)
                and (not stalled or stalled.hash~=hash or now>=stalled.untilAt or stalled.source~=sender) then
                state.need[s.code]={source=sender,hash=hash,initial=I.Hash(s),untilAt=now+10}
                state.requests[sender]=state.requests[sender] or {due=now+Spread(sender)}
            end
        end
    end
    if match and not next(state.need) then
        state.lastVerified,state.matched,state.matchedPeer=now,true,sender
        state.awaitingExtension=nil
        Acknowledge()
        state.verifiedAt=GetServerTime()
        state.periodic=now+50+math.random()*20
        state.misses=0
        state.confirm=nil
        if state.localCheck and now>=state.localCheck then
            state.nextCheck=math.huge
            state.localCheck=nil
        end
        if T.pending==0 then T.error=nil end
    elseif partial and own:sub(1,width)==summary then
        if op=="ZA" then T.Cancel(base and "ZA" or "ZA2") end
        if I.ready and not next(state.need) and not state.matched then
            state.awaitingExtension=own:sub(I.z2Length+1)~=emptyExtension[I.z2Length] and "PvP" or "Raid schedules"
            if not W.RecipeSyncPending() and not MissingLoot("LER") and not MissingLoot("LCR") then Acknowledge(width) end
        end
    elseif not match then
        state.matched,state.awaitingExtension=nil,nil
        if own~=summary and not next(state.need) and not next(state.send) and not next(state.blocked) and not next(state.stalled) then
            state.confirm=state.confirm or now+5+Spread(sender)
        end
    end
    state.nextStatus=0
end

local function Tokens(text)
    return text and #text>0 and #text%12==0 and text:match("^%x+$")
end
local function Known(sender)
    state.peers[sender]=Now()
    state.older[sender]=nil
    state.discovery=nil
    W.MarkSync()
end
function E.Receive(op,f,sender)
    if not state then return end
    if (op=="ZQ" or op=="ZA") and #f==4 and f[4]:match("^[%x%-]+$")
        and (f[3]=="1" and #f[4]==I.z1Length or f[3]=="2" and #f[4]==I.z2Length or f[3]=="3" and #f[4]==8*#I.ordered) then
        for i=1,#f[4],8 do
            local part=f[4]:sub(i,i+7)
            if part~=UNKNOWN and not part:match("^%x+$") then return end
        end
        Known(sender)
        ReceiveSummary(op,sender,f[4])
    elseif op=="ZP" and #f==6 and E.Peer(sender) then
        W.ResendSyncParts(f)
    elseif op=="ZV" and #f==3 then
        for part in f[3]:gmatch("[^,]+") do
            local s,token=I.byCode[part:sub(1,-13)],part:sub(-12)
            if s and Tokens(token) then Known(sender);NeedToken(sender,s,token) end
        end
    elseif op=="ZX" and #f>=5 and W.ReceiveRecipeDelta then
        if W.ReceiveRecipeDelta(sender,f) then Known(sender);E.RemoteChange(sender) end
    elseif op=="ZG" and #f==4 and W.roster[f[3]] then
        Known(sender)
        for code,how in f[4]:gmatch("(%u+)([%?%*])") do
            local s=I.byCode[code]
            if s and s.ready then
                local need=state.need[code]
                if need and need.source==f[3] and (how=="*" or s.count>0) then
                    need.asked=true
                    if how=="*" then need.full=true end
                end
                if f[3]==W.player and s.count>0 then
                    if how=="*" then SupplyAll(s,sender) else Compare(s) end
                end
            end
        end
    elseif op=="ZB" and (#f==4 or #f==5) and #f[#f]==128 and f[#f]:match("^%x+$") then
        local s,path,other=I.byCode[f[3]],#f==5 and f[4] or "",f[#f]
        if not s or not s.ready or #path>3 or path:find("[^%da-f]") or state.blocked[s.code] then return end
        Known(sender)
        if T.Has("full:"..s.code) then return end
        local own,want=I.Buckets(s,path),{}
        for i=0,15 do
            local hash=other:sub(i*8+1,i*8+8)
            if hash~=NONE and hash~=own:sub(i*8+1,i*8+8) then want[#want+1]=string.format("%x",i) end
        end
        if #want>0 then
            local body="ZJ|"..sender.."|"..s.code.."|"..(path~="" and path.."|" or "")..table.concat(want)
            Send(body,body,nil,nil,nil,Spread(sender))
        end
    elseif op=="ZJ" and (#f==5 or #f==6) and #f[#f]<=16 and f[#f]:match("^[%da-f]+$") then
        local s,path=I.byCode[f[4]],#f==6 and f[5] or ""
        if not s or not s.ready or #path>3 or path:find("[^%da-f]") then return end
        if f[3]==W.player then
            for bin in f[#f]:gmatch(".") do Compare(s,path..bin) end
        else
            T.Cancel(table.concat(f,"|",2))
        end
    elseif op=="ZI" and #f==4 and Tokens(f[4]) then
        local s=I.byCode[f[3]]
        if not s or not s.ready then return end
        Known(sender)
        for i=1,#f[4],12 do NeedToken(sender,s,f[4]:sub(i,i+11)) end
    elseif op=="ZN" and #f==5 and W.roster[f[3]] and Tokens(f[5]) then
        local s=I.byCode[f[4]]
        if not s or not s.ready then return end
        for i=1,#f[5],12 do
            local token=f[5]:sub(i,i+11)
            state.missing[s.code..token]=nil
            if f[3]==W.player then Supply(s,token) end
        end
    elseif (op=="ZS" or op=="ZE") and (op=="ZS" and #f==5 or op=="ZE" and #f==4)
        and #f[4]==8 and f[4]:match("^%x+$") then
        local s=I.byCode[f[3]]
        if not s then return end
        local count=tonumber(f[5])
        if op=="ZS" and (not count or count<1 or count>50000 or count%1~=0) then return end
        Known(sender)
        if op=="ZS" then
            E.ExpectLoot(s.code,count)
            if I.Hash(s)~=f[4] and not state.blocked[s.code] then
                state.need[s.code]={source=sender,hash=f[4],initial=I.Hash(s),total=count,asked=true,full=true,untilAt=Now()+15}
            end
        else
            local need=state.need[s.code]
            if need and need.source==sender then
                if I.Hash(s)~=need.hash then Stalled(s,need,Now()) end
                state.need[s.code]=nil
                state.confirm=Now()+.4+Spread(sender)
            elseif I.Hash(s)~=f[4] then state.confirm=Now()+.6+Spread(sender) end
        end
    end
end

local function Check(now)
    state.nextCheck=math.huge
    state.periodic=now+50+math.random()*20
    if now>=state.nextVersion then
        W.SyncVersionCheck()
        state.nextVersion=now+300
    end
    Manifest("ZQ")
    if next(state.older) and (state.forceLegacy or now-state.lastLegacy>90) then
        state.nextLegacy=math.min(state.nextLegacy,now+E.LegacyDelay(next(state.older)))
    end
    if W.PollPrivateOrders then W.PollPrivateOrders(false,state.checkPrivate) end
    state.checkPrivate=nil
end

function E.Tick(now)
    if not state then E.Reset() end
    local ready=I.ready
    I.Step()
    if not ready and I.ready then W.ScheduleSyncCheck(0) end
    if state.recover and I.ready then Recover() end
    if now>=state.cleanAt then
        state.cleanAt=now+15
        for code,stamp in pairs(state.send) do if now-stamp>2 then state.send[code]=nil end end
        PrunePeers(now)
    end
    if state.adDue and now>=state.adDue then Advertise() end
    if next(state.requests) or next(state.missing) then SendRequests(now) end
    for code,need in pairs(state.need) do
        local s=I.byCode[code]
        if I.Hash(s)==need.hash or now>=need.untilAt then
            if I.Hash(s)~=need.hash then Stalled(s,need,now) end
            state.need[code]=nil
            state.confirm=state.confirm or now+.4+Spread(need.source)
        end
    end
    if state.reply and state.reply<=now then
         
        local delay=state.replyTo and Spread(state.replyTo) or 0
        state.replyTo=nil
        if delay>.25 then state.reply=now+delay-.25
        else state.reply=nil;Manifest("ZA") end
    end
    if state.confirm and now>=state.confirm then
        state.confirm=nil
        if not next(state.need) then
            local sending=false
            for _,s in ipairs(I.ordered) do if T.Has("full:"..s.code) then sending=true;break end end
            if not sending then W.ScheduleSyncCheck(0) end
        end
    end
    if state.discovery and now>=state.discovery then
        state.discovery=nil
        if not next(state.peers) then
            if state.misses==0 or state.manual then state.nextLegacy=now end
            state.misses=state.misses+1
            if state.misses<3 then W.ScheduleSyncCheck(state.misses==1 and 14 or 40) end
        end
    end
    if now>=state.nextCheck or state.periodic and now>=state.periodic and not next(state.need) then Check(now) end
    if now>=state.nextLegacy then
        state.nextLegacy,state.lastLegacy=math.huge,now
        local manual=state.forceLegacy
        state.forceLegacy=nil
        W.LegacyPoll(manual)
    end
    if state.manual and (now-state.lastManual>30 or state.matched and T.pending==0) then state.manual=nil end
end

function W.ManualSyncPending()
    return state and (state.manual or Now()-state.lastManual<8)
end
function W.SyncAll(includeRecipes)
    if not W.data or not W.roster[W.player] then
        W.RequestRoster()
        return false,"Waiting for your guild roster."
    end
    local now=Now()
    if W.ManualSyncPending() then return true,"A guild check is already in progress." end
    state.manual,state.lastManual,state.checkPrivate=true,now,true
    state.forceLegacy=next(state.older)~=nil
    state.matched,state.nextVersion,state.nextStatus=nil,0,0
    state.verified,state.repairs,state.blocked,state.stalled={},0,{},{}
    W.PvP.Sample()
    if W.ModuleEnabled("work_orders") then
        W.ScanWorkKnowledge(true)
        if includeRecipes==true and not W.AutomaticRecipeSyncEnabled() then
            WendigoGamingDB.recipeSharingEnabled=true
            W.PublishWorkKnowledge(false,nil,true)
        else W.PublishWorkKnowledge() end
    end
    I.Reset()
    state.misses=0
    W.ScheduleSyncCheck(0)
    W.RequestRoster()
    if type(GetGuildRosterMOTD)=="function" then
        local ok,value=pcall(GetGuildRosterMOTD)
        if ok and W.IsPublic(value) and type(value)=="string" then W.RefreshGuildDashboard(value) end
    end
    E.StatusTick(now)
    return true,"Checking all shared records."
end

function W.GuildSyncStatus()
    if not W.data then return "Not in a guild","waiting" end
    if not state or not W.roster[W.player] then return "Waiting for guild roster","waiting" end
    if T.paused then return "Sync paused by WoW","paused" end
    if T.throttled then return "Syncing at reduced speed","busy" end
    local _,full=next(state.blocked)
    if full then return "Sync incomplete - "..full.." storage full","error" end
    if T.error then return "Sync issue · retrying","error" end
    if not I.ready then return "Checking shared records","busy" end
    if next(state.need) then
        for _,s in ipairs(I.ordered) do
            local need=state.need[s.code]
            if need and need.total and s.count<need.total then
                return "Syncing "..s.label.." · "..s.count.."/"..need.total,"busy"
            end
        end
        return "Syncing changes","busy"
    end
    if next(state.missing) or T.pending>0 or W.RecipeSyncPending() then return "Syncing changes","busy" end
    if W.PrivateOrdersPending and W.PrivateOrdersPending() then return "Waiting for private order sync","waiting" end
    if not next(state.peers) then
        if next(state.older) then return "Legacy sync · unverified","waiting" end
        return "Waiting for an online peer","waiting"
    end
    if W.data.workRecipePending and next(W.data.workRecipePending) then return "Waiting for recipe pages","waiting" end
    if MissingLoot("LER") or MissingLoot("LCR") then return "Waiting for missing loot records","waiting" end
    if state.awaitingExtension and not state.matched then return state.awaitingExtension.." · Waiting for a compatible peer","waiting" end
    if not state.matched then return "Checking shared records","busy" end
    return "Up to date · "..W.DisplayDate("%H:%M %d/%m/%y",state.verifiedAt),"ok"
end

function W.GuildSyncSummary(status)
    if not W.data then return "Join a guild to sync shared records." end
    if not state or not W.roster[W.player] then return "Sync starts when the roster loads." end
    if status=="paused" then return "Sync resumes when WoW allows addon messages." end
    if status=="error" then return "Hover for details about the affected records." end
    if status=="waiting" and state.awaitingExtension and not state.matched then
        local feature=state.awaitingExtension=="PvP" and "PvP" or "raid schedules"
        return "Waiting for a guildmate who can sync "..feature.."."
    end
    local count=0
    for _ in pairs(state.peers) do count=count+1 end
    if count==0 then return "Waiting for another guild member running Wendigo." end
    local detail=count==1 and "1 addon peer" or count.." addon peers"
    return detail.."   ·   "..T.pending.." queued   ·   "..state.repairs.." repaired"
end
function W.GuildSyncDetails()
    local lines={W.GuildSyncStatus()}
    lines[2]=nil
    if not state or not W.data then return lines[1] end
    if state.matched and state.peers[state.matchedPeer] then lines[#lines+1]="Shared records match an online guild member." end
    if state.awaitingExtension and not state.matched then
        lines[#lines+1]="Waiting for a guild member with "..state.awaitingExtension.." support to confirm the sync."
    end
    local byLabel,labels={},{}
    for _,s in ipairs(I.ordered) do
        if not byLabel[s.label] then byLabel[s.label]="Verified";labels[#labels+1]=s.label end
        if not state.verified[s.code] or state.need[s.code] or s.code=="RR" and W.data.workRecipePending and next(W.data.workRecipePending) then
            byLabel[s.label]="Pending"
        end
    end
    for _,label in ipairs(labels) do lines[#lines+1]=label.." · "..byLabel[label] end
    if W.LootHistoryPending() then lines[#lines+1]="Loot totals marked * or ... are incomplete." end
    if W.PrivateOrdersPending and W.PrivateOrdersPending() then lines[#lines+1]="Private orders · Waiting for the other player" end
    lines[#lines+1]="Queued · "..T.pending.."    Retries · "..T.stats.retries.."    Repaired · "..state.repairs
    lines[#lines+1]="Last activity · "..(W.lastSync and W.DisplayDate("%H:%M %d/%m/%y",W.lastSync) or "Never")
    if next(state.stalled) and not state.matched then lines[#lines+1]="Some records need another check. Wendigo will retry automatically." end
    if next(state.older) then lines[#lines+1]="Older clients use compatibility sync and cannot confirm a match." end
    if next(state.blocked) then lines[#lines+1]="Saved entries have been retained. Incoming records exceed the addon's storage limit." end
    if T.error then lines[#lines+1]=T.error end
    return table.concat(lines,"\n")
end
function W.LootHistoryPending()
    return state and (state.need.LER or state.need.LCR or state.blocked.LER or state.blocked.LCR
        or MissingLoot("LER") or MissingLoot("LCR")) and true or false
end
function W.LootPointsLabel(points)
    if W.LootHistoryPending() then return points==0 and "..." or "+"..points.."*" end
    return "+"..points
end
function E.StatusTick(now)
    if not state or now<state.nextStatus then return end
    state.nextStatus=now+1
    local provisional=W.LootHistoryPending()
    if provisional~=state.provisional and (state.provisional~=nil or provisional) then W.SyncRefresh("loot") end
    state.provisional=provisional
    local text=W.GuildSyncStatus()
    if text~=state.status then
        state.status=text
        if W.RefreshMainSyncLabel then W.RefreshMainSyncLabel() end
    end
    if W.RefreshGuildSyncOptions then W.RefreshGuildSyncOptions() end
end
