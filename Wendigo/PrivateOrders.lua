local _,W=...
local PREFIX="WendigoOrders"
local T=W.SyncTransport
local incoming,queries,transfers,pending,verified={},{},{},{},{}
local serial,lastHello,cache=0,-100
local compared={}
local function Hash(text)
    local a,b=1,0
    for i=1,#text do a=(a+text:byte(i))%65521; b=(b+a)%65521 end
    return a.."-"..b
end
local function Token() return W.guildKey and Hash(W.guildKey) end
local function Partner(order)
    if order.owner==order.recipient then return end  
    if not order.recipient or order.recipient=="" or not W.WorkOrderVisible(order) then return end
    return order.owner==W.player and order.recipient or order.owner
end
local function Send(mode,text,target)
    if not Token() or (mode~="H" and not target) or (target and not W.roster[target]) then return end
    serial=serial+1
    local id=math.floor(GetTime()*1000).."."..serial
    local chunks,start={},1
    repeat
        local cut=math.min(start+155,#text+1)
        while cut<=#text and text:byte(cut)>=128 and text:byte(cut)<192 do cut=cut-1 end
        chunks[#chunks+1]=text:sub(start,cut-1); start=cut
    until start>#text
    local lane=(mode=="O" or mode=="C") and "live" or (mode=="R" or mode=="L") and "current" or "check"
    local key="private:"..(target or "")..":"..mode..":"..W.SyncIndex.Token(text)
    local index=0
    return T.Enqueue({prefix=PREFIX,target=target,lane=lane,key=key,produce=function(job)
        index=index+1
        job.last=index==#chunks
        return table.concat({"1",Token(),mode,id,index,#chunks,chunks[index]},"|")
    end})
end
function W.InvalidatePrivateOrders() cache=nil end
local empty={digest=Hash(""),tokens={},records={}}
local function Directory()
    if cache then return cache end
    cache={}
    local function Add(target,text)
        if not target then return end
        local entry=cache[target] or {records={},tokens={}}
        cache[target]=entry
        entry.records[#entry.records+1]=text
        entry.tokens[W.SyncIndex.Token(text)]=text
    end
    for _,r in pairs(W.data.workOrders or {}) do
        if Partner(r) and W.ValidWorkOrder(r) then Add(Partner(r),"O"..W.SerializeWorkOrder(r)) end
    end
    for _,r in pairs(W.data.workClaims or {}) do
        local order=W.data.workOrders[r.orderID]
        if order and Partner(order) and order.recipient==r.member and W.ValidWorkClaim(r) and W.ValidWorkOrder(order) then
            Add(Partner(order),"C"..W.SerializeWorkClaim(r))
        end
    end
    for _,entry in pairs(cache) do
        table.sort(entry.records)
        entry.digest=Hash(table.concat(entry.records,"\n"))
    end
    return cache
end
local function Query(target,force)
    local entry=Directory()[target]
    if not entry or not W.roster[target] or W.roster[target].offline then return end
     
     
    local now=GetTime()
    if not force and compared[target] and now-compared[target]<5 and verified[target]==entry.digest then return end
    if Send("Q",entry.digest,target) then pending[target]=now+60 end
end
local function Changed(target)
    pending[target],verified[target]=GetTime()+2,nil
end
function W.SendPrivateWorkOrder(r)
    local target=Partner(r)
    if target then Send("O",W.SerializeWorkOrder(r),target);Changed(target) end
end
function W.SendPrivateWorkClaim(r,order)
    local target=Partner(order)
    if target then Send("C",W.SerializeWorkClaim(r),target);Changed(target) end
end
local function Supply(target,text)
    Send(text:sub(1,1)=="O" and "R" or "L",text:sub(2),target)
end
local function Snapshot(target,entry)
    local old=transfers[target]
    if old and old.digest==entry.digest and GetTime()-old.at<12 then return end
    transfers[target]={digest=entry.digest,at=GetTime()}
    if W.SyncEngine.Peer(target) and #entry.records>2 then
        local list={}
        for i=#entry.records,1,-1 do
            list[#list+1]=W.SyncIndex.Token(entry.records[i])
            if #list==12 or i==1 then Send("I",table.concat(list),target);list={} end
        end
    else
        for i=#entry.records,1,-1 do Supply(target,entry.records[i]) end
    end
end
function W.PrivatePeerHello(sender)
     
     
    Query(sender)
end
function W.PollPrivateOrders(hello,force)
    if not W.data or not W.roster[W.player] then return end
    if hello~=false and GetTime()-lastHello>=20 then Send("H","",nil); lastHello=GetTime() end
    for member in pairs(Directory()) do Query(member,force) end
end
function W.PrivateOrdersPending()
    if not W.data then return false end
    for member,entry in pairs(Directory()) do
        if W.roster[member] and verified[member]~=entry.digest then return true end
    end
    return false
end
function W.ResetPrivateOrders()
    incoming,queries,transfers,pending,verified={},{},{},{},{}
    lastHello,cache,compared=-100,nil,{}
end
function W.ReceivePrivateOrders(prefix,message,channel,sender)
    if not W.IsPublic(prefix) or not W.IsPublic(channel) or not W.IsPublic(sender) then return end
    if prefix~=PREFIX or not W.data or not W.IsPublic(message) or type(message)~="string" or #message>255 then return end
    sender=W.Normalize(sender)
    if not sender or sender==W.player or not W.roster[sender] then return end
    local protocol,guild,mode,id,index,total,text=message:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if protocol~="1" or guild~=Token() or not id or #id>40 then return end
    if mode=="H" then
        if channel~="GUILD" or text~="" or index~="1" or total~="1" then return end
        W.PrivatePeerHello(sender)
        return
    end
    if channel~="WHISPER" or not ({Q=true,A=true,I=true,N=true,O=true,C=true,R=true,L=true})[mode] then return end
    index,total=tonumber(index),tonumber(total)
    if not index or not total or index%1~=0 or total%1~=0 or index<1 or index>total or total>14 or #text>155 then return end
    local key=sender..":"..mode..":"..id
    local packet=incoming[key]
    if not packet then
        local count=0; for _ in pairs(incoming) do count=count+1 end; if count>=32 then return end
        packet={total=total,chunks={},expires=GetTime()+30};incoming[key]=packet
    end
    if total~=packet.total then return end
    packet.chunks[index]=text
    for i=1,total do if not packet.chunks[i] then return end end
    incoming[key]=nil; text=table.concat(packet.chunks)
    T.stats.received=T.stats.received+1
    if mode=="Q" or mode=="A" then
        if not text:match("^%d+%-%d+$") or #text>12 then return end
        local entry=Directory()[sender] or empty
        W.MarkSync()
        if entry.digest==text then
            verified[sender],pending[sender],compared[sender]=text,nil,GetTime()
            if mode=="Q" and W.SyncEngine.Peer(sender) then Send("A",text,sender) end
        else
            local old=queries[sender]
            if old and old.digest==text and old.own==entry.digest and GetTime()-old.at<10 then return end
            queries[sender]={at=GetTime(),digest=text,own=entry.digest}
            Snapshot(sender,entry)
            Send(mode=="Q" and W.SyncEngine.Peer(sender) and "A" or "Q",entry.digest,sender)
            Changed(sender)
        end
    elseif mode=="I" or mode=="N" then
        if #text==0 or #text>144 or #text%12~=0 or text:find("[^%da-f]") then return end
        local entry=Directory()[sender] or empty
        local need={}
        for i=1,#text,12 do
            local token=text:sub(i,i+11)
            local record=entry.tokens[token]
            if mode=="I" and not record then need[#need+1]=token
            elseif mode=="N" and record then Supply(sender,record) end
        end
        if #need>0 then Send("N",table.concat(need),sender) end
    elseif mode=="O" or mode=="R" then
        local r=W.DeserializeWorkOrder(text)
        if not r or not r.recipient or r.recipient=="" or not W.WorkOrderVisible(r) or Partner(r)~=sender
            or (mode=="O" and r.owner~=sender) then return end
        if W.MergeWorkOrder(r,mode=="O") then Changed(sender) end
        W.MarkSync()
    else
        local r=W.DeserializeWorkClaim(text)
        local order=r and W.data.workOrders[r.orderID]
        if not order or Partner(order)~=sender or order.recipient~=r.member or (mode=="C" and r.member~=sender) then return end
        if W.MergeWorkClaim(r,mode=="C") then Changed(sender) end
        W.MarkSync()
    end
end
function W.StartPrivateOrders()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local events=CreateFrame("Frame"); events:RegisterEvent("CHAT_MSG_ADDON")
    events:SetScript("OnEvent",function(_,_,...) W.ReceivePrivateOrders(...) end)
    C_Timer.NewTicker(1,function()
        local now=GetTime()
        for key,p in pairs(incoming) do if p.expires<now then incoming[key]=nil end end
        if not W.data or not W.roster[W.player] then return end
        for target,due in pairs(pending) do
            if due<=now then pending[target]=nil;Query(target) end
        end
    end)
end
