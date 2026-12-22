local _,W=...
W.MAX_LOOT_CONFIGS=2000;W.MAX_LOOT_MEMBERS=4000;W.MAX_LOOT_EVENTS=20000
W.MAX_LOOT_LEADERS=10
W.LootSwapDurations={{43200,"1 night (12 hours)"},{604800,"1 week (7 days)"},{2592000,"1 month (30 days)"},{"permanent","Permanent"}}
local function SwapDuration(seconds)
    for _,option in ipairs(W.LootSwapDurations) do if seconds==option[1] then return true end end
    return false
end
local swapCache
W.lootRosterRevision=0
W.LootRaids={{"onyxia","Onyxia's Lair",40,1},{"hyjal","Mount Hyjal",20,2},{"barrow","Barrow Deeps",10,4}}
W.LootRoles={{"tank","Tank"},{"healer","Healer"},{"ranged","Ranged DPS"},{"melee","Melee DPS"}}
local roles={tank=true,healer=true,ranged=true,melee=true}
local viewers={warchief=true,chieftain=true,raider=true,herald=true,["high overlord"]=true,["high warlord"]=true}
local configData,configIndex,awardData,awardCache
local pointsData,pointsByRaid,ledger
function W.InvalidateLootTotals()
    awardData,awardCache,pointsData,pointsByRaid=nil,nil,nil,nil
    configData,configIndex,swapCache,ledger=nil,nil,nil,nil
end
local function Int(v,a,b) return W.IsPublic(v) and type(v)=="number" and v%1==0 and v>=a and v<=b end
local function Text(v,n) return W.IsPublic(v) and type(v)=="string" and #v<=n and not v:find("[%c]") end
local function Name(v) return Text(v,100) and W.Normalize(v)==v end
local storeFields={"lootConfigs","lootMembers","lootEvents","lootSwaps","lootParties"}
local function Store()
    if not W.data then return end
    for _,key in ipairs(storeFields) do if type(W.data[key])~="table" then W.data[key]={} end end
    return W.data
