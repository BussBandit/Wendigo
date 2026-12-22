local _,W=...
local active
local recent={}
local function Call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c=pcall(fn,...)
    if ok and W.IsPublic(a) then return a,b,c end
end
local function Perform(fn,...)
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,...)
    return ok and W.IsPublic(result) and result~=false
end
local function PartyAPI(name,fallback)
    return C_PartyInfo and C_PartyInfo[name] or fallback
end
 
 
local function Key(name)
    if not W.IsPublic(name) or type(name)~="string" then return end
    local normalized=W.Normalize((name:gsub("%s+","-")))
    if normalized then return W.DisplayName(normalized):lower() end
end
W.LootRaidMemberKey=Key
local function OutOfCombat()
    if W.CombatUIBlocked() then return false end
    if type(InCombatLockdown)=="function" then
        local ok,blocked=pcall(InCombatLockdown)
        if not ok or not W.IsPublic(blocked) or blocked then return false end
    end
    return true
end
local function LiveRoster(action)
    if not OutOfCombat() then return nil,"Wait until combat ends." end
    local session=W.LootTrackingState()
    if session and session.simulation then return nil,"End the solo test before using live raid controls." end
    if LE_PARTY_CATEGORY_INSTANCE and Call(IsInGroup,LE_PARTY_CATEGORY_INSTANCE) then
        return nil,"Leave the instance group before organising this raid."
    end
    local raid,count=Call(IsInRaid),Call(GetNumGroupMembers)
    if type(raid)~="boolean" or type(count)~="number" or count%1~=0 or count<0 or count>40 or not raid and count>5 then
        return nil,"WoW's group roster is unavailable. Try again shortly."
    end
    if action=="assign" and not raid and count<2 then return nil,"Invite players and form a group before assigning parties." end
    local leader=Call(UnitIsGroupLeader,"player")==true
    if (raid or count>1) and not leader and not (raid and Call(UnitIsGroupAssistant,"player")==true) then
        return nil,"You need raid leader or assistant permissions in WoW."
    end
    if action=="invite" and (raid or count>1) and Call(PartyAPI("CanInvite"))==false then
        return nil,"WoW has disabled invitations for this group."
    end
    local live={raid=raid,count=math.max(count,1),byName={},sizes={}}
    if not raid then live.byName[Key(W.player)]={group=1} end
    for i=1,raid and count or count-1 do
        local name,group
        if raid then
            local raw,_,subgroup=Call(GetRaidRosterInfo,i)
            name=Key(raw)
            if W.IsPublic(subgroup) then group=subgroup end
        else group=1 end
        if not name then
            local unit=(raid and "raid" or "party")..i
            name=Key(Call(W.UnitName,unit)) or Key(Call(UnitName,unit))
        end
        if not name or live.byName[name] or action=="assign" and
            (type(group)~="number" or group%1~=0 or group<1 or group>8) then
            return nil,"Waiting for a readable group roster. Try again shortly.",true
        end
        local entry={key=name,index=i,group=group}
        live[i],live.byName[name]=entry,entry
        if group and action=="assign" then
            live.sizes[group]=(live.sizes[group] or 0)+1
            if live.sizes[group]>5 then return nil,"The raid is still updating. Try again shortly.",true end
        end
    end
    if raid and not live.byName[Key(W.player)] then return nil,"The raid is still updating. Try again shortly.",true end
    return live
