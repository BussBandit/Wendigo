local _,W=...
local PREFIX="WendigoOrders"
local queue,incoming,queries,transfers={},{},{},{}
local serial,nextSend,lastHello=0,0,-100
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
    if not Token() or (target and not W.roster[target]) or #queue>10000 then return end
    serial=serial+1
    local id=math.floor(GetTime()*1000).."."..serial
    local chunks,start={},1
    repeat
        local cut=math.min(start+155,#text+1)
        while cut<=#text and text:byte(cut)>=128 and text:byte(cut)<192 do cut=cut-1 end
        chunks[#chunks+1]=text:sub(start,cut-1); start=cut
    until start>#text
    for i,chunk in ipairs(chunks) do
        queue[#queue+1]={message=table.concat({"1",Token(),mode,id,i,#chunks,chunk},"|"),target=target,guild=W.guildKey}
    end
end
local function Digest(target)
    local records={}
    for _,r in ipairs(W.WorkOrderList()) do if Partner(r)==target then records[#records+1]="O"..W.SerializeWorkOrder(r) end end
    for _,r in ipairs(W.WorkClaimList()) do
        local order=W.data.workOrders[r.orderID]
        if order and Partner(order)==target then records[#records+1]="C"..W.SerializeWorkClaim(r) end
    end
    table.sort(records); return Hash(table.concat(records,"\n"))
end
function W.SendPrivateWorkOrder(r) local target=Partner(r); if target then Send("O",W.SerializeWorkOrder(r),target) end end
function W.SendPrivateWorkClaim(r,order) local target=Partner(order); if target then Send("C",W.SerializeWorkClaim(r),target) end end
local function Snapshot(target)
    if transfers[target] and GetTime()-transfers[target]<60 then return end
    transfers[target]=GetTime()
    for _,r in ipairs(W.WorkOrderList()) do if Partner(r)==target then Send("R",W.SerializeWorkOrder(r),target) end end
    for _,r in ipairs(W.WorkClaimList()) do
        local order=W.data.workOrders[r.orderID]
        if order and Partner(order)==target then Send("L",W.SerializeWorkClaim(r),target) end
    end
end
function W.PollPrivateOrders(hello)
    if not W.data or not W.roster[W.player] then return end
    if hello~=false and GetTime()-lastHello>=20 then Send("H","",nil); lastHello=GetTime() end
    local people={}
    for _,r in ipairs(W.WorkOrderList()) do local target=Partner(r); if target and W.roster[target] then people[target]=true end end
    for member in pairs(people) do Send("Q",Digest(member),member) end
end
function W.ResetPrivateOrders() queue,incoming,queries,transfers={},{},{},{}; lastHello=-100 end
function W.ReceivePrivateOrders(prefix,message,channel,sender)
    if prefix~=PREFIX or not W.data or type(message)~="string" or not W.IsPublic(message) or #message>255 then return end
    sender=W.Normalize(sender)
    if not sender or sender==W.player or not W.roster[sender] then return end
    local protocol,guild,mode,id,index,total,text=message:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if protocol~="1" or guild~=Token() or not id or #id>40 then return end
    if mode=="H" then
        if channel~="GUILD" or text~="" or index~="1" or total~="1" then return end
        local has=false
        for _,r in ipairs(W.WorkOrderList()) do if Partner(r)==sender then has=true;break end end
        if has then Snapshot(sender); Send("Q",Digest(sender),sender) end
        return
    end
    if channel~="WHISPER" or not ({Q=true,O=true,C=true,R=true,L=true})[mode] then return end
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
    if mode=="Q" then
        if not text:match("^%d+%-%d+$") or (queries[sender] and GetTime()-queries[sender]<20) then return end
        queries[sender]=GetTime(); W.MarkSync()
        if Digest(sender)~=text then Snapshot(sender);Send("Q",Digest(sender),sender) end
    elseif mode=="O" or mode=="R" then
        local r=W.DeserializeWorkOrder(text)
        if not r or not r.recipient or r.recipient=="" or not W.WorkOrderVisible(r) or Partner(r)~=sender
            or (mode=="O" and r.owner~=sender) then return end
        W.MergeWorkOrder(r,mode=="O"); W.MarkSync()
    else
        local r=W.DeserializeWorkClaim(text)
        local order=r and W.data.workOrders[r.orderID]
        if not order or Partner(order)~=sender or order.recipient~=r.member or (mode=="C" and r.member~=sender) then return end
        W.MergeWorkClaim(r,mode=="C"); W.MarkSync()
    end
end
function W.StartPrivateOrders()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local events=CreateFrame("Frame"); events:RegisterEvent("CHAT_MSG_ADDON")
    events:SetScript("OnEvent",function(_,_,...) W.ReceivePrivateOrders(...) end)
    C_Timer.NewTicker(1,function()
        local now=GetTime()
        for key,p in pairs(incoming) do if p.expires<now then incoming[key]=nil end end
        if #queue==0 or now<nextSend then return end
        local packet=queue[1]
        if packet.guild~=W.guildKey or not W.data or not W.roster[W.player] or (packet.target and not W.roster[packet.target]) then table.remove(queue,1);return end
        local result=C_ChatInfo.SendAddonMessage(PREFIX,packet.message,packet.target and "WHISPER" or "GUILD",packet.target)
        local codes=Enum and Enum.SendAddonMessageResult or {}
        if result==(codes.Success or 0) then W.MarkSync() end
        if result~=codes.AddonMessageThrottle then table.remove(queue,1) end
        nextSend=now+1.1
    end)
    C_Timer.NewTicker(60,function() W.PollPrivateOrders(false) end)
end
