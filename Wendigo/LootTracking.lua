local _,W=...
local session,roll,prompted,serial=nil,nil,nil,0
local function Call(fn,...) if type(fn)=="function" then local ok,a,b,c,d,e,f,g,h=pcall(fn,...);if ok then return a,b,c,d,e,f,g,h end end end
local function Public(v,kind) return W.IsPublic(v) and type(v)==kind end
local function Refresh()
    if W.RefreshLootTrackingUI then W.RefreshLootTrackingUI() end
    if W.RefreshLootBanner then W.RefreshLootBanner() end
    if W.RefreshGuildDashboard and (not roll or roll.status~="rolling" or not roll.homeShown) then
        if roll then roll.homeShown=true end
        W.RefreshGuildDashboard()
    end
end
local function ActiveRaid()
    local inRaid=Call(IsInRaid);local leader=Call(UnitIsGroupLeader,"player")
    local inside,kind=Call(IsInInstance)
    if not Public(inRaid,"boolean") or not inRaid or not Public(leader,"boolean") or not leader
        or not Public(inside,"boolean") or not inside or not Public(kind,"string") or kind~="raid" then return end
    local method,partyIndex,raidIndex=Call(GetLootMethod)
    if W.IsPublic(method) and method==nil and C_PartyInfo then method,partyIndex,raidIndex=Call(C_PartyInfo.GetLootMethod) end
    if not W.IsPublic(method) or method==nil or (method~="master" and method~=(Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter)) then return end
    local unit
    if Public(raidIndex,"number") and raidIndex>0 then unit="raid"..raidIndex
    elseif Public(partyIndex,"number") and partyIndex==0 then unit="player" end
    if not unit or not W.player or Call(W.UnitName,unit)~=W.player then return end
    local name=Call(GetInstanceInfo)
    if not Public(name,"string") then return end
    local lower=string.lower(name)
    for _,def in ipairs(W.LootRaids) do
        if lower:find(def[1],1,true) then return def[1],name end
    end
