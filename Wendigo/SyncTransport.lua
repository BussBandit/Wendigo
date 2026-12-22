local _, W = ...

 
 
local T = {}
W.SyncTransport = T
local lanes, keyed, delayed
local nextSend, interval, slot, recipeDue, lastLive, lockDelay
local schedule = {"live","check","live","current","live","check","normal","roster","live","current","check","recipes","normal","archive","legacy"}
local fallback = {"live","check","current","roster","normal","recipes","archive","legacy"}
local limit = 8192

function T.Reset()
    lanes, keyed, delayed = {}, {}, {}
    for _, name in ipairs(fallback) do lanes[name] = { first=1, last=0 } end
    nextSend, interval, slot, recipeDue, lastLive, lockDelay = 0, .25, 0, 0, -10, 0
    T.pending, T.paused, T.throttled, T.error = 0, false, false, nil
    T.stats = { sent=0, received=0, retries=0, failures=0, duplicates=0, maxWait=0, bytes=0 }
end
T.Reset()

local function Append(job)
    local lane=lanes[job.lane]
    lane.last=lane.last+1
    lane[lane.last]=job
end

local function Pop(lane)
    local job=lane[lane.first]
    lane[lane.first]=nil
    lane.first=lane.first+1
    if lane.first>lane.last then lane.first,lane.last=1,0 end
    return job
end

local function Finish(job,ok)
    if job.key and keyed[job.key]==job then keyed[job.key]=nil end
    T.pending=T.pending-1
    if job.done then job.done(ok,job) end
end

function T.Has(key) return keyed[key]~=nil end
function T.Cancel(key)
    local job=keyed[key]
    if job then job.cancelled=true;keyed[key]=nil end
end

function T.Enqueue(job)
    if job.key and keyed[job.key] then
        T.stats.duplicates=T.stats.duplicates+1
        if not job.replace then return true end
        T.Cancel(job.key)
    end
    if T.pending>=limit or (job.message and #job.message>255) then
        T.error="Queue full or message too large"
        if W.ScheduleSyncCheck then W.ScheduleSyncCheck(10) end
        return false
    end
    job.guild,job.player,job.queued=W.guildKey,W.player,GetTime()
    if job.key then keyed[job.key]=job end
    T.pending=T.pending+1
    if job.delay and job.delay>0 then
        job.due=job.queued+job.delay
        delayed[#delayed+1]=job
    else Append(job) end
    return true
end

local function Head(name,now)
    local q=lanes[name]
    if q.last==0 or name=="recipes" and now<recipeDue then return end
    return q
end

local function SelectLane(now)
    if now-lastLive>=.75 and Head("live",now) then return lanes.live end
    slot=slot%#schedule+1
    local lane=Head(schedule[slot],now)
    if lane then return lane end
    for _,name in ipairs(fallback) do
        lane=Head(name,now)
        if lane then return lane end
    end
end

local function Restricted()
     
     
     
    local fn=C_ChatInfo and (C_ChatInfo.InChatMessagingLockdown or C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
    if type(fn)~="function" then return false end
    local ok,value=pcall(fn)
    return not ok or not W.IsPublic(value) or value==true
end

local function NextPacket(now)
     
    for i=1,12 do
        local lane=SelectLane(now)
        if not lane then return end
        local job=lane[lane.first]
        if job.cancelled or job.guild~=W.guildKey or job.player~=W.player
            or job.target and (not W.roster[job.target] or W.roster[job.target].offline)
            or job.allowed and not job.allowed(job) then
            Finish(Pop(lane),false)
        else
            if not job.message then job.message=job.produce(job) end
            if job.message and #job.message<=255 then return lane,job end
            Finish(Pop(lane),job.message==nil)
        end
    end
end

function T.Tick(now)
    if T.pending==0 and not T.paused then return end
    if now<nextSend or not W.data or not W.roster[W.player] then return end
    if Restricted() then
        T.paused=true;nextSend=now+1
        return
    end
    if T.paused and lockDelay==0 then
        T.paused=false
        if W.ScheduleSyncCheck then W.ScheduleSyncCheck(1) end
    end
    for i=#delayed,1,-1 do
        if now>=delayed[i].due then Append(table.remove(delayed,i)) end
    end
    local lane,job=NextPacket(now)
    if not job then
        if T.pending==0 then T.paused,T.throttled,lockDelay=false,false,0 end
        return
    end
    local prefix=job.prefix or "WendigoGaming"
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,prefix,job.message,job.target and "WHISPER" or "GUILD",job.target)
    local codes=Enum and Enum.SendAddonMessageResult or {}
    local known=ok and W.IsPublic(result) and result~=nil
    if known and (result==codes.AddOnMessageLockdown or result==codes.AddonMessageLockdown) then
         
         
        T.paused=true
        lockDelay=math.min(30,math.max(1,lockDelay*2))
        nextSend=now+lockDelay
        return
    end
    if lockDelay>0 then
        T.paused,lockDelay=false,0
        if W.ScheduleSyncCheck then W.ScheduleSyncCheck(1) end
    end
    if known and (result==(codes.Success or 0) or result==true) then
        T.throttled=false
        interval=math.max(.25,interval-.125)
        if job.lane=="recipes" then recipeDue=now+.5 end
        if job.lane=="live" then lastLive=now end
        nextSend=now+interval
        if not job.target and not job.prefix and job.produce then W.NoteSentPart(job.message,job.allowed) end
        T.stats.sent=T.stats.sent+1
        T.stats.bytes=T.stats.bytes+#job.message
        T.stats.maxWait=math.max(T.stats.maxWait,now-job.queued)
        W.MarkSync()
        if job.produce and not job.last then
            job.message,job.retries=nil,nil
            job.queued=now
             
            if job.rotate then Append(Pop(lane)) end
        else
            Finish(Pop(lane),true)
        end
        return
    end
    if known and job.target and result==codes.TargetOffline then
         
        Finish(Pop(lane),false)
        nextSend=now+interval
        return
    end
    local throttled=known and (result==codes.AddonMessageThrottle or result==codes.ChannelThrottle)
    T.stats.retries=T.stats.retries+1
    if throttled then
        T.throttled=true
        interval=math.min(2,interval*2)
        nextSend=now+math.max(1,interval)
        return
    end
    nextSend=now+.25
    job.retries=(job.retries or 0)+1
    local permanent=known and (result==codes.InvalidPrefix or result==codes.InvalidMessage or result==codes.InvalidChannel
        or result==codes.InvalidChatType or result==codes.TargetRequired)
    if job.retries<=3 and not permanent then
        job.due=now+2^job.retries+math.random()*.4
        delayed[#delayed+1]=Pop(lane)
    else
        T.stats.failures=T.stats.failures+1
        T.error="Message could not be delivered"
        Finish(Pop(lane),false)
        if W.ScheduleSyncCheck then W.ScheduleSyncCheck(8) end
    end
end