end
local function Plan(team,raid)
    local seats=W.LootPartySeats(team,raid)
    if not seats then return nil,"Select a raid group you lead." end
    if seats.count==0 then return nil,"Add players to this roster first." end
    if next(seats.reserved) then W.RequestLootSync();return nil,"Waiting for missing roster entries. Try again once the roster is complete." end
    if seats.count>seats.size then return nil,"Resolve the extra players in Edit roster first." end
    local plan={team=team,raid=raid,guild=W.guildKey,actor=W.player,desired={},members={},revision=W.lootRosterRevision}
    local signature={}
    for i=1,seats.size do
        local row=seats[i]
        signature[i]=row and row.member or ""
        if row then
            local key=Key(row.member)
            if not key or plan.desired[key] then return nil,"Check the roster for duplicate names." end
            local party=math.ceil(i/5)
            plan.desired[key]=party
            plan.members[#plan.members+1]={key=key,name=row.member}
            if row.swap then plan.expiry=math.min(plan.expiry or row.swap.expires,row.swap.expires) end
        end
    end
    plan.signature=table.concat(signature,":")
    return plan
end
local function Matches(plan)
    if W.guildKey~=plan.guild or W.player~=plan.actor or not W.CanEditLootRoster(plan.team,plan.raid) then return false end
    if plan.revision~=W.lootRosterRevision or plan.expiry and GetServerTime()>=plan.expiry then
        local updated=Plan(plan.team,plan.raid)
        if not updated or updated.signature~=plan.signature then return false end
        plan.revision,plan.expiry=updated.revision,updated.expiry
    end
    return true
end
local function Eligible(plan,live,row)
    if live.byName[row.key] or row.key==Key(plan.actor) then return false end
    local member=W.roster[row.name]
    if member and member.offline then return false end
    local untilTime=recent[plan.guild..":"..plan.actor..":"..row.name]
    return not untilTime or untilTime<=GetTime()
end
local function Statistics(plan,live)
    local present,correct=0,0
    for _,row in ipairs(plan.members) do
        local unit=live.byName[row.key]
        if unit then
            present=present+1
            if unit.group==plan.desired[row.key] then correct=correct+1 end
        end
    end
    return present,correct
end
function W.PrepareLootRaidAction(action,team,raid)
    if active then return nil,"A roster action is already running." end
    if action~="invite" and action~="assign" then return nil,"Unknown raid action." end
    local plan,reason=Plan(team,raid)
    if not plan then return nil,reason end
    local live,problem=LiveRoster(action)
    if not live then return nil,problem end
    plan.action=action;plan.startedInRaid=live.raid;plan.startedGrouped=live.count>1
    local label=W.LootConfig(team).name.." · "..W.LootRaidLabel(raid)
    if action=="invite" then
        if type(PartyAPI("InviteUnit",InviteUnit))~="function" then return nil,"Invites are unavailable on this client." end
        if live.count>=40 then return nil,"The raid is full." end
        plan.queue={}
        for _,row in ipairs(plan.members) do
            if Eligible(plan,live,row) then plan.queue[#plan.queue+1]=row end
        end
        local total=math.min(#plan.queue,40-live.count)
        if total==0 then return nil,"Nobody to invite. Players are grouped, offline or recently invited." end
        plan.convert=not live.raid and live.count+total>5
        plan.message=label.."\nInvite "..total.." listed player"..(total==1 and "" or "s").."?"..
            (plan.convert and (live.count>1 and " This converts your party to a raid." or " This converts your party to a raid after someone joins.") or
            " Grouped, offline and recently invited players are skipped.")
    else
        local present,correct=Statistics(plan,live)
        if present==0 then return nil,"None of the listed players are in your raid." end
        if present==correct then return nil,present.." already in place · "..(#plan.members-present).." absent.",true end
        plan.convert=not live.raid
        plan.message=label.."\n"..(plan.convert and "Convert your party to a raid and assign " or "Assign ")..
            (present-correct).." of "..present.." present players? Unlisted players stay in place."
    end
    return plan
end

 
 
local function NextMove(plan,live)
    local free,swap
    for _,unit in ipairs(live) do
        local target=plan.desired[unit.key]
        if target and unit.group~=target then
            if (live.sizes[target] or 0)<5 then free=free or {unit=unit,target=target} end
            for _,other in ipairs(live) do
                local destination=plan.desired[other.key]
                if other.group==target and destination and destination~=target then
                    local move={unit=unit,target=target,other=other}
                    if destination==unit.group then return move end
                    swap=swap or move
                end
            end
        end
    end
    return free or swap
end
local function Finish(job,ok,message)
    if active~=job then return end
    active=nil
    job.report(ok,message)
end
local function ConvertParty(job)
    if job.converting then
        if GetTime()>=job.deadline then
            Finish(job,false,"Raid conversion was not confirmed. Convert manually and try again.")
        end
        return
    end
    if not job.plan.convert then
        return Finish(job,false,"Your party size changed. Review the group and try again.")
    end
    if Call(PartyAPI("AllowedToDoPartyConversion"),true)==false or not Perform(PartyAPI("ConvertToRaid",ConvertToRaid)) then
        return Finish(job,false,"WoW could not convert the party. Convert to a raid manually and try again.")
    end
    job.converting,job.deadline=true,GetTime()+15
    job.report(nil,"Waiting for WoW to confirm raid conversion…")
end
local function Assign(job,live)
    if not live.raid then return ConvertParty(job) end
    local plan=job.plan
    local pending=job.pending
    if pending then
        local placed=live.byName[pending.unit.key]
        local other=pending.other and live.byName[pending.other.key]
        if not placed or pending.other and not other then
            return Finish(job,false,"Raid membership changed. Check the roster and assign again.")
        end
        if placed.group~=pending.target or other and other.group~=pending.unit.group then
            if GetTime()>=job.deadline then return Finish(job,false,"WoW did not confirm the party change. Check the raid and try again.") end
            return
        end
        job.pending=nil
    end
    local present,correct=Statistics(plan,live)
    local move=NextMove(plan,live)
    if not move then
        local missing=#plan.members-present
        local message=correct.."/"..present.." present players in place."
        if missing>0 then message=message.." "..missing.." absent." end
        if correct<present then message=message.." Unlisted players occupy required seats." end
        return Finish(job,correct==present,message)
    end
    if job.steps>=40 then return Finish(job,false,"The raid keeps changing. Review groups before trying again.") end
    local ok
    if move.other then ok=Perform(SwapRaidSubgroup or PartyAPI("SwapRaidSubgroup"),move.unit.index,move.other.index)
    else ok=Perform(SetRaidSubgroup or PartyAPI("SetRaidSubgroup"),move.unit.index,move.target) end
    if not ok then return Finish(job,false,"WoW could not change that party. Check raid permissions and combat.") end
    job.steps=job.steps+1
    job.pending,job.deadline=move,GetTime()+5
    job.report(nil,"Assigning parties · "..correct.."/"..present.." in place")
end
local function Invite(job,live)
    local plan=job.plan
    local row=plan.queue[job.next]
    while row and not Eligible(plan,live,row) do
        job.next=job.next+1
        row=plan.queue[job.next]
    end
    if not row then return Finish(job,true,"Invitations requested for "..job.steps.." player"..(job.steps==1 and "" or "s")..".") end
    local occupied=live.count
    for key in pairs(job.sent) do if not live.byName[key] then occupied=occupied+1 end end
    if occupied>=40 then return Finish(job,false,"Raid capacity reached. "..job.steps.." invitations requested.") end
    if not live.raid and (plan.convert or occupied>=5) then
        if live.count>1 then
            return ConvertParty(job)
        elseif occupied>=5 then
            if not job.waiting then
                job.waiting,job.deadline=true,GetTime()+50
                job.report(nil,"Invited "..job.steps.." · Waiting for a player to join before converting to a raid…")
            elseif GetTime()>=job.deadline then
                return Finish(job,false,"No one joined yet. Press Invite All again when ready.")
            end
            return
        end
    end
    local member=W.roster[row.name]
    local name=member and member.inviteName or W.DisplayName(row.name):gsub(" ","-")
    if not Perform(PartyAPI("InviteUnit",InviteUnit),name) then
        return Finish(job,false,"WoW could not invite "..W.DisplayName(row.name)..". Check group permissions.")
    end
    recent[plan.guild..":"..plan.actor..":"..row.name]=GetTime()+45
    job.sent[row.key]=true
    job.next=job.next+1
    job.steps=job.steps+1
    job.report(nil,"Inviting players · "..job.steps.." requested · "..W.DisplayName(row.name))
end
local function Step(job)
    if active~=job then return end
    if not Matches(job.plan) then return Finish(job,false,"Roster or permissions changed. Review the plan and try again.") end
    local live,reason,updating=LiveRoster(job.plan.action)
     
     
    if updating then
        job.readDeadline=job.readDeadline or GetTime()+2
        if GetTime()<job.readDeadline then
            C_Timer.After(.2,function() Step(job) end)
            return
        end
    end
    job.readDeadline=nil
    if not live then return Finish(job,false,reason) end
    if job.plan.startedInRaid and not live.raid or job.plan.startedGrouped and live.count==1 and not live.raid then
        return Finish(job,false,"Your group changed. Check the roster and try again.")
    end
    if live.raid then job.plan.startedInRaid=true end
    if live.count>1 then job.plan.startedGrouped=true end
    if job.plan.action=="assign" then Assign(job,live) else Invite(job,live) end
    if active==job then
        C_Timer.After(job.plan.action=="assign" and .2 or .45,function() Step(job) end)
    end
end
function W.StartLootRaidAction(plan,report)
    if active or not plan or not Matches(plan) then return false,"The roster changed. Review the plan and try again." end
    for key,expires in pairs(recent) do if expires<=GetTime() then recent[key]=nil end end
    active={plan=plan,report=report,next=1,steps=0,sent={}}
    Step(active)
    return true
end
function W.LootRaidActionState()
    if active then return active.plan.action,active.plan.team,active.plan.raid end
end
function W.CancelLootRaidAction()
    if active then Finish(active,false,"Roster action stopped. Completed changes are kept.") end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
pcall(events.RegisterEvent,events,"GROUP_LEFT")
events:SetScript("OnEvent",W.CancelLootRaidAction)