end
function W.LootTrackingContext()
    local raidID,name=ActiveRaid()
    if not raidID then return end
    local teams={}
    for _,team in ipairs(W.LootTeams(nil,true)) do
        if W.LootRaidEnabled(team,raidID) then
            for _,raid in ipairs(W.LootRaidGroups(team)) do
                if raidID==raid.base and W.CanManageLootGroup(team.key,raid[1]) then teams[#teams+1]={team=team,raid=raid} end
            end
        end
    end
    return #teams>0 and teams or nil,name
end

 
local function PresentRaiders()
    local present={}
    local count=Call(GetNumGroupMembers)
    if not Public(count,"number") or count<1 or count>40 or count%1~=0 then return present end
    for i=1,count do
        local unit="raid"..i
        local key=W.LootRaidMemberKey(Call(GetRaidRosterInfo,i)) or W.LootRaidMemberKey(Call(W.UnitName,unit))
            or W.LootRaidMemberKey(Call(UnitName,unit))
        if key then present[key]=true end
    end
    return present
end
local function ScheduledNow(context,now)
    if not Public(now,"number") then return false end
    for _,event in ipairs(W.RaidSchedules(context.team.key,context.raid[1],true)) do
        local start=event.start
        if event.weekly and event.inviteAt>now then start=event.previousStart end
        if start and now>=start-event.inviteMinutes*60 and now<start+4*3600 then return true end
    end
    return false
end
function W.MatchLootTrackingGroup(contexts)
    if not contexts or #contexts==0 then return end
    if #contexts==1 then return contexts[1],"Only eligible raid group" end
    local present,me=PresentRaiders(),W.LootRaidMemberKey(W.player)
    local now=Call(GetServerTime)
    local candidates,best={},0
    for _,context in ipairs(contexts) do
        local matches,mine,seen=0,false,{}
        for _,row in ipairs(W.LootMembers(context.team.key,context.raid[1])) do
            local key=W.LootRaidMemberKey(row.member)
            if key==me then mine=true
            elseif key and present[key] and not seen[key] then matches=matches+1;seen[key]=true end
        end
        if matches>best then best=matches;candidates={} end
        if matches==best then candidates[#candidates+1]={group=context,mine=mine} end
    end
    if #candidates==1 then return candidates[1].group,best==1 and "1 matching raider" or best.." matching raiders" end
     
    local function Prefer(test)
        local matched={}
        for _,entry in ipairs(candidates) do if test(entry.group,entry) then matched[#matched+1]=entry end end
        if #matched>0 then candidates=matched end
        if #candidates==1 then return candidates[1].group end
    end
    local selected=Prefer(function(c) return ScheduledNow(c,now) end)
    if selected then return selected,"Scheduled for this time" end
    selected=Prefer(function(c) return W.IsLootGroupLeader(c.team,c.raid[1],W.player) end)
    if selected then return selected,"Your assigned raid group" end
    selected=Prefer(function(_,entry) return entry.mine end)
    if selected then return selected,"Your roster assignment" end
    return nil,"Several groups match. Select the roster in Raid."
end
function W.LootTrackingState() return session,roll end
function W.LootTrackingValid()
    if not session or session.guild~=W.guildKey then return false end
    if session.simulation then return W.LootLeader() end
    local raid=W.LootRaid(session.raid)
    return raid~=nil and ActiveRaid()==raid.base and W.CanEditLootRoster(session.team,session.raid)
end
function W.EnableLootTracking(team,raid)
    if session and session.simulation then return false,"End the solo test before enabling real loot tracking." end
    if session and roll and (roll.status=="rolling" or roll.status=="pending") then return false,"Finish or cancel the current loot roll first." end
    local contexts=W.LootTrackingContext()
    for _,c in ipairs(contexts or {}) do
        if c.team.key==team and c.raid[1]==raid then
            session={guild=W.guildKey,team=team,raid=raid,drops={},order={}};roll=nil;Refresh();return true
        end
    end
    return false,"You must lead this raid and be its Master Looter to enable tracking."
end
function W.DisableLootTracking()
    session=nil;roll=nil;Refresh()
end
function W.BeginLootSimulation()
    if not W.LootLeader() then return false,"Only Warchief, Chieftain and assigned Raid Leaders can run the loot simulator." end
    if W.CombatUIBlocked() then return false,"Start the solo test after combat ends." end
    if session and not session.simulation then return false,"Real loot tracking is active. Finish that session before starting a solo test." end
    local names={W.player,W.Normalize("Demo Tank"),W.Normalize("Demo Healer"),W.Normalize("Demo Ranged"),W.Normalize("Demo Melee")}
    local points={0,1,0,2,0};local members={}
    session={simulation=true,guild=W.guildKey,team="solo-test",raid="onyxia",drops={},order={},members=members,points={},awards={},messages={}};roll=nil
    for i,name in ipairs(names) do if session.points[name]==nil then members[#members+1]={member=name};session.points[name]=points[i] end end
    for i,item in ipairs({{17063,"Band of Accuria",133266},{18816,"Perdition's Blade",135324},{18404,"Onyxia Tooth Pendant",133280}}) do
        local drop={id="solo-test:"..i,itemID=item[1],link="|cffa335ee|Hitem:"..item[1].."|h["..item[2].."]|h|r",icon=item[3],status="ready"}
        session.drops[drop.id]=drop;session.order[#session.order+1]=drop
    end
    if W.ShowLootTestControls then W.ShowLootTestControls() end
    if W.ShowLootDrops then W.ShowLootDrops() end
    Refresh();return true
end
function W.EndLootSimulation()
    if not session or not session.simulation then return false end
    W.DisableLootTracking();return true
end
function W.SetLootTestPoints(name,value)
    if not session or not session.simulation or not W.LootTrackingValid() then return false,"No solo test is active." end
    if roll and (roll.status=="rolling" or roll.status=="pending") then return false,"Set starting +1s before starting the next roll." end
    if session.points[name]==nil or not Public(value,"number") or value%1~=0 or value<0 or value>999 then return false,"Enter a whole number from 0 to 999." end
    session.points[name]=value;Refresh();return true
end
function W.SubmitLootTestRoll(name,value)
    if not session or not session.simulation then return false,"No solo test is active." end
    if W.AcceptLootRoll(name,value,1,100) then return true end
    return false,"Start a roll and enter 1-100. Only each eligible player's first roll counts."
end
local function Chat(text,channel)
    if session and session.simulation then
        if not W.LootTrackingValid() then return false end
        session.messages[#session.messages+1]={text=text,channel=channel};if #session.messages>100 then table.remove(session.messages,1) end;return true
    end
    if not W.LootTrackingValid() or type(SendChatMessage)~="function" then return false end
    local ok=pcall(SendChatMessage,text,channel);return ok
end
function W.CaptureLootDrops()
    if session and session.simulation then return end
    if not W.LootTrackingValid() then return end
    local count=Call(GetNumLootItems);if not Public(count,"number") then return end
    local firstNew
    for slot=1,math.min(count,100) do
        local icon,name,quantity,fourth,fifth=Call(GetLootSlotInfo,slot)
        local quality=Public(fifth,"number") and fifth or fourth
        local link=Call(GetLootSlotLink,slot);local source=Call(GetLootSourceInfo,slot)
        if Public(quality,"number") and quality>=4 and Public(link,"string") and #link<=400 and Public(source,"string") and #source<100 then
            local itemID=tonumber(link:match("item:(%d+)"))
            if itemID then
                local key="drop:"..session.team..":"..session.raid..":"..source..":"..slot..":"..itemID
                if not session.drops[key] then
                    local drop={id=key,slot=slot,source=source,itemID=itemID,link=link,icon=W.IsPublic(icon) and icon or "Interface\\Icons\\INV_Misc_QuestionMark",status="ready"}
                    local data=W.data and W.data.lootEvents[key]
                    if data then drop.awardID=key;drop.spec=data.spec;drop.winner=data.member;drop.status="awarded" end
                    session.drops[key]=drop;session.order[#session.order+1]=drop
                    if not data and not firstNew then firstNew=#session.order end
                end
            end
        end
    end
    if firstNew then
        session.firstNew=session.firstNew or firstNew
        W.ShowLootDrops()
    end
end
local function RaidMembers()
    local out={};local count=Call(GetNumGroupMembers)
    for i=1,math.min(Public(count,"number") and count or 0,40) do local name=W.UnitName("raid"..i);if name then out[name]=true end end
    return out
end
local function HasEligible(drop)
    return drop and session and session.drops[drop.id]==drop
end
local function Available(drop)
    return HasEligible(drop) and not drop.awardID and (drop.status=="ready" or drop.status=="passed")
end
local function ValidIcon(icon)
    return Public(icon,"number") and icon>0 or Public(icon,"string") and icon~=""
end
function W.LootItemIcon(id)
    local icon=Call(C_Item and C_Item.GetItemIconByID,id)
    if ValidIcon(icon) then return icon end
    icon=Call(GetItemIcon,id)
    if ValidIcon(icon) then return icon end
    local _,_,_,_,texture=Call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant,id)
    if ValidIcon(texture) then return texture end
end
function W.WhenLootItemLoads(id,callback)
    if not Item or type(Item.CreateFromItemID)~="function" then return end
    local item=Call(Item.CreateFromItemID,Item,id)
    if item then Call(item.ContinueOnItemLoad,item,callback) end
end
local function ItemLinkID(value)
    if not Public(value,"string") or #value>400 then return end
    local raw=value:match("^|c%x%x%x%x%x%x%x%x(.-)|r$") or value:match("^|cnIQ%d+:(.-)|r$") or value
    local linked=raw:match("^|Hitem:(%d+):[^|%c]*|h%[[^|%c]+%]|h$") or raw:match("^|Hitem:(%d+)|h%[[^|%c]+%]|h$")
    return tonumber(linked)
end
function W.LootItemLink(id,stored)
    local valid=ItemLinkID(stored)==id
    if valid and stored~="|Hitem:"..id.."|h[Item "..id.."]|h" then return stored end
    local query=id
    if Public(stored,"string") and tonumber(stored:match("^item:(%d+):"))==id then query=stored end
    local _,link=Call((C_Item and C_Item.GetItemInfo) or GetItemInfo,query)
    if ItemLinkID(link)==id then return link end
    if valid then return stored end
end
local function ItemDetails(id)
    return W.LootItemLink(id),W.LootItemIcon(id)
end
function W.AddLootItem(value)
    if not W.LootTrackingValid() or W.CombatUIBlocked() then return false,"Loot tracking is unavailable." end
    if not Public(value,"string") or #value>400 then return false,"Enter an item ID or link." end
    value=value:match("^%s*(.-)%s*$")
    local linked=ItemLinkID(value)
    local id=linked or tonumber(value:match("^%d+$"))
    if not id or id<1 or id>2147483647 then return false,"Enter a valid item ID or item link." end
    local exists=Call(C_Item and C_Item.DoesItemExistByID,id)
    if Public(exists,"boolean") and not exists then
        return false,"Enter a valid item ID or item link."
    end
    local cached,icon=ItemDetails(id)
    local link=linked and value or cached or "|Hitem:"..id.."|h[Item "..id.."]|h"
    serial=serial+1
    local drop={id="manual:"..serial,manual=true,itemID=id,link=link,status="ready",
        icon=icon or "Interface\\Icons\\INV_Misc_QuestionMark"}
    session.drops[drop.id]=drop;session.order[#session.order+1]=drop
    if not cached then
        W.WhenLootItemLoads(id,function()
            if not Available(drop) then return end
            local loaded,texture=ItemDetails(id)
            if not linked and loaded then drop.link=loaded end
            drop.icon=texture or drop.icon;Refresh()
        end)
    end
    session.firstNew=#session.order
    W.ShowLootDrops()
    return true,"Item added."
end
function W.DismissLootItem(drop,action)
    if not W.LootTrackingValid() or not Available(drop) or (action~="remove" and action~="disenchant") then
        return false,"Finish or cancel this item's roll first."
    end
    drop.status=action=="remove" and "removed" or "disenchanted"
    if roll and roll.drop==drop then roll=nil end
    Refresh()
    return true,action=="remove" and "Item removed." or "Marked as disenchanted."
end
function W.LootRecipients()
    local names={}
    if not W.LootTrackingValid() then return names end
    local group=not session.simulation and RaidMembers()
    for _,member in ipairs(session.simulation and session.members or W.LootMembers(session.team,session.raid)) do
        if not group or group[member.member] then names[#names+1]=member.member end
    end
    table.sort(names)
    return names
end
function W.StartLootRoll(dropID,spec,tied)
    local drop=session and session.drops[dropID]
    if not W.LootTrackingValid() or not drop or (spec~="main" and spec~="off") then return false,"Loot tracking is unavailable." end
    if roll and (roll.status=="rolling" or roll.status=="pending") then return false,"Finish or cancel the current item first." end
    if not tied and not drop.awardID and not Available(drop) then return false,"This item is unavailable." end
    if drop.awardID and not tied and drop.rerollApproved~=true then return false,"Confirm the reroll first; delivered items must be traded manually." end
    if drop.awardID then spec=drop.spec end
    local eligible={}
    for _,name in ipairs(W.LootRecipients()) do
        if not tied or tied[name] then
            eligible[name]=session.simulation and session.points[name] or W.LootPoints(session.team,session.raid,name)
        end
    end
    if not next(eligible) then return false,"No team members are currently in this raid." end
    local label=spec=="main" and "Main spec" or "Off spec"
    if not Chat(drop.link.." - "..label..(tied and " tie: tied players only" or "")..". /roll 1-100 now (15 seconds).","RAID_WARNING") then return false,"The roll announcement could not be sent." end
    serial=serial+1
    roll={serial=serial,drop=drop,status="rolling",spec=spec,eligible=eligible,rolls={},ends=GetTime()+15,tied=tied}
    drop.status="rolling";drop.spec=spec;Refresh();if W.ShowLootRolls then W.ShowLootRolls() end;return true
end
function W.AcceptLootRoll(name,value,low,high)
    if not roll or roll.status~="rolling" or GetTime()>=roll.ends or not W.LootTrackingValid() then return false end
    name=W.Normalize(name)
    if not name or roll.eligible[name]==nil or roll.rolls[name] or not Public(value,"number") or not Public(low,"number") or not Public(high,"number")
        or value%1~=0 or value<1 or value>100 or low~=1 or high~=100 then return false end
    roll.rolls[name]=value;Refresh();return true
end
local function Compile(format)
    local pattern,order,index={}, {},1
    local i=1
    while i<=#format do
        local tail=format:sub(i);local token,position,kind=tail:match("^(%%(%d+)%$([sd]))")
        if not token then token,kind=tail:match("^(%%([sd]))") end
        if token then pattern[#pattern+1]=kind=="d" and "(%d+)" or "(.-)";order[#order+1]=tonumber(position) or index;index=index+1;i=i+#token
        else pattern[#pattern+1]=format:sub(i,i):gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1");i=i+1 end
    end
    return "^"..table.concat(pattern).."$",order
end
function W.ParseLootRoll(message)
    if not Public(message,"string") or #message>500 then return end
    local format=Public(RANDOM_ROLL_RESULT,"string") and RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    local pattern,order=Compile(format);local captures={message:match(pattern)};if #captures~=4 then return end
    local fields={};for i,v in ipairs(captures) do fields[order[i]]=v end
    return fields[1],tonumber(fields[2]),tonumber(fields[3]),tonumber(fields[4])
end
local function RecordDelivery()
    local drop=roll.drop
    local reason=roll.direct and "Direct allocation" or "Raid roll: "..tostring(roll.rolls[roll.winner])
    if drop.manual then reason=reason.." - trade confirmed" end
    local ok,id=W.RecordLootAward(session.team,session.raid,roll.winner,roll.spec,drop.link,drop.itemID,GetServerTime(),
        reason.." ("..roll.spec..")",not drop.manual and drop.id or nil,roll)
    if ok then drop.awardID=id;drop.status="awarded";roll.status="done";roll.error=nil
    else roll.error=id end
    Refresh()
    return ok,ok and "Allocation recorded." or id
end
function W.TryAwardLoot()
    if not roll or roll.status~="pending" or not W.LootTrackingValid() then return false,"No winner is awaiting delivery." end
    local drop=roll.drop
    if drop.awardID then return false,"The previous award was delivered. Trade the item and confirm the trade." end
    roll.review=false
    if session.simulation then
        session.awards[drop.id]={member=roll.winner,spec=roll.spec,item=drop.link}
        if roll.spec=="main" then session.points[roll.winner]=session.points[roll.winner]+1 end
        drop.awardID=drop.id;drop.status="awarded";drop.winner=roll.winner;roll.status="done";roll.error=nil
        Refresh();return true,"Simulated award recorded."
    end
    if drop.manual then return false,"Trade the item, then confirm delivery." end
    if roll.attempted then return false,"Awaiting the game's loot receipt." end
    local link=Call(GetLootSlotLink,drop.slot);local source=Call(GetLootSourceInfo,drop.slot)
    if not Public(link,"string") or not Public(source,"string") or link~=drop.link or source~=drop.source then return false,"Reopen the same loot source before awarding this item." end
    local candidate
    for i=1,40 do local name=Call(GetMasterLootCandidate,drop.slot,i);if W.Normalize(name)==roll.winner then candidate=i;break end end
    if not candidate then return false,"The winner is not an eligible loot recipient. Move them into range and try again." end
    roll.attempted=true
    local ok,result=pcall(function() return GiveMasterLoot(drop.slot,candidate) end)
    if not ok or not W.IsPublic(result) or result==false then roll.attempted=false;return false,"Automatic delivery was blocked. Use Award item to try from a click." end
    return true,"Awaiting the game's loot receipt."
end
function W.AllocateLootItem(drop,member,spec)
    if not Available(drop) or W.CombatUIBlocked() or (spec~="main" and spec~="off") then return false,"This item is unavailable." end
    if roll and (roll.status=="rolling" or roll.status=="pending") then return false,"Finish or cancel the current item first." end
    local found=false
    for _,name in ipairs(W.LootRecipients()) do if name==member then found=true;break end end
    if not found then return false,"Choose a team member in this raid." end
    roll={drop=drop,spec=spec,winner=member,status="pending",direct=true,rolls={}}
    drop.spec=spec;drop.winner=member;drop.status="pending"
    local ok,message
    if drop.manual and not session.simulation then ok,message=true,"Trade the item, then confirm delivery."
    else ok,message=W.TryAwardLoot() end
    if roll.status=="pending" then
        roll.error=message
        W.ShowLootRolls()
    end
    return ok,message
end
function W.ConfirmLootTrade()
    if not roll or roll.status~="pending" or not W.LootTrackingValid() then return false,"No trade is pending." end
    if not roll.drop.awardID then
        if roll.drop.manual and not session.simulation then return RecordDelivery() end
        return false,"Waiting for the game's loot receipt."
    end
    if session.simulation then
        local award=session.awards[roll.drop.awardID]
        if not award then return false,"The simulated allocation is unavailable." end
        if award.member~=roll.winner and award.spec=="main" then session.points[award.member]=session.points[award.member]-1;session.points[roll.winner]=session.points[roll.winner]+1 end
        award.member=roll.winner;roll.status="done";roll.drop.status="awarded";roll.drop.winner=roll.winner;roll.drop.rerollApproved=false;roll.error=nil
        Refresh();return true,"Simulated trade recorded."
    end
    local current
    for _,r in ipairs(W.LootAwards(session.team,session.raid)) do if r.id==roll.drop.awardID then current=r end end
    if not current then return false,"The original allocation is no longer active." end
    local ok,message=true
    if current.member~=roll.winner then ok,message=W.ChangeLootAward(current.id,"move",roll.winner,"Reroll: item trade confirmed by Raid Leader",roll) end
    if ok then roll.status="done";roll.drop.status="awarded";roll.drop.winner=roll.winner;roll.drop.rerollApproved=false;Refresh() end
    return ok,message
end
function W.CancelLootRoll()
    if not roll or (roll.status~="rolling" and roll.status~="pending") then return end
    if not roll.drop.awardID then roll.drop.winner=nil end
    roll.drop.status=roll.drop.awardID and "awarded" or "ready";roll.drop.rerollApproved=false;roll.status="cancelled";Refresh()
end
function W.RerollLootDrop(id)
    local drop=session and session.drops[id];if not HasEligible(drop) or not drop.awardID then return false,"Choose an awarded item." end
    drop.rerollApproved=true;return W.StartLootRoll(id,drop.spec)
end
local function FinishRoll()
    local lowest,highest,winners=nil,nil,{}
    for name,value in pairs(roll.rolls) do
        local points=roll.eligible[name]
        if not lowest or points<lowest or points==lowest and value>highest then lowest=points;highest=value;winners={name}
        elseif points==lowest and value==highest then winners[#winners+1]=name end
    end
    if #winners==0 then roll.status="passed";roll.drop.status=roll.drop.awardID and "awarded" or "passed";Chat("No valid rolls for "..roll.drop.link..".","RAID");Refresh();return end
    if #winners>1 then
        local tied={};for _,name in ipairs(winners) do tied[name]=true end
        local drop,spec=roll.drop,roll.spec;roll.status="tie"
        local ok,message=W.StartLootRoll(drop.id,spec,tied)
        if not ok then roll.error=message;Refresh() end
        return
    end
    roll.winner=winners[1];roll.status="pending";roll.drop.winner=roll.winner;roll.drop.status="pending"
    local award="Off spec +0"
    if roll.spec=="main" then
        award=roll.drop.awardID and "Main spec reroll, existing +1" or "Main spec +1 on delivery"
    end
    Chat(W.DisplayName(roll.winner).." wins "..roll.drop.link.." (roll "..highest..", "..award..").","RAID_WARNING")
    if W.settings.reviewLootAwards and not roll.drop.awardID and (session.simulation or not roll.drop.manual) then
        roll.review=true;Refresh()
        if W.ShowLootRolls then W.ShowLootRolls() end
        return
    end
    local ok,message=W.TryAwardLoot();if roll.status=="pending" then roll.error=ok and "Awaiting item delivery..." or message end;Refresh()
end
local function CompleteReceipt()
    if session and session.simulation then return end
    if not roll or roll.status~="pending" or not roll.receipt or not roll.slotCleared or not W.LootTrackingValid() then return end
    RecordDelivery()
end
local function Receipt(message,author)
    if session and session.simulation then return end
    if not roll or roll.status~="pending" or not roll.attempted or roll.drop.awardID or not W.LootTrackingValid() or not Public(message,"string") then return end
    local name=Public(author,"string") and W.Normalize(author) or nil
    if not name then
        for _,key in ipairs({"LOOT_ITEM","LOOT_ITEM_MULTIPLE"}) do
            if Public(_G[key],"string") then local pattern,order=Compile(_G[key]);local values={message:match(pattern)};for i,v in ipairs(values) do if order[i]==1 then name=W.Normalize(v) end end end
        end
        for _,key in ipairs({"LOOT_ITEM_SELF","LOOT_ITEM_SELF_MULTIPLE"}) do if Public(_G[key],"string") then local pattern=Compile(_G[key]);if message:match(pattern) then name=W.player end end end
    end
    local itemID=tonumber(message:match("item:(%d+)"))
    if name~=roll.winner or itemID~=roll.drop.itemID then return end
    roll.receipt=true;CompleteReceipt()
end
function W.GenerateLootTestRolls(mode)
    if not session or not session.simulation or not roll or roll.status~="rolling" or not W.LootTrackingValid() then return false,"Start Main spec or Off spec on a sample item first." end
    if next(roll.rolls) then return false,"Clear test rolls before generating another scenario." end
    local names={};for name in pairs(roll.eligible) do names[#names+1]=name end
    table.sort(names,function(a,b) if roll.eligible[a]~=roll.eligible[b] then return roll.eligible[a]<roll.eligible[b] end;return a<b end)
    if mode=="tie" and (#names<2 or roll.eligible[names[1]]~=roll.eligible[names[2]]) then return false,"A tie needs two eligible players with the same lowest +1 total." end
    for i,name in ipairs(names) do
        local value=mode=="tie" and (i<=2 and 80 or 20)
            or mode=="priority" and (i==1 and 20 or roll.eligible[name]==roll.eligible[names[1]] and 10 or 100) or math.random(1,100)
        W.AcceptLootRoll(name,value,1,100)
    end
    return true
end
function W.ClearLootTestRolls()
    if not session or not session.simulation or not roll or roll.status~="rolling" then return false,"No test roll is running." end
    roll.rolls={};Refresh();return true
end
function W.FinishLootTestRoll()
    if not session or not session.simulation or not roll or roll.status~="rolling" or not W.LootTrackingValid() then return false,"No test roll is running." end
    FinishRoll();return true
end
local promptQueued,waitingForTeams=false,false
local function PromptKey(contexts)
    return W.guildKey..":"..W.player..":"..contexts[1].raid.base
end
function W.MarkLootPromptShown(contexts)
    prompted=PromptKey(contexts)
    waitingForTeams=false
end
local function MaybePrompt()
    promptQueued=false
    if session or W.CombatUIBlocked() then return end
    local contexts,instance=W.LootTrackingContext()
    waitingForTeams=not contexts and instance~=nil
    if not contexts then
        prompted=nil;W.HideLootEnablePrompt();return
    end
    local same=prompted==PromptKey(contexts)
    if not same or W.LootEnablePromptShown() then
        W.ShowLootEnablePrompt(contexts,nil,nil,same)
    end
end
local function QueuePrompt()
    if promptQueued then return end
    promptQueued=true;C_Timer.After(1,MaybePrompt)
end
function W.RetryLootPrompt()
    if not session and (waitingForTeams or W.LootEnablePromptShown()) then QueuePrompt() end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE","PARTY_LOOT_METHOD_CHANGED","LOOT_OPENED","LOOT_READY","LOOT_SLOT_CLEARED","CHAT_MSG_SYSTEM","CHAT_MSG_LOOT","PLAYER_REGEN_ENABLED"}) do pcall(events.RegisterEvent,events,event) end
events:SetScript("OnEvent",function(_,event,...)
    if session and session.simulation and (event=="CHAT_MSG_SYSTEM" or event=="CHAT_MSG_LOOT" or event=="LOOT_SLOT_CLEARED" or event=="LOOT_OPENED" or event=="LOOT_READY") then return end
    if event=="CHAT_MSG_SYSTEM" then local name,value,low,high=W.ParseLootRoll(...);if name then W.AcceptLootRoll(name,value,low,high) end
    elseif event=="CHAT_MSG_LOOT" then Receipt(...)
    elseif event=="LOOT_SLOT_CLEARED" then
        local slot=...;if roll and roll.status=="pending" and roll.attempted and Public(slot,"number") and slot==roll.drop.slot then roll.slotCleared=true;CompleteReceipt() end
    elseif event=="LOOT_OPENED" or event=="LOOT_READY" then W.CaptureLootDrops()
    else
        if event=="PLAYER_REGEN_ENABLED" and session then C_Timer.After(0,W.ResumeLootWindows) end
        QueuePrompt()
    end
end)
C_Timer.NewTicker(.2,function()
    if session and not W.LootTrackingValid() then
        if not session.simulation then prompted=nil end
        W.DisableLootTracking();return
    end
    if roll and roll.status=="rolling" then
        local left=math.ceil(roll.ends-GetTime()-.0001)
        if left<=0 then FinishRoll()
        else
            if left<=5 and roll.lastCountdown~=left then roll.lastCountdown=left;Chat(tostring(left).."...","RAID") end
            if roll.lastDisplay~=left then roll.lastDisplay=left;Refresh() end
        end
    end
end)
