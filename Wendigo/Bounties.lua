local _,W=...
W.MAX_BOUNTIES,W.MAX_BOUNTY_KILLS=1000,20000
local DAY=86400
local claimIndex,indexData
local function Int(v,a,b) return type(v)=="number" and v==math.floor(v) and v>=a and v<=b end
local function Member(v) return type(v)=="string" and W.Normalize(v)==v end
local function Identity(id)
    if type(id)~="string" or #id>145 then return end
    local owner,stamp,serial=id:match("^([^:]+):(%d+):(%d+)$");stamp,serial=tonumber(stamp),tonumber(serial)
    if Member(owner) and Int(stamp,1,GetServerTime()+300) and Int(serial,1,1099511627776) then return owner,stamp end
end
local function Token(token)
    if type(token)~="string" or #token>115 then return end
    local member,sequence=token:match("^([^:]+):(%d+)$")
    if Member(member) and Int(tonumber(sequence),1,1099511627776) then return member end
end
local function Store()
    if not W.data then return end
    for _,key in ipairs({"bounties","bountyKills","bountySettlements","bountyPayments"}) do
        if type(W.data[key])~="table" then W.data[key]={} end
    end
    return W.data
end
local function Count(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function Changed()
    claimIndex=nil
    if W.receivingSync then W.SyncRefresh("combat");return end
    if W.RefreshUI then W.RefreshUI() end
end
local function Serial()
    local data=Store();data.bountySerial=math.max(tonumber(data.bountySerial) or 0,0)+1;return data.bountySerial
end
function W.ValidBounty(r)
    if type(r)~="table" then return false end
    local owner,stamp=Identity(r.id)
    return owner~=nil and r.owner==owner and r.createdAt==stamp and Member(r.target) and r.target~=owner
        and Int(r.reward,1,1000000000) and Int(r.requiredKills,1,100)
        and Int(r.expiresAt,stamp+DAY,stamp+30*DAY) and (r.expiresAt-stamp)%DAY==0
        and Int(r.revision,1,1099511627776) and Int(r.updatedAt,stamp,GetServerTime()+300)
        and Int(r.cancelledAt,0,GetServerTime()+300) and (r.cancelledAt==0 or r.cancelledAt>=stamp)
end
function W.ValidBountyKill(r)
    if type(r)~="table" then return false end
    local _,stamp=Identity(r.bountyID)
    return stamp~=nil and Member(r.member) and Member(r.target) and Int(r.sequence,1,1099511627776)
        and Int(r.timestamp,stamp,math.min(stamp+30*DAY,GetServerTime()+300))
        and (r.source=="kill" or r.source=="honor")
end
function W.ValidBountySettlement(r)
    if type(r)~="table" then return false end
    local owner,stamp=Identity(r.bountyID)
    if not owner or r.owner~=owner or not Int(r.createdAt,stamp,GetServerTime()+300)
        or not Int(r.revision,1,1099511627776) or type(r.claims)~="table" or #r.claims<1 or #r.claims>100 then return false end
    local seen={};for _,token in ipairs(r.claims) do if not Token(token) or seen[token] then return false end;seen[token]=true end
    return true
end
function W.ValidBountyPayment(r)
    if type(r)~="table" then return false end
    local owner,stamp=Identity(r.bountyID)
    return owner~=nil and r.owner==owner and Member(r.member) and r.member~=owner and Int(r.amount,1,1000000000)
        and Int(r.paidAt,stamp,GetServerTime()+300) and Int(r.revision,1,1099511627776)
end
function W.BountyKillToken(r) return r.member..":"..r.sequence end
local function KillKey(r) return r.bountyID.."|"..W.BountyKillToken(r) end
local function PaymentKey(r) return r.bountyID.."|"..r.member end
function W.MergeBounty(r)
    local data=Store();if not data or not W.ValidBounty(r) then return false end
    local old=data.bounties[r.id]
    if old then
        if old.revision>=r.revision then return false end
        for _,key in ipairs({"owner","target","createdAt","expiresAt","requiredKills","reward"}) do if old[key]~=r[key] then return false end end
        if old.cancelledAt>0 and old.cancelledAt~=r.cancelledAt then return false end
    elseif (W.SyncCount("bounties") or Count(data.bounties))>=W.MAX_BOUNTIES then return W.SyncFull("bounties") end
    data.bounties[r.id]=r;W.SyncChanged("bounties",r.id);data.clock=math.max(data.clock or 0,r.revision);Changed();return true
end
function W.MergeBountyKill(r)
    local data=Store();if not data or not W.ValidBountyKill(r) then return false end
    local key=KillKey(r)
    if data.bountyKills[key] then return false end
    if (W.SyncCount("bountyKills") or Count(data.bountyKills))>=W.MAX_BOUNTY_KILLS then return W.SyncFull("bountyKills") end
    data.bountyKills[key]=r;W.SyncChanged("bountyKills",key);Changed();return true
end
function W.MergeBountySettlement(r)
    local data=Store();if not data or not W.ValidBountySettlement(r) or data.bountySettlements[r.bountyID]
        then return false end
    if (W.SyncCount("bountySettlements") or Count(data.bountySettlements))>=W.MAX_BOUNTIES then return W.SyncFull("bountySettlements") end
    data.bountySettlements[r.bountyID]=r;W.SyncChanged("bountySettlements",r.bountyID);data.clock=math.max(data.clock or 0,r.revision);Changed();return true
end
function W.MergeBountyPayment(r)
    local data=Store();if not data or not W.ValidBountyPayment(r) or data.bountyPayments[PaymentKey(r)]
        then return false end
    if (W.SyncCount("bountyPayments") or Count(data.bountyPayments))>=W.MAX_BOUNTY_KILLS then return W.SyncFull("bountyPayments") end
    data.bountyPayments[PaymentKey(r)]=r;W.SyncChanged("bountyPayments",PaymentKey(r));data.clock=math.max(data.clock or 0,r.revision);Changed();return true
end
function W.RecoverBountyStore(source)
    if type(source)~="table" or source==W.data then return end
     
     
    for _,entry in ipairs({{"bounties",W.MergeBounty},{"bountyKills",W.MergeBountyKill},
        {"bountySettlements",W.MergeBountySettlement},{"bountyPayments",W.MergeBountyPayment}}) do
        if type(source[entry[1]])=="table" then
            for _,record in pairs(source[entry[1]]) do entry[2](record) end
        end
    end
end
local function List(field,valid,key)
    local data=Store();local list={}
    for _,r in pairs(data and data[field] or {}) do if valid(r) then list[#list+1]=r end end
    table.sort(list,function(a,b) return key(a)<key(b) end);return list
end
function W.BountyList() return List("bounties",W.ValidBounty,function(r) return r.id end) end
function W.BountyKillList() return List("bountyKills",W.ValidBountyKill,KillKey) end
function W.BountySettlementList() return List("bountySettlements",W.ValidBountySettlement,function(r) return r.bountyID end) end
function W.BountyPaymentList() return List("bountyPayments",W.ValidBountyPayment,PaymentKey) end
local function Claims(id)
    if not claimIndex or indexData~=W.data then
        claimIndex,indexData={},W.data
        for _,r in ipairs(W.BountyKillList()) do local list=claimIndex[r.bountyID] or {};claimIndex[r.bountyID]=list;list[#list+1]=r end
        for _,list in pairs(claimIndex) do table.sort(list,function(a,b)
            if a.timestamp~=b.timestamp then return a.timestamp<b.timestamp end
            return W.BountyKillToken(a)<W.BountyKillToken(b)
        end) end
    end
    return claimIndex[id] or {}
end
function W.BountyView(bounty)
    local data=Store();local view={bounty=bounty,state="active",kills=0,shares={},claims={}}
    if not data or not W.ValidBounty(bounty) then view.state="unavailable";return view end
    local cutoff=math.min(bounty.expiresAt,bounty.cancelledAt>0 and bounty.cancelledAt or bounty.expiresAt)
    local settlement=data.bountySettlements[bounty.id]
    if settlement and not W.ValidBountySettlement(settlement) then settlement=nil end
    local locked={};if settlement then for _,key in ipairs(settlement.claims) do locked[key]=true end end
    local deaths={}
    for _,r in ipairs(Claims(bounty.id)) do
        if r.target==bounty.target and r.timestamp<bounty.expiresAt and r.timestamp<=cutoff
            and (not settlement or locked[W.BountyKillToken(r)]) then
            if settlement then
                 
                 
                deaths[#deaths+1]={started=r.timestamp,claim=r}
            else
                local death=deaths[#deaths]
                if not death or r.timestamp-death.started>=5 or r.source=="kill" and death.claim.source=="kill" then
                    deaths[#deaths+1]={started=r.timestamp,claim=r}
                elseif r.source=="kill" and death.claim.source~="kill" then death.claim=r end
            end
        end
    end
    for _,death in ipairs(deaths) do view.claims[#view.claims+1]=death.claim;if #view.claims>=bounty.requiredKills then break end end
    view.kills=#view.claims
    if settlement and (#settlement.claims~=bounty.requiredKills or view.kills<bounty.requiredKills) then view.state="settling";return view end
    if view.kills>=bounty.requiredKills then
        view.state="completed";view.completedAt=view.claims[#view.claims].timestamp
        for _,r in ipairs(view.claims) do
            local share=view.shares[r.member] or {member=r.member,kills=0,copper=0,paid=false}
            view.shares[r.member]=share;share.kills=share.kills+1
        end
        local split,allocated={},0
        for _,share in pairs(view.shares) do
            local numerator=bounty.reward*share.kills
            share.copper=math.floor(numerator/bounty.requiredKills);share.remainder=numerator%bounty.requiredKills
            allocated=allocated+share.copper;split[#split+1]=share
        end
        table.sort(split,function(a,b) if a.remainder~=b.remainder then return a.remainder>b.remainder end;return a.member<b.member end)
        for i=1,bounty.reward-allocated do split[i].copper=split[i].copper+1 end
        local paid=true
        for member,share in pairs(view.shares) do
            local receipt=data.bountyPayments[bounty.id.."|"..member]
            if receipt and not W.ValidBountyPayment(receipt) then receipt=nil end
            share.retained=member==bounty.owner
            share.paid=share.retained or share.copper==0 or (settlement~=nil and receipt~=nil and receipt.amount==share.copper and receipt.owner==bounty.owner and receipt.paidAt>=settlement.createdAt)
            if not share.paid then paid=false end
        end
        if paid and settlement then view.state="paid" end
    elseif bounty.cancelledAt>0 then view.state="cancelled"
    elseif GetServerTime()>=bounty.expiresAt then view.state="expired" end
    return view
end
function W.FilterBounties(history,sort,ascending)
    history=history==true
    local list={};for _,b in ipairs(W.BountyList()) do local view=W.BountyView(b)
        if (view.state=="active")~=history then list[#list+1]=view end
    end
    table.sort(list,function(a,b)
        local av,bv=sort=="reward" and a.bounty.reward or a.bounty.createdAt,sort=="reward" and b.bounty.reward or b.bounty.createdAt
        if av~=bv then if ascending then return av<bv else return av>bv end end
        return a.bounty.id<b.bounty.id
    end);return list
end
function W.BountyLeaderboard(sort,ascending)
    local members={}
    for _,b in ipairs(W.BountyList()) do local view=W.BountyView(b)
        if view.state=="completed" or view.state=="paid" then for member,share in pairs(view.shares) do
            local r=members[member] or {member=member,completed=0,kills=0,gold=0};members[member]=r
            r.completed=r.completed+1;r.kills=r.kills+share.kills
            if share.paid and not share.retained then r.gold=r.gold+share.copper end
        end end
    end
    local list={};for _,r in pairs(members) do list[#list+1]=r end
    table.sort(list,function(a,b)
        local av,bv=a[sort or "gold"],b[sort or "gold"]
        if av~=bv then if ascending then return av<bv else return av>bv end end;return a.member<b.member
    end);return list
end
function W.CreateBounty(target,reward,days,kills,expectedGuild)
    if not W.data or not W.roster[W.player] or (expectedGuild and expectedGuild~=W.guildKey) then return false,"Your guild roster is unavailable or changed." end
    target=W.Normalize(target)
    if not target or target==W.player or W.roster[target] or W.guildPresence and W.guildPresence[target] then return false,"Enter an enemy player's full name." end
    local current=W.UnitName("target")
    if current==target then local own,other=W.UnitFaction("player"),W.UnitFaction("target")
        if own and other and own==other then return false,"The selected player is not an enemy." end
    end
    if not Int(reward,1,1000000000) or not Int(days,1,30) or not Int(kills,1,100) then return false,"Enter a reward, 1-30 days and 1-100 kills." end
    local now=GetServerTime();local r={id=W.player..":"..now..":"..Serial(),owner=W.player,target=target,reward=reward,
        requiredKills=kills,createdAt=now,expiresAt=now+days*DAY,cancelledAt=0,updatedAt=now,revision=(W.data.clock or 0)+1}
    if not W.MergeBounty(r) then return false,"The bounty could not be saved; the history may be full." end
    if W.BroadcastBounty then W.BroadcastBounty(r) end;return true,r.id
end
function W.CancelBounty(id,expectedGuild)
    local data=Store();local r=data and data.bounties[id]
    if not r or r.owner~=W.player or not W.roster[W.player] or expectedGuild~=W.guildKey then return false,"Only the issuer in the original guild can cancel this bounty." end
    if W.BountyView(r).state~="active" then return false,"This bounty is no longer active." end
    local copy={};for k,v in pairs(r) do copy[k]=v end
    copy.cancelledAt=GetServerTime();copy.updatedAt=copy.cancelledAt;copy.revision=(data.clock or 0)+1
    if not W.MergeBounty(copy) then return false,"The bounty changed. Reopen it." end
    if W.BroadcastBounty then W.BroadcastBounty(copy) end;return true
end
function W.ConfirmBountyPayment(id,member,expectedGuild)
    local data=Store();local bounty=data and data.bounties[id]
    if not bounty or bounty.owner~=W.player or not W.roster[W.player] or expectedGuild~=W.guildKey then return false,"Only the issuer in the original guild can confirm payment." end
    local view=W.BountyView(bounty);local share=view.shares[member]
    if not share or share.paid then return false,"There is no unpaid reward for this member." end
    if not data.bountySettlements[id] then
        local r={bountyID=id,owner=W.player,createdAt=GetServerTime(),revision=(data.clock or 0)+1,claims={}}
        for _,claim in ipairs(view.claims) do r.claims[#r.claims+1]=W.BountyKillToken(claim) end
        if not W.MergeBountySettlement(r) then return false,"The reward split could not be locked." end
        if W.BroadcastBountySettlement then W.BroadcastBountySettlement(r) end
        view=W.BountyView(bounty);share=view.shares[member]
    end
    local r={bountyID=id,owner=W.player,member=member,amount=share.copper,paidAt=GetServerTime(),revision=(data.clock or 0)+1}
    if not W.MergeBountyPayment(r) then return false,"Payment was already recorded or could not be saved." end
    if W.BroadcastBountyPayment then W.BroadcastBountyPayment(r) end;return true
end
function W.BountyEligible(timestamp)
    local eligible={};for _,b in ipairs(W.BountyList()) do
        local view=W.BountyView(b)
        if b.createdAt<=timestamp and timestamp<b.expiresAt and not W.data.bountySettlements[b.id]
            and (view.state=="active" or view.state=="completed" and timestamp<=view.completedAt+5) then eligible[b.id]=true end
    end;return eligible
end
function W.HasBountyTarget(target)
    if not W.ModuleEnabled("blacklist") then return false end
    local eligible=W.BountyEligible(GetServerTime())
    for _,b in ipairs(W.BountyList()) do if eligible[b.id] and b.target==target then return true end end;return false
end
function W.RecordBountyKill(identity,source,timestamp,eligible)
    if not W.ModuleEnabled("blacklist") then return false end
    if not W.data or not W.roster[W.player] or not identity or not Member(identity.name) then return false end
    if identity.faction and identity.faction==W.UnitFaction("player") then return false end
    local recorded=false
    for _,b in ipairs(W.BountyList()) do
        if eligible[b.id] and b.target==identity.name and timestamp>=b.createdAt and timestamp<b.expiresAt
            and (b.cancelledAt==0 or timestamp<=b.cancelledAt) and not W.data.bountySettlements[b.id] then
            local r={bountyID=b.id,member=W.player,sequence=Serial(),target=identity.name,timestamp=timestamp,source=source}
            if W.MergeBountyKill(r) then recorded=true;if W.BroadcastBountyKill then W.BroadcastBountyKill(r) end end
        end
    end
    return recorded
end
function W.PruneBounties()
    local data=Store();if not data then return end
    for _,spec in ipairs({{"bounties",W.ValidBounty,function(r) return r.id end},{"bountyKills",W.ValidBountyKill,KillKey},
        {"bountySettlements",W.ValidBountySettlement,function(r) return r.bountyID end},{"bountyPayments",W.ValidBountyPayment,PaymentKey}}) do
        for key,r in pairs(data[spec[1]]) do if not spec[2](r) or key~=spec[3](r) then data[spec[1]][key]=nil;W.SyncChanged(spec[1],key) end end
    end
    claimIndex=nil
end
local function Escape(v) return tostring(v):gsub("%%","%%25"):gsub("|","%%7C") end
local function Split(text)
    local fields={};for v in (text.."|"):gmatch("(.-)|") do fields[#fields+1]=v:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end) end;return fields
end
local schemas={Bounty={"id","owner","target","reward","requiredKills","createdAt","expiresAt","cancelledAt","updatedAt","revision"},
    BountyKill={"bountyID","member","sequence","target","timestamp","source"},
    BountyPayment={"bountyID","owner","member","amount","paidAt","revision"}}
local numeric={reward=true,requiredKills=true,createdAt=true,expiresAt=true,cancelledAt=true,updatedAt=true,revision=true,sequence=true,timestamp=true,amount=true,paidAt=true}
for name,schema in pairs(schemas) do
    W["Serialize"..name]=function(r) local fields={};for _,key in ipairs(schema) do fields[#fields+1]=Escape(r[key]) end;return table.concat(fields,"|") end
    W["Deserialize"..name]=function(text)
        if type(text)~="string" or #text>2000 then return end;local fields=Split(text);if #fields~=#schema then return end
        local r={};for i,key in ipairs(schema) do r[key]=numeric[key] and tonumber(fields[i]) or fields[i] end
        if W["Valid"..name](r) then return r end
    end
end
function W.SerializeBountySettlement(r)
    local fields={Escape(r.bountyID),Escape(r.owner),r.createdAt,r.revision,#r.claims};for _,token in ipairs(r.claims) do fields[#fields+1]=Escape(token) end;return table.concat(fields,"|")
end
function W.DeserializeBountySettlement(text)
    if type(text)~="string" or #text>16000 then return end
    local f=Split(text);local count=tonumber(f[5]);if not Int(count,1,100) or #f~=5+count then return end
    local r={bountyID=f[1],owner=f[2],createdAt=tonumber(f[3]),revision=tonumber(f[4]),claims={}}
    for i=6,#f do r.claims[#r.claims+1]=f[i] end;if W.ValidBountySettlement(r) then return r end
end