end
local function Count(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function Newer(a,b) return not b or a.revision>b.revision or a.revision==b.revision and (a.actor>b.actor or a.actor==b.actor and a.id>b.id) end
local function Changed(bucket,live)
    if W.receivingSync then
        if bucket=="lootEvents" then W.SyncRefresh("awards",live)
        else W.SyncRefresh("loot") end
        return
    end
    if W.RefreshLootUI then W.RefreshLootUI() end
    if W.RefreshLootOptions then W.RefreshLootOptions(true) end
    if W.RefreshMainWindow then W.RefreshMainWindow() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
end
function W.LootAdmin(name) return W.CanManageDashboard(name) end
function W.LootRaid(id)
    if not W.IsPublic(id) or type(id)~="string" then return end
    local base,group=id:match("^(%a+)#([2-4])$");base=base or id;group=tonumber(group) or 1
    for _,r in ipairs(W.LootRaids) do
        if r[1]==base and group<=40/r[3] then return {id,r[2],r[3],r[4],base=base,group=group,maxGroups=40/r[3]} end
    end
end
function W.LootRaidLabel(id)
    local r=W.LootRaid(id);return r and r[2].." ("..r[3].."man) #"..r.group or "Raid"
end
function W.LootGroupCount(team,id)
    local r=W.LootRaid(id);return r and (team and team[r.base.."Groups"] or 1) or 0
end
function W.LootRaidEnabled(team,id)
    local raid=W.LootRaid(id);return team and team.enabled and raid and math.floor(team.mask/raid[4])%2==1 and raid.group<=W.LootGroupCount(team,id) or false
end
function W.LootRaidGroups(team,all)
    local list={}
    for _,raid in ipairs(W.LootRaids) do
        for group=1,40/raid[3] do
            local id=raid[1]..(group==1 and "" or "#"..group)
            if all or W.LootRaidEnabled(team,id) then
                local r=W.LootRaid(id);r[2]=W.LootRaidLabel(id);list[#list+1]=r
            end
        end
    end
    return list
end
function W.LootDefaultLeaders(team)
    if type(team)=="string" then team=W.LootConfig(team) end
    local list={};if type(team)~="table" then return list end
    if type(team.leaders)=="table" then for _,name in ipairs(team.leaders) do list[#list+1]=name end
    elseif team.leader and team.leader~="" then list[1]=team.leader end
    return list
end
function W.LootGroupLeaders(team,raid)
    if type(team)=="string" then team=W.LootConfig(team) end
    if type(team)~="table" or not W.LootRaid(raid) then return {} end
    if type(team.groupLeaderLists)=="table" and team.groupLeaderLists[raid]~=nil then
        local list={};for _,name in ipairs(team.groupLeaderLists[raid]) do list[#list+1]=name end;return list
    end
    local leader=type(team.groupLeaders)=="table" and team.groupLeaders[raid]
    if leader~=nil and leader~=false then return leader=="" and {} or {leader} end
    return W.LootDefaultLeaders(team)
end
function W.LootGroupLeader(team,raid) return W.LootGroupLeaders(team,raid)[1] or "" end
function W.IsLootGroupLeader(team,raid,name)
    for _,leader in ipairs(W.LootGroupLeaders(team,raid)) do if leader==name then return true end end;return false
end
local function DefaultLeader(team,name)
    for _,leader in ipairs(W.LootDefaultLeaders(team)) do if leader==name then return true end end
    return false
end
 
 
local function LayoutTeam(r,data)
    local base=data.lootConfigs[r.baseID]
    if not base or base.kind~="team" or not W.ValidLootConfig(base) or not base.enabled
        or base.key~=r.key or base.revision>=r.revision or base.updatedAt>r.updatedAt then return end
    if r.grant==base.id then
        if not DefaultLeader(base,r.actor) then return end
    else
        local grant=data.lootConfigs[r.grant]
        if not grant or grant.kind~="leader" or not W.ValidLootConfig(grant) or not grant.enabled
            or grant.key~=r.actor or grant.revision>=r.revision or grant.updatedAt>r.updatedAt then return end
    end
    local team={}
    for k,v in pairs(base) do team[k]=v end
    for _,k in ipairs({"id","baseID","revision","actor","rank","updatedAt","name","mask","onyxiaGroups","hyjalGroups","barrowGroups"}) do team[k]=r[k] end
    return team
end
function W.LootConfig(key,kind)
    local data=Store();if not data then return end
    if configData~=data then
        configData,configIndex=data,{}
        local layouts={}
        for _,r in pairs(data.lootConfigs) do
            if W.ValidLootConfig(r) then
                if r.kind=="layout" then layouts[#layouts+1]=r
                else
                    local id=r.kind..":"..r.key
                    if Newer(r,configIndex[id]) then configIndex[id]=r end
                end
            end
        end
         
        for _,r in ipairs(layouts) do
            local id="team:"..r.key
            local current=configIndex[id]
            if current and (current.baseID or current.id)==r.baseID and Newer(r,current) then
                local latest=configIndex["leader:"..r.actor]
                if r.grant==r.baseID or (latest and (latest.id==r.grant or Newer(latest,r))) then
                    configIndex[id]=LayoutTeam(r,data) or current
                end
            end
        end
    end
    return configIndex[(kind or "team")..":"..tostring(key)]
end
function W.LootTeams(name,all)
    local list,seen={},{};local data=Store()
    W.LootConfig("")
    for _,r in pairs(data and configIndex or {}) do
        if r.kind=="team" and not seen[r.key] then
            seen[r.key]=true;local team=W.LootConfig(r.key)
            if team and team.enabled and (all or W.CanManageLoot(team.key,name) or W.LootHasMember(team.key,name or W.player)) then list[#list+1]=team end
        end
    end
    table.sort(list,function(a,b) if a.name~=b.name then return a.name<b.name end;return a.key<b.key end);return list
end
function W.LootExplicitLeader(name)
    local actor=name or W.player
    local grant=actor and W.LootConfig(actor,"leader");return grant and grant.enabled or false
end
function W.CanConfigureLootTeam(teamID,name)
    local actor=name or W.player
    local team=W.LootConfig(teamID)
    if not team or not team.enabled or not W.roster[actor] then return false end
    return W.LootAdmin(name) or DefaultLeader(team,actor)
end
function W.LootLeader(name)
    if not W.roster[name or W.player] then return false end
    if W.LootAdmin(name) or W.LootExplicitLeader(name) then return true end
    local data=Store()
    W.LootConfig("")
    for _,r in pairs(data and configIndex or {}) do
        if r.kind=="team" and W.CanManageLoot(r.key,name) then return true end
    end
    return false
end
function W.CanViewLoot(name)
    local rank=W.GuildRank(name)
    return W.data~=nil and rank~=nil and (viewers[string.lower(rank)]==true or W.LootLeader(name)) or false
end
function W.CanManageLoot(teamID,name)
    local actor=name or W.player;local team=W.LootConfig(teamID)
    if not team or not team.enabled or not W.roster[actor] then return false end
    if W.CanConfigureLootTeam(teamID,name) then return true end
    for _,raid in ipairs(W.LootRaidGroups(team)) do if W.IsLootGroupLeader(team,raid[1],actor) then return true end end
    return false
end
function W.CanManageLootGroup(teamID,raid,name)
    local actor=name or W.player;local team=W.LootConfig(teamID)
    if not team or not team.enabled or not W.roster[actor] or not W.LootRaid(raid) then return false end
    if W.LootAdmin(name) then return true end
    return W.LootRaidEnabled(team,raid) and W.IsLootGroupLeader(team,raid,actor)
end
 
function W.CanEditLootRoster(teamID,raid,name)
    return W.LootRaidEnabled(W.LootConfig(teamID),raid) and W.CanManageLootGroup(teamID,raid,name)
end
 
function W.CanChangeLootGroups(team,raid,enabled,count,name)
    if not team or not W.CanConfigureLootTeam(team.key,name) then return false end
    if W.LootAdmin(name) then return true end
    name=name or W.player
    local before=W.LootRaidEnabled(team,raid) and W.LootGroupCount(team,raid) or 0
    local after=enabled and count or 0
    for i=math.min(before,after)+1,math.max(before,after) do
        local id=i==1 and raid or raid.."#"..i
        if not W.IsLootGroupLeader(team,id,name) then return false end
    end
    return true
end
local function CanChangeLayout(team,layout,name)
    for _,raid in ipairs(W.LootRaids) do
        local id=raid[1]
        if not W.CanChangeLootGroups(team,id,W.LootRaidEnabled(layout,id),W.LootGroupCount(layout,id),name) then return false end
    end
    return true
end
function W.LootEligibleMember(name)
    local member=W.roster[name];if not member then return false end
    if viewers[string.lower(member.rank)] then return true end
    local raiderIndex
    for _,r in pairs(W.roster) do if string.lower(r.rank)=="raider" and type(r.rankIndex)=="number" then raiderIndex=r.rankIndex end end
    return raiderIndex~=nil and type(member.rankIndex)=="number" and member.rankIndex<=raiderIndex or false
end
function W.LootRosterMember(name) return W.data~=nil and W.roster[name]~=nil end
local function Header(r)
    return type(r)=="table" and Text(r.id,200) and r.id~="" and Name(r.actor) and Text(r.rank,60)
        and Int(r.revision,1,1099511627776) and Int(r.updatedAt,1,GetServerTime()+300)
end
local function ValidGroupLeaders(leaders)
    if leaders==nil then return true end
    if not W.IsPublic(leaders) or type(leaders)~="table" then return false end
    for raid,leader in pairs(leaders) do if not W.LootRaid(raid) or leader~="" and not Name(leader) then return false end end
    return true
end
local function ValidLeaderList(list)
    if not W.IsPublic(list) or type(list)~="table" then return false end
    local count=0;for key in pairs(list) do count=count+1;if not Int(key,1,W.MAX_LOOT_LEADERS) then return false end end
    if count>W.MAX_LOOT_LEADERS then return false end
    local seen={};for i=1,count do local name=list[i];if not Name(name) or seen[name] then return false end;seen[name]=true end
    return true
end
local function ValidLeaderLists(r)
    if r.leaders~=nil and (not ValidLeaderList(r.leaders) or r.leader~=(r.leaders[1] or "")) then return false end
    if r.groupLeaderLists~=nil then
        if not W.IsPublic(r.groupLeaderLists) or type(r.groupLeaderLists)~="table" then return false end
        for raid,list in pairs(r.groupLeaderLists) do
            if not W.LootRaid(raid) or not ValidLeaderList(list) or not r.groupLeaders or r.groupLeaders[raid]~=(list[1] or "") then return false end
        end
    end
    return true
end
function W.ValidLootConfig(r)
    if not Header(r) then return false end
    if r.kind=="layout" then
        if not Text(r.baseID,200) or r.baseID=="" or not Text(r.grant,200) or r.grant==""
            or not r.enabled or r.leader~="" or r.leaders or r.groupLeaders or r.groupLeaderLists
            or not r.onyxiaGroups or not r.hyjalGroups or not r.barrowGroups then return false end
    elseif not W.DashboardAllowedRank(r.rank) or (r.kind~="team" and r.kind~="leader") then return false end
    return Text(r.key,160) and r.key~="" and Text(r.name,60) and r.name~="" and (r.leader=="" or Name(r.leader))
        and Int(r.mask,0,7) and type(r.enabled)=="boolean" and (r.kind~="leader" or Name(r.key))
        and (r.onyxiaGroups==nil or Int(r.onyxiaGroups,1,1)) and (r.hyjalGroups==nil or Int(r.hyjalGroups,1,2))
        and (r.barrowGroups==nil or Int(r.barrowGroups,1,4))
        and ValidGroupLeaders(r.groupLeaders)
        and ValidLeaderLists(r)
end
local function Authorized(r)
    if W.DashboardAllowedRank(r.rank) and r.grant=="admin" then return true end
    local data=Store();local grant=data and data.lootConfigs[r.grant]
    if not grant or not W.ValidLootConfig(grant) then return false end
    if grant.kind=="layout" then grant=LayoutTeam(grant,data) end
    return grant and grant.enabled and grant.updatedAt<=r.updatedAt and
        (grant.kind=="team" and grant.key==r.team and W.LootRaidEnabled(grant,r.raid) and W.IsLootGroupLeader(grant,r.raid,r.actor)
            or grant.kind=="leader" and grant.key==r.actor) or false
end
function W.ValidLootMember(r)
    return Header(r) and Text(r.team,160) and W.LootRaid(r.raid)~=nil and Name(r.member)
        and roles[r.role]==true and roles[r.offrole]==true and type(r.deleted)=="boolean" and Text(r.grant,200)
        and r.id==r.team..":"..r.raid..":"..r.member
end
function W.ValidLootSwap(r)
    return Header(r) and Text(r.team,160) and W.LootRaid(r.raid)~=nil and Name(r.member)
        and r.id==r.team..":"..r.raid..":"..r.member and Name(r.replacement) and r.replacement~=r.member
        and Int(r.slotRevision,1,r.revision-1) and Name(r.slotActor) and Text(r.grant,200)
        and type(r.deleted)=="boolean" and Int(r.expires,r.updatedAt+1,r.updatedAt+2592000)
        and (r.deleted or SwapDuration(r.expires-r.updatedAt))
end
 
 
function W.ValidLootParty(r)
    if not Header(r) or not Text(r.team,160) or r.team=="" or not Text(r.grant,200) or r.grant==""
        or not Text(r.slots,4040) then return false end
    local raid=W.LootRaid(r.raid)
    if not raid or r.id~=r.team..":"..r.raid or r.grant=="admin" and not W.DashboardAllowedRank(r.rank) then return false end
    local seen,count={},0
    for name in (r.slots..":"):gmatch("([^:]*):") do
        count=count+1
        if count>raid[3] then return false end
        if name~="" then
            if seen[name] or not Name(name) then return false end
            seen[name]=true
        end
    end
    return count==raid[3]
end
function W.ValidLootEvent(r)
    return Header(r) and Text(r.team,160) and W.LootRaid(r.raid)~=nil and Name(r.member)
        and (r.action=="award" or r.action=="remove" or r.action=="move") and Text(r.target,200)
        and (r.action=="award" and r.target=="" or r.action~="award" and r.target~="")
        and (r.spec=="main" or r.spec=="off") and Int(r.itemID,1,2147483647) and Text(r.item,400)
        and Int(r.date,1,GetServerTime()+300) and Text(r.reason,200) and Text(r.grant,200)
        and (r.action=="award" or r.reason~="")
end
local function CanMerge(data,r,bucket,valid,limit,live)
    if not data or not valid(r) then return false end
    if live and (not W.roster[r.actor] or W.roster[r.actor].rank~=r.rank) then return false end
    if live and bucket~="lootConfigs" and not Authorized(r) then return false end
    if live and bucket=="lootConfigs" then
        if r.kind=="layout" then
            local team=W.LootConfig(r.key)
            if not W.CanConfigureLootTeam(r.key,r.actor) or (team.baseID or team.id)~=r.baseID or not LayoutTeam(r,data) then return false end
             
            if r.grant~=r.baseID or not CanChangeLayout(team,r,r.actor) then return false end
        elseif not W.LootAdmin(r.actor) then return false end
    elseif live and (bucket=="lootMembers" or bucket=="lootSwaps" or bucket=="lootParties") then
        if not W.CanEditLootRoster(r.team,r.raid,r.actor) then return false end
    elseif live and not W.CanManageLootGroup(r.team,r.raid,r.actor) then return false end
    local old=data[bucket][r.id]
    if old then
        if (bucket~="lootMembers" and bucket~="lootSwaps" and bucket~="lootParties") or not Newer(r,old) then return false end
    elseif (W.SyncCount(bucket) or Count(data[bucket]))>=limit then return W.SyncFull(bucket) end
    return true
end
 
 
 
local function UpdatePoints(data,bucket,r)
    if bucket=="lootConfigs" then W.InvalidateLootTotals();return end
    if bucket~="lootEvents" or pointsData~=data then return end
    local base=W.LootRaid(r.raid).base
    local cache=pointsByRaid[base]
    if not cache then return end
    if r.action~="award" or cache.pending[r.id] then
        pointsByRaid[base]=nil
    elseif r.spec=="main" and Authorized(r) then
        local totals=cache.totals
        totals[r.member]=(totals[r.member] or 0)+1
    end
end
 
 
local function Append(index,key,r)
    local list=index[key] or {}
    list[#list+1]=r
    index[key]=list
end
local function IndexEvent(r)
    if Authorized(r) then Append(ledger.raids,W.LootRaid(r.raid).base,r) end
    ledger.audit=nil
end
local function Ledger(data)
    if not ledger or ledger.data~=data then
        ledger={data=data,raids={}}
        for _,r in pairs(data.lootEvents) do
            if W.ValidLootEvent(r) then IndexEvent(r) end
        end
    end
    return ledger
end
local function Merge(r,bucket,valid,limit,live,removed)
    local data=Store()
    if not CanMerge(data,r,bucket,valid,limit,live) then return false end
     
     
    if removed then
        if not CanMerge(data,removed,bucket,valid,limit,live) then return false end
        data[bucket][removed.id]=removed
        W.SyncChanged(bucket,removed.id)
    end
    data[bucket][r.id]=r;data.clock=math.max(data.clock or 0,r.revision)
     
    if bucket~="lootEvents" then W.lootRosterRevision=W.lootRosterRevision+1 end
    W.SyncChanged(bucket,r.id)
    UpdatePoints(data,bucket,r)
    if bucket=="lootEvents" then
        if ledger and ledger.data==data then IndexEvent(r) end
        if awardData==data then
            awardCache["raid:"..W.LootRaid(r.raid).base]=nil
            awardCache["group:"..r.team..":"..r.raid]=nil
        end
    else swapCache=nil end
    Changed(bucket,live);return true
end
 
 
local waitingData,waitingPlans
local function GrantLoaded(data,r)
    if r.grant=="admin" then return true end
    local grant=data.lootConfigs[r.grant]
    if not grant then return false end
    return grant.kind~="layout" or data.lootConfigs[grant.baseID] and data.lootConfigs[grant.grant]
end
 
 
function W.RaidScheduleAuthority(r,live)
    local data=Store()
    if not data or live and (not W.roster[r.actor] or W.roster[r.actor].rank~=r.rank) then return false end
    if not GrantLoaded(data,r) or live and not W.LootConfig(r.team) then return nil end
    local grant=data.lootConfigs[r.grant]
    if grant and grant.kind=="leader" or not Authorized(r) then return false end
    return not live or W.CanEditLootRoster(r.team,r.raid,r.actor)
end
function W.MergeLootConfig(r,live)
    if not Merge(r,"lootConfigs",W.ValidLootConfig,W.MAX_LOOT_CONFIGS,live) then return false end
    if waitingData==W.data then
        for id,pending in pairs(waitingPlans) do
            if GrantLoaded(W.data,pending.record) then
                waitingPlans[id]=nil
                W.MergeLootParty(pending.record,pending.live)
            end
        end
    end
    if W.RetryRaidSchedules then W.RetryRaidSchedules() end
    return true
end
function W.MergeLootMember(r,live) return Merge(r,"lootMembers",W.ValidLootMember,W.MAX_LOOT_MEMBERS,live) end
function W.MergeLootParty(r,live)
    if not W.ValidLootParty(r) or not Store() then return false end
    local data=W.data
    if not GrantLoaded(data,r) then
        if waitingData~=data then waitingData,waitingPlans=data,{} end
        local waiting=waitingPlans[r.id]
        if Newer(r,data.lootParties[r.id]) and (waiting and Newer(r,waiting.record) or not waiting and Count(waitingPlans)<W.MAX_LOOT_MEMBERS) then
            waitingPlans[r.id]={record=r,live=live}
        end
        return false
    end
    local grant=data.lootConfigs[r.grant]
    if grant and grant.kind=="leader" or not Authorized(r) then return false end
    return Merge(r,"lootParties",W.ValidLootParty,W.MAX_LOOT_MEMBERS,live)
end
function W.MergeLootSwap(r,live)
    if not W.ValidLootSwap(r) or r.expires<=GetServerTime() then return false end
    return Merge(r,"lootSwaps",W.ValidLootSwap,W.MAX_LOOT_MEMBERS,live)
end
function W.MergeLootEvent(r,live) return Merge(r,"lootEvents",W.ValidLootEvent,W.MAX_LOOT_EVENTS,live) end
local function List(bucket,valid)
    local data=Store();local list={}
    for _,r in pairs(data and data[bucket] or {}) do if valid(r) then list[#list+1]=r end end
    table.sort(list,function(a,b) return a.id<b.id end);return list
end
function W.LootConfigList() return List("lootConfigs",W.ValidLootConfig) end
function W.LootMemberList() return List("lootMembers",W.ValidLootMember) end
function W.LootPartyList() return List("lootParties",W.ValidLootParty) end
function W.LootSwapList()
    local data=Store();local now=GetServerTime()
    if not data then return {} end
    for key,r in pairs(data.lootSwaps) do
        if not W.ValidLootSwap(r) or r.expires<=now then data.lootSwaps[key]=nil;W.SyncChanged("lootSwaps",key) end
    end
    return List("lootSwaps",W.ValidLootSwap)
end
function W.LootEventList() return List("lootEvents",W.ValidLootEvent) end
local schemas={Config={"id","actor","rank","revision","updatedAt","kind","key","name","leader","mask","enabled"},
    Swap={"id","actor","rank","revision","updatedAt","team","raid","member","replacement","slotRevision","slotActor","expires","deleted","grant"},
    Member={"id","actor","rank","revision","updatedAt","team","raid","member","role","offrole","deleted","grant"},
    Party={"id","actor","rank","revision","updatedAt","team","raid","slots","grant"},
    Event={"id","actor","rank","revision","updatedAt","team","raid","member","action","target","spec","itemID","item","date","reason","grant"}}
local numbers={revision=true,updatedAt=true,mask=true,itemID=true,date=true,slotRevision=true,expires=true}
local bools={enabled=true,deleted=true}
local function PackLeaders(list)
    if list==nil then return "*" end
    local fields={};for _,name in ipairs(list) do fields[#fields+1]=name:gsub(",","%%2C") end;return table.concat(fields,",")
end
local function UnpackLeaders(value)
    local list={};if value=="" then return list end
    for name in (value..","):gmatch("(.-),") do list[#list+1]=name:gsub("%%2C",",") end;return list
end
for kind,schema in pairs(schemas) do
    W["SerializeLoot"..kind]=function(r)
        local fields={"@loot"..kind}
        for _,key in ipairs(schema) do fields[#fields+1]=(tostring(r[key]):gsub("%%","%%25"):gsub("|","%%7C")) end
        local multiple=kind=="Config" and (r.leaders~=nil or r.groupLeaderLists~=nil)
        if kind=="Config" and (r.onyxiaGroups~=nil or r.hyjalGroups~=nil or r.barrowGroups~=nil or r.groupLeaders~=nil or multiple) then
            for _,key in ipairs({"onyxiaGroups","hyjalGroups","barrowGroups"}) do fields[#fields+1]=tostring(r[key] or 1) end
        end
        if kind=="Config" and r.kind=="layout" then
            for _,key in ipairs({"baseID","grant"}) do fields[#fields+1]=(r[key]:gsub("%%","%%25"):gsub("|","%%7C")) end
        end
        if kind=="Config" and (r.groupLeaders~=nil or multiple) then
            for _,raid in ipairs(W.LootRaidGroups(nil,true)) do local name=r.groupLeaders and r.groupLeaders[raid[1]];fields[#fields+1]=name==nil and "*" or name end
        end
        if multiple then
            fields[#fields+1]=PackLeaders(r.leaders)
            for _,raid in ipairs(W.LootRaidGroups(nil,true)) do fields[#fields+1]=PackLeaders(r.groupLeaderLists and r.groupLeaderLists[raid[1]]) end
        end
        return table.concat(fields,"|")
    end
    W["DeserializeLoot"..kind]=function(text)
        if type(text)~="string" then return end
        local fields={};for v in (text.."|"):gmatch("(.-)|") do fields[#fields+1]=v end
        local multiple=kind=="Config" and #fields==#schema+19
        local leaders=kind=="Config" and (#fields==#schema+11 or multiple)
        local layout=kind=="Config" and #fields==#schema+6
        local extended=kind=="Config" and (#fields==#schema+4 or leaders or layout)
        if (#fields~=#schema+1 and not extended) or fields[1]~="@loot"..kind then return end
        local r={}
        for i,key in ipairs(schema) do
            local value=fields[i+1]:gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end)
            if numbers[key] then value=tonumber(value) elseif bools[key] then if value~="true" and value~="false" then return end;value=value=="true" end
            r[key]=value
        end
        if layout then
            if r.kind~="layout" then return end
            for i,key in ipairs({"baseID","grant"}) do
                r[key]=fields[#schema+4+i]:gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end)
            end
        end
        if extended then
            for i,key in ipairs({"onyxiaGroups","hyjalGroups","barrowGroups"}) do
                r[key]=tonumber(fields[#schema+1+i]);if r[key]==nil then return end
            end
        end
        if leaders then
            r.groupLeaders={}
            for i,raid in ipairs(W.LootRaidGroups(nil,true)) do local value=fields[#schema+4+i];if value~="*" then r.groupLeaders[raid[1]]=value end end
        end
        if multiple then
            local value=fields[#schema+12];if value~="*" then r.leaders=UnpackLeaders(value) end
            r.groupLeaderLists={}
            for i,raid in ipairs(W.LootRaidGroups(nil,true)) do local names=fields[#schema+12+i];if names~="*" then r.groupLeaderLists[raid[1]]=UnpackLeaders(names) end end
        end
        if W["ValidLoot"..kind](r) then return r end
    end
end
local function Base(id)
    local data=Store();if not data or not W.roster[W.player] then return end
    data.lootSerial=(tonumber(data.lootSerial) or 0)+1
    return {id=id or W.player..":"..GetServerTime()..":"..data.lootSerial,actor=W.player,rank=W.roster[W.player].rank,
        revision=(data.clock or 0)+1,updatedAt=GetServerTime()}
end
local function Grant(team,raid)
    if W.LootAdmin() then return "admin" end
    if W.IsLootGroupLeader(team,raid,W.player) then return team.id end
    return ""
end
function W.SaveLootTeam(teamID,name,leader,mask,enabled,groups,groupLeaders,teamLeaders,groupLeaderLists)
    local previous=teamID and W.LootConfig(teamID)
    local admin=W.LootAdmin()
    if not admin and (not previous or not W.CanConfigureLootTeam(teamID) or enabled==false
        or leader~=previous.leader or groupLeaders~=nil or teamLeaders~=nil or groupLeaderLists~=nil) then
        return false,"You cannot make that team change."
    end
    name=W.Clean(name or "",60);leader=leader~="" and W.Normalize(leader) or ""
    local retained=false;for _,value in ipairs(W.LootDefaultLeaders(previous)) do if value==leader then retained=true end end
    if name=="" or not leader or leader~="" and not W.LootEligibleMember(leader) and not retained or not Int(mask,0,7) then return false,"Choose a name, an eligible raid leader and raids." end
    if teamID and (not previous or not previous.enabled) then return false,"That team is unavailable." end
    groups=groups or teamID and W.LootConfig(teamID) or {}
    if type(groups)~="table" then return false,"Choose valid raid group counts." end
    local r=Base();r.kind="team";r.key=teamID or r.id;r.name=name;r.leader=leader;r.mask=mask;r.enabled=enabled~=false
    for _,raid in ipairs(W.LootRaids) do
        local key=raid[1].."Groups";r[key]=groups[key] or 1
        if not Int(r[key],1,40/raid[3]) then return false,"That raid group count exceeds the allowed limit." end
    end
    if not admin then
        r.kind="layout";r.leader="";r.baseID=previous.baseID or previous.id
        r.grant=r.baseID
        if not CanChangeLayout(previous,r) then return false,"You cannot change another leader's raid group." end
        if not W.MergeLootConfig(r,true) then return false,"The team could not be saved." end
        W.BroadcastLootConfig(r);return true,r.key
    end
    local leaders=groupLeaders or previous and previous.groupLeaders
    if not ValidGroupLeaders(leaders) then return false,"Choose valid Raid Leaders for the numbered groups." end
    if leaders then r.groupLeaders={};for raid,value in pairs(leaders) do r.groupLeaders[raid]=value end end
    local defaults=teamLeaders
    if defaults==nil and previous and previous.leader==leader then defaults=previous.leaders end
    if defaults~=nil then
        if not ValidLeaderList(defaults) then return false,"Choose a valid list of Raid Leaders." end
        r.leaders={};for i,value in ipairs(defaults) do r.leaders[i]=value end;r.leader=r.leaders[1] or ""
    end
    local lists=groupLeaderLists or previous and previous.groupLeaderLists
    if lists~=nil then
        if type(lists)~="table" then return false,"Choose valid group Raid Leaders." end
        r.groupLeaderLists={};r.groupLeaders=r.groupLeaders or {}
        for raid,list in pairs(lists) do
            if not W.LootRaid(raid) or not ValidLeaderList(list) then return false,"Choose valid group Raid Leaders." end
            r.groupLeaderLists[raid]={};for i,value in ipairs(list) do r.groupLeaderLists[raid][i]=value end
            r.groupLeaders[raid]=list[1] or ""
        end
    end
    if not W.MergeLootConfig(r,true) then return false,"The team could not be saved." end
    W.BroadcastLootConfig(r);return true,r.key
end
function W.RenameLootTeam(teamID,name)
    if not W.CanConfigureLootTeam(teamID) then return false,"You cannot rename this team." end
    local team=W.LootConfig(teamID)
    if not team or not team.enabled then return false,"That team is unavailable." end
    return W.SaveLootTeam(team.key,name,team.leader,team.mask,true)
end
function W.DeleteLootTeam(teamID)
    if not W.LootAdmin() then return false,"Only Warchief and Chieftain can manage teams." end
    local team=W.LootConfig(teamID)
    if not team or not team.enabled then return false,"That team is unavailable." end
    return W.SaveLootTeam(team.key,team.name,team.leader,team.mask,false)
end
function W.SetLootGroupCount(teamID,raidID,count)
    local team=W.LootConfig(teamID);local raid=W.LootRaid(raidID)
    if not team or not raid or raid.group~=1 or not Int(count,1,raid.maxGroups) then return false,"Choose a valid number of raid groups." end
    local groups={};for _,r in ipairs(W.LootRaids) do groups[r[1].."Groups"]=W.LootGroupCount(team,r[1]) end
    groups[raid.base.."Groups"]=count
    return W.SaveLootTeam(team.key,team.name,team.leader,team.mask,team.enabled,groups)
end
function W.SetLootGroupLeader(teamID,raid,name)
    if not W.LootAdmin() then return false,"Only Warchief and Chieftain can assign Raid Leaders." end
    local team=W.LootConfig(teamID)
    if not W.LootRaidEnabled(team,raid) then return false,"Enable this numbered raid group first." end
    if name~=nil and name~="" then
        name=W.Normalize(name)
        if not name or not W.LootEligibleMember(name) then return false,"Choose a guild member ranked Raider or above." end
    end
    local leaders={};for key,value in pairs(team.groupLeaders or {}) do leaders[key]=value end
    leaders[raid]=name
    local lists
    if team.groupLeaderLists then lists={};for key,value in pairs(team.groupLeaderLists) do if key~=raid then lists[key]=value end end end
    return W.SaveLootTeam(team.key,team.name,team.leader,team.mask,team.enabled,nil,leaders,nil,lists)
end
local function LeaderSelections(names,existing)
    if not ValidLeaderList(names) then return nil,"Select up to "..W.MAX_LOOT_LEADERS.." different Raid Leaders." end
    local old={};for _,name in ipairs(existing) do old[name]=true end
    for _,name in ipairs(names) do if not old[name] and not W.LootEligibleMember(name) then return nil,"Choose guild members ranked Raider or above." end end
    return names
end
function W.SetLootTeamLeaders(teamID,names)
    if not W.LootAdmin() then return false,"Only Warchief and Chieftain can assign Raid Leaders." end
    local team=W.LootConfig(teamID);if not team then return false,"This team is unavailable." end
    local list,message=LeaderSelections(names,W.LootDefaultLeaders(team));if not list then return false,message end
    return W.SaveLootTeam(team.key,team.name,list[1] or "",team.mask,team.enabled,nil,nil,list)
end
function W.SetLootGroupLeaders(teamID,raid,names)
    if not W.LootAdmin() then return false,"Only Warchief and Chieftain can assign Raid Leaders." end
    local team=W.LootConfig(teamID);if not W.LootRaidEnabled(team,raid) then return false,"Enable this numbered raid group first." end
    local list,message=LeaderSelections(names,W.LootGroupLeaders(team,raid));if not list then return false,message end
    local lists={};for key,value in pairs(team.groupLeaderLists or {}) do lists[key]=value end;lists[raid]=list
    return W.SaveLootTeam(team.key,team.name,team.leader,team.mask,team.enabled,nil,nil,nil,lists)
end
function W.SetLootLeader(name,enabled)
    if not W.LootAdmin() then return false,"Only Warchief and Chieftain can manage raid leaders." end
    name=W.Normalize(name);if not name or enabled and not W.LootEligibleMember(name) then return false,"Choose a guild member ranked Raider or above." end
    local r=Base();r.kind="leader";r.key=name;r.name=W.DisplayName(name);r.leader=name;r.mask=0;r.enabled=enabled==true
    if not W.MergeLootConfig(r,true) then return false,"The raid leader list could not be saved." end
    W.BroadcastLootConfig(r);return true
end
 
 
local function PermanentSlot(data,key)
    local r=data.lootMembers[key]
    if W.ValidLootMember(r) and not r.deleted and Authorized(r) then return r end
end
local function SwapIndex()
    local data=Store();local now=GetServerTime()
    if swapCache and swapCache.data==data and (not swapCache.expires or now<swapCache.expires) then return swapCache end
    local index={data=data,outgoing={},incoming={}}
    swapCache=index
    if not data or not next(data.lootSwaps) then return index end
    local swaps=W.LootSwapList()
    table.sort(swaps,Newer)
    for _,s in ipairs(swaps) do
        local key=s.team..":"..s.raid..":"..s.replacement
        local slot=PermanentSlot(data,s.id)
        if not s.deleted and slot and slot.revision==s.slotRevision and slot.actor==s.slotActor
            and not index.incoming[key] and not PermanentSlot(data,key) and Authorized(s)
            and W.LootRaidEnabled(W.LootConfig(s.team),s.raid) then
            local sub={id=key,team=s.team,raid=s.raid,member=s.replacement,role=slot.role,offrole=slot.offrole,swap=s}
            index.outgoing[s.id]=sub;index.incoming[key]=sub
            index.expires=math.min(index.expires or s.expires,s.expires)
        end
    end
    return index
end
C_Timer.NewTicker(1,function()
    if swapCache and swapCache.data==W.data and swapCache.expires and GetServerTime()>=swapCache.expires then
        swapCache=nil;Changed()
    end
end)
local function MemberRecord(team,raid,name,role,offrole,deleted)
    local r=Base(team.key..":"..raid..":"..name)
    r.team=team.key;r.raid=raid;r.member=name;r.role=role;r.offrole=offrole;r.deleted=deleted==true;r.grant=Grant(team,raid)
    return r
end
local function SeatOwner(row)
    return row.swap and row.swap.member or row.member
end
function W.LootPartySeats(team,raid,members)
    local definition=W.LootRaid(raid)
    if not definition or not W.CanEditLootRoster(team,raid) then return end
    members=members or W.LootMembers(team,raid)
    local seats={size=definition[3],count=#members,reserved={}}
    local available,owners={},{}
    for _,row in ipairs(members) do
        local owner=SeatOwner(row)
        available[owner]=row
        owners[#owners+1]=owner
    end
    local plan=W.data.lootParties[team..":"..raid]
    if plan and W.ValidLootParty(plan) and Authorized(plan) then
        local index=0
        for name in (plan.slots..":"):gmatch("([^:]*):") do
            index=index+1
            seats[index],available[name]=available[name],nil
            if name~="" and not seats[index] then
                local r=W.data.lootMembers[plan.id..":"..name]
                if not r or not r.deleted then seats.reserved[index]=name end
            end
        end
    end
     
     
    table.sort(owners)
    local index=1
    for _,name in ipairs(owners) do
        if available[name] then
            while seats[index] or seats.reserved[index] do index=index+1 end
            if index>seats.size then break end
            seats[index]=available[name]
        end
    end
    return seats
end
local function SaveSeats(team,raid,seats)
    local slots={}
    for i=1,seats.size do slots[i]=seats[i] and SeatOwner(seats[i]) or seats.reserved[i] or "" end
    local r=Base(team..":"..raid)
    r.team=team;r.raid=raid;r.grant=Grant(W.LootConfig(team),raid)
    r.slots=table.concat(slots,":")
    if not W.MergeLootParty(r,true) then return false end
    W.BroadcastLootParty(r)
    return true
end
function W.MoveLootSeat(team,raid,source,target,expectedSource,expectedTarget)
    local seats=W.LootPartySeats(team,raid)
    if not seats then return false,"Select a raid group you lead." end
    if next(seats.reserved) then W.RequestLootSync();return false,"Waiting for missing roster entries before moving players." end
    if seats.count>seats.size then return false,"Resolve the extra players in Edit roster first." end
    if not Int(source,1,seats.size) or not Int(target,1,seats.size) or source==target or not seats[source] then
        return false,"Choose a player and a different seat."
    end
    if expectedSource and (seats[source].member~=expectedSource or (seats[target] and seats[target].member)~=expectedTarget) then
        return false,"The roster changed. Choose the seats again."
    end
    local member,other=seats[source].member,seats[target] and seats[target].member
    seats[source],seats[target]=seats[target],seats[source]
    if not SaveSeats(team,raid,seats) then return false,"Could not save the party change." end
    if math.ceil(source/5)==math.ceil(target/5) then return true,"Seat order saved. WoW controls the order within each live party." end
    local message=other and ("Swapped "..W.DisplayName(member).." and "..W.DisplayName(other)) or
        ("Moved "..W.DisplayName(member).." to Party "..math.ceil(target/5))
    return true,message..". Use Assign Groups to apply the plan in game."
end
local function UpdateSeat(seats,member,added,team,raid)
    if not seats or seats.count>seats.size then return end
    for i=1,seats.size do
        if member and seats[i] and SeatOwner(seats[i])==member or not member and not seats[i] and not seats.reserved[i] then
            seats[i]=added
            return SaveSeats(team,raid,seats)
        end
    end
end
function W.StartLootSwap(teamID,raid,member,replacement,seconds)
    if not W.CanEditLootRoster(teamID,raid) then return false,"You cannot edit this raid group." end
    if not SwapDuration(seconds) then return false,"Choose a swap duration." end
    member=W.Normalize(member);replacement=W.Normalize(replacement)
    if not member or not replacement or replacement==member then return false,"Enter a different player's name." end
    local data=Store();local slot=PermanentSlot(data,teamID..":"..raid..":"..member)
    local index=SwapIndex()
    if not slot or index.outgoing[slot.id] then return false,"This roster spot is no longer available." end
    local key=teamID..":"..raid..":"..replacement
    if PermanentSlot(data,key) or index.incoming[key] then return false,"That player is already in this raid group." end
    if seconds=="permanent" then
        local team=W.LootConfig(teamID)
        local seats=W.LootPartySeats(teamID,raid)
        local removed=MemberRecord(team,raid,member,slot.role,slot.offrole,true)
        local added=MemberRecord(team,raid,replacement,slot.role,slot.offrole,false)
        if not Merge(added,"lootMembers",W.ValidLootMember,W.MAX_LOOT_MEMBERS,true,removed) then
            return false,"Could not save the permanent swap. The roster is unchanged."
        end
        W.BroadcastLootMember(removed);W.BroadcastLootMember(added)
        UpdateSeat(seats,member,added,teamID,raid)
        return true,"Permanent swap saved."
    end
    local r=Base(slot.id)
    r.team=teamID;r.raid=raid;r.member=member;r.replacement=replacement
    r.slotRevision=slot.revision;r.slotActor=slot.actor;r.expires=r.updatedAt+seconds
    r.deleted=false;r.grant=Grant(W.LootConfig(teamID),raid)
    if not W.MergeLootSwap(r,true) then return false,"Could not save the swap." end
    W.BroadcastLootSwap(r);return true,"Temporary swap saved."
end
function W.EndLootSwap(s)
    if not W.ValidLootSwap(s) or not W.CanEditLootRoster(s.team,s.raid) then return false,"You cannot edit this raid group." end
    local current=SwapIndex().outgoing[s.id]
    if not current or current.swap~=s then return false,"This swap has already ended or changed." end
     
    local r=Base(s.id)
    for _,k in ipairs({"team","raid","member","replacement","slotRevision","slotActor","expires"}) do r[k]=s[k] end
    r.deleted=true;r.grant=Grant(W.LootConfig(s.team),s.raid)
    if not W.MergeLootSwap(r,true) then return false,"Could not end the swap." end
    W.BroadcastLootSwap(r);return true,"Original player restored."
end
 
 
 
local function RosterIndex()
    local index=SwapIndex()
    if index.groups then return index end
    local groups,players={},{}
    index.groups,index.players=groups,players
    if not index.data then return index end
    for id,r in pairs(index.data.lootMembers) do
        if W.ValidLootMember(r) and r.id==id and not r.deleted and Authorized(r) then
            local row=index.outgoing[id] or r
            local key=r.team..":"..r.raid
            Append(groups,key,row)
            Append(players,row.member,row)
        end
    end
    return index
end
local function MemberOrder(a,b) return a.member<b.member end
function W.LootMembers(team,raid)
    local list={}
    if not team or not raid then return list end
    local group=RosterIndex().groups[team..":"..raid]
    if not group then return list end
    if not group.sorted then table.sort(group,MemberOrder);group.sorted=true end
     
    for i,row in ipairs(group) do list[i]=row end
    return list
end
function W.LootRosterEntry(team,raid,member)
    local data=Store()
    if not data or not member or not W.LootRaidEnabled(W.LootConfig(team),raid) then return end
    local key=team..":"..raid..":"..member
    local index=SwapIndex()
    if not index.outgoing[key] then return index.incoming[key] or PermanentSlot(data,key) end
end
function W.CanViewLootProfile(team,raid,member)
    if not W.CanViewLoot() or not W.LootRosterEntry(team,raid,member) then return false end
    return member==W.player or W.CanManageLootGroup(team,raid)
end
function W.LootHasMember(team,name)
    for _,r in ipairs(RosterIndex().players[name] or {}) do if r.team==team then return true end end
    return false
end
function W.LootPlayerRaids(name)
    name=name or W.player
    local order,list={},{}
    local memberships=RosterIndex().players[name]
    if not memberships then return list end
    for i,raid in ipairs(W.LootRaidGroups(nil,true)) do order[raid[1]]=i end
    for _,member in ipairs(memberships) do
        local team=W.LootConfig(member.team)
        if W.LootRaidEnabled(team,member.raid) then
            list[#list+1]={team=team.key,teamName=team.name,raid=member.raid,member=name,points=W.LootPoints(team.key,member.raid,name)}
        end
    end
    table.sort(list,function(a,b)
        if a.teamName~=b.teamName then return a.teamName<b.teamName end
        if a.team~=b.team then return a.team<b.team end
        return order[a.raid]<order[b.raid]
    end)
    return list
end
function W.SaveLootMember(teamID,raid,name,role,offrole,deleted)
    local team=W.LootConfig(teamID);name=W.Normalize(name)
    if not W.CanEditLootRoster(teamID,raid) then return false,"You cannot manage this raid team." end
    if not name then return false,"Choose a current guild member." end
    local key=teamID..":"..raid..":"..name
    local index=SwapIndex()
    if index.outgoing[key] or index.incoming[key] then return false,"End the temporary swap before changing this spot." end
    local members=W.LootMembers(teamID,raid);local exists=false
    for _,r in ipairs(members) do if r.member==name then exists=true end end
    if not deleted and not exists and not W.LootRosterMember(name) then return false,"Choose a current guild member." end
    if not deleted and not exists and #members>=W.LootRaid(raid)[3] then return false,"This raid team is full." end
    local seats
     
     
    if deleted and exists or not deleted and not exists and #members>0 and
        (W.data.lootParties[teamID..":"..raid] or name<members[#members].member or next(index.outgoing)) then
        seats=W.LootPartySeats(teamID,raid,members)
        if not deleted and next(seats.reserved) then W.RequestLootSync();return false,"Waiting for missing roster entries before adding someone." end
    end
    local r=MemberRecord(team,raid,name,role,offrole,deleted)
    if not W.MergeLootMember(r,true) then return false,"The player could not be saved." end
    W.BroadcastLootMember(r)
    if seats then
        if deleted then UpdateSeat(seats,name,nil,teamID,raid)
        else UpdateSeat(seats,nil,r,teamID,raid) end
    end
    return true
end
local function ImportName(line)
    line=W.Trim(line:gsub("\239\187\191",""):gsub("\194\160"," "))
    if line=="" or line:find("%-%-%-") and line:gsub("[|:%-%s]","")=="" then return end
    line=W.Trim(line:gsub("^|",""):gsub("|$",""))
    if line:find("|",1,true) then return line,"format" end
    line=line:gsub("^[-+*]%s+",""):gsub("^%d+[.)]%s+","")
    for _=1,2 do
        line=W.Trim(line:gsub("^%*%*(.-)%*%*$","%1"):gsub("^__(.-)__$","%1")
            :gsub("^%*(.-)%*$","%1"):gsub("^_(.-)_$","%1"):gsub("^`(.-)`$","%1"))
    end
    line=line:gsub("%s+"," ")
    local lower=string.lower(line)
    if lower=="" or lower=="name" or lower=="names" or lower=="player" or lower=="players" or lower=="player name" or lower=="character" then return end
    return line
end
function W.PreviewLootImport(teamID,raid,text)
    local team=W.LootConfig(teamID)
    if not W.CanEditLootRoster(teamID,raid) then return nil,"You cannot import into this raid group." end
    if not W.IsPublic(text) or type(text)~="string" or #text>32768 then return nil,"That pasted list is too long. Import up to 200 names at a time." end
    local report={rows={},ready=0,existing=0,duplicate=0,unknown=0,ineligible=0,full=0,invalid=0,added=0,failed=0}
    local index,seen,existing={},{},{}
    for name in pairs(W.roster) do
        local label=string.lower(W.DisplayName(name)):gsub("%s+"," ")
        if index[label]~=nil then if index[label]~=name then index[label]=false end else index[label]=name end
    end
    local members=W.LootMembers(teamID,raid);local used=#members;local capacity=W.LootRaid(raid)[3]
    for _,r in ipairs(members) do existing[r.member]=true;if r.swap then existing[r.swap.member]=true end end
    for line in (text:gsub("\r\n","\n"):gsub("\r","\n").."\n"):gmatch("(.-)\n") do
        local label,problem=ImportName(line)
        if label then
            if #report.rows>=200 then return nil,"Import at most 200 player names at a time." end
            local canonical=W.Normalize(label)
            if not canonical or not W.roster[canonical] then canonical=index[string.lower(label)] end
            local key=canonical or string.lower(label)
            local status
            if problem or #label>100 then status="invalid"
            elseif seen[key] then status="duplicate"
            elseif not canonical then status="unknown"
            elseif existing[canonical] then status="existing"
            elseif used+report.ready>=capacity then status="full"
            else status="ready" end
            seen[key]=true
            report[status]=report[status]+1
            report.rows[#report.rows+1]={name=canonical or "",label=canonical and W.DisplayName(canonical) or label,status=status}
        end
    end
    return report
end
function W.ImportLootMembers(teamID,raid,text,expectedGuild)
    if expectedGuild~=W.guildKey then return false,"Your guild changed. Reopen the import window." end
    local report,message=W.PreviewLootImport(teamID,raid,text)
    if not report then return false,message end
    if report.ready==0 then return false,"There are no new eligible players to import.",report end
    for _,row in ipairs(report.rows) do
        if row.status=="ready" then
            local ok,reason
            if expectedGuild~=W.guildKey then reason="Your guild changed."
            else ok,reason=W.SaveLootMember(teamID,raid,row.name,"ranged","ranged",false) end
            report.ready=report.ready-1
            if ok then row.status="added";report.added=report.added+1
            else row.status="failed";row.detail=reason;report.failed=report.failed+1 end
        end
    end
    local skipped=#report.rows-report.added
    return report.added>0,"Added "..report.added.." player"..(report.added==1 and "" or "s")..(skipped>0 and "; "..skipped.." skipped." or "."),report
end
local function CorrectionMatchesAward(r,data)
    local original=data.lootEvents[r.target]
    return type(original)=="table" and original.action=="award" and original.team==r.team and original.raid==r.raid
end
local function Awards(team,raid,member)
    local selected=W.LootRaid(raid);if not selected then return {} end
    local data=Store();if not data then return {} end
    if awardData~=data then awardData,awardCache=data,{} end
    local cacheKey=team and "group:"..team..":"..raid or "raid:"..selected.base
    if awardCache[cacheKey] then
        local list={};for _,r in ipairs(awardCache[cacheKey]) do if not member or r.member==member then list[#list+1]=r end end;return list
    end
    local awards,changes,missing={},{},{}
    for _,r in ipairs(Ledger(data).raids[selected.base] or {}) do
        if not team or r.team==team and r.raid==raid then
            if r.action=="award" then awards[r.id]=r
            elseif not data.lootEvents[r.target] then missing[r.target]=true
            elseif CorrectionMatchesAward(r,data) and Newer(r,changes[r.target]) then changes[r.target]=r end
        end
    end
    local list,totals={},{}
    for id,r in pairs(awards) do
        local change=changes[id];local owner=change and change.member or r.member
        if not change or change.action~="remove" then
            list[#list+1]={id=id,member=owner,spec=r.spec,item=r.item,itemID=r.itemID,date=r.date,actor=r.actor,change=change,record=r}
            if r.spec=="main" then totals[owner]=(totals[owner] or 0)+1 end
        end
    end
    table.sort(list,function(a,b) if a.date~=b.date then return a.date>b.date end;return a.id>b.id end)
    awardCache[cacheKey]=list
    if not team then
        if pointsData~=data then pointsData,pointsByRaid=data,{} end
        pointsByRaid[selected.base]={totals=totals,pending=missing}
    end
    if not member then return list end
    local filtered={};for _,r in ipairs(list) do if r.member==member then filtered[#filtered+1]=r end end;return filtered
end
function W.LootAwards(team,raid,member)
    if not team then return {} end
    return Awards(team,raid,member)
end
function W.LootRaidAwards(raid,member) return Awards(nil,raid,member) end
function W.LootPoints(team,raid,member)
    local selected=W.LootRaid(raid);local data=Store();if not selected or not data then return 0 end
    if pointsData~=data or not pointsByRaid[selected.base] then Awards(nil,raid) end
    local totals=pointsByRaid[selected.base].totals
    if member then return totals[member] or 0 end
    local points=0;for _,value in pairs(totals) do points=points+value end;return points
end
local function AuditIndex(data)
    local book=Ledger(data)
    if book.audit then return book.audit end
    local audit={all={},players={},teams={}}
    for _,events in pairs(book.raids) do
        for _,r in ipairs(events) do
            if r.action=="award" or CorrectionMatchesAward(r,data) then audit.all[#audit.all+1]=r end
        end
    end
    table.sort(audit.all,function(a,b) if a.updatedAt~=b.updatedAt then return a.updatedAt>b.updatedAt end;return Newer(a,b) end)
    for _,r in ipairs(audit.all) do
        Append(audit.teams,r.team,r)
        Append(audit.players,r.member,r)
        local original=r.action~="award" and data.lootEvents[r.target]
        if original and original.member and original.member~=r.member then Append(audit.players,original.member,r) end
    end
    book.audit=audit
    return audit
end
function W.LootAudit(team,raid,member)
    local list={};local data=Store()
    if not data then return list end
    local audit=AuditIndex(data)
    local records=audit.all
    if member then records=audit.players[member] elseif team then records=audit.teams[team] end
    for _,r in ipairs(records or {}) do
        if (not team or r.team==team) and (not raid or r.raid==raid) then list[#list+1]=r end
    end
    return list
end
function W.LootRaidAudit(raid,member)
    local selected=W.LootRaid(raid);if not selected then return {} end
    local list={}
    for _,r in ipairs(W.LootAudit(nil,nil,member)) do if W.LootRaid(r.raid).base==selected.base then list[#list+1]=r end end
    return list
end
 
 
local function PendingWinner(delivery,team,raid,member)
    if not delivery then return false end
    local session,current=W.LootTrackingState()
    return session and not session.simulation and session.team==team and session.raid==raid
        and current==delivery and current.status=="pending" and current.winner==member
        and (current.direct or current.eligible[member]~=nil)
end
function W.RecordLootAward(teamID,raid,member,spec,item,itemID,stamp,reason,id,delivery)
    local team=W.LootConfig(teamID);member=W.Normalize(member)
    if not W.CanManageLootGroup(teamID,raid) or not W.LootRaidEnabled(team,raid) then return false,"You cannot allocate loot for this raid team." end
    local found=false;for _,r in ipairs(W.LootMembers(teamID,raid)) do if r.member==member then found=true end end
    if not found and not (PendingWinner(delivery,teamID,raid,member) and delivery.drop.itemID==itemID
        and delivery.drop.link==item and delivery.spec==spec and not delivery.drop.awardID) then
        return false,"Add the player to this raid team first."
    end
    local r=Base(id);r.team=teamID;r.raid=raid;r.member=member;r.action="award";r.target="";r.spec=spec
    r.item=item;r.itemID=itemID;r.date=stamp;r.reason=W.Clean(reason or "",200);r.grant=Grant(team,raid)
    if not W.MergeLootEvent(r,true) then return false,"The loot record is invalid, already recorded, or storage is full." end
    W.BroadcastLootEvent(r);return true,r.id
end
function W.ChangeLootAward(id,action,member,reason,delivery)
    local data=Store();local original=data and data.lootEvents[id]
    if not original or original.action~="award" or not W.CanManageLootGroup(original.team,original.raid) then return false,"You cannot change this loot record." end
    reason=W.Clean(reason or "",200);if reason=="" then return false,"Enter a reason for this correction." end
    local current
    for _,r in ipairs(W.LootAwards(original.team,original.raid)) do if r.id==id then current=r end end
    if not current then return false,"This allocation has already been removed." end
    if action=="move" then
        member=W.Normalize(member);local found=false
        for _,r in ipairs(W.LootMembers(original.team,original.raid)) do if r.member==member then found=true end end
        if not found then found=PendingWinner(delivery,original.team,original.raid,member) and delivery.drop.awardID==id end
        if not found or member==current.member then return false,"Choose another member of this raid team." end
    elseif action=="remove" then member=current.member else return false,"Choose remove or move." end
    local r=Base();for _,key in ipairs({"team","raid","spec","item","itemID","date"}) do r[key]=original[key] end
    r.member=member;r.action=action;r.target=id;r.reason=reason;r.grant=Grant(W.LootConfig(r.team),r.raid)
    if not W.MergeLootEvent(r,true) then return false,"The correction could not be saved." end
    W.BroadcastLootEvent(r);return true
end
function W.LootDate(text)
    local y,m,d=text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$");y,m,d=tonumber(y),tonumber(m),tonumber(d)
    if not y or m<1 or m>12 or d<1 or d>31 or y<2004 or y>2100 then return end
    local stamp=time({year=y,month=m,day=d,hour=12,min=0,sec=0})
    if stamp and date("%Y-%m-%d",stamp)==text and stamp<=GetServerTime()+43200 then return math.min(stamp,GetServerTime()) end
end
