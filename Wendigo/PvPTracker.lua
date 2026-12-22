local _,W=...
local P=W.PvP
local Int=P.Integer
local RANK_FACTION=2800
local function Read(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...)
    if ok and W.IsPublic(v) and (type(v)~="table" or not canaccesstable or canaccesstable(v)) then return v end
end
local function Number(v)
    if Int(v,0,999999999999) then return v end
end
local function Counter(v)
    if not W.IsPublic(v) then return end
    if type(v)=="string" then
        if v=="--" then return 0 end
         
        if #v>30 then return end
        v=v:gsub("\194\160",""):gsub("\226\128\175",""):gsub("[,%s%.']","")
        if not v:match("^%d+$") then return end
        v=tonumber(v)
    end
    return Number(v)
end
local locations={}
local function StatMatches(actual,id)
    return W.IsPublic(actual) and (actual==id or type(actual)=="string" and actual==tostring(id))
end
local function Statistic(id)
    if type(GetStatistic)~="function" then return end
    local ok,v,_,actual=pcall(GetStatistic,id)
    if ok and W.IsPublic(actual) and (actual==nil or StatMatches(actual,id)) then
        local count=Counter(v)
        if count~=nil then return count end
    end
     
    local entry=locations[id]
    if entry then
        local success,value,skip,got=pcall(GetStatistic,entry.category,entry.index)
        if success and StatMatches(got,id) then return Counter(value) end
        locations[id]=nil
    end
    local category=Read(GetAchievementCategory,id)
    if not Number(category) then return end
    local n=Read(GetCategoryNumAchievements,category,true)
    if not Number(n) then return end
    for i=1,math.min(n,100) do
        local success,value,skip,got=pcall(GetStatistic,category,i)
        if success and StatMatches(got,id) then
            locations[id]={category=category,index=i}
            return Counter(value)
        end
    end
end
local function RankInfo()
    local api=C_MajorFactions
    local info=Read(api and api.GetMajorFactionProgressionInfo,RANK_FACTION)
    if type(info)~="table" then return end
    local rank=Number(info.renownLevel)
    if not rank or rank>100 then return end
    local r={rank=rank,points=Number(info.renownReputationEarned),threshold=Number(info.renownLevelThreshold),
        max=Number(info.maxLevel),cap=Number(info.currentWeekProgressiveMaxLevel)}
    local base=Number(Read(api.GetTotalReputationForRenownLevel,RANK_FACTION,rank))
    if base and r.points then r.total=base+r.points end
    if r.cap then r.capPoints=Number(Read(api.GetTotalReputationForRenownLevel,RANK_FACTION,r.cap)) end
    r.capped=Read(api.IsWeeklyRenownCapped,RANK_FACTION)==true or r.cap and r.cap>0 and rank>=r.cap
    r.maximum=Read(api.HasMaximumRenown,RANK_FACTION)==true or r.max and r.max>0 and rank>=r.max
    return r
end
function P.RankTitle(rank)
    if not rank then return "Rank unavailable" end
    if rank==0 then return "Unranked" end
    local base=Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1
    local faction=Read(UnitFactionGroup,"player")
    local key="PVP_RANK_"..((base or 5)+rank-1).."_"..(faction=="Alliance" and 1 or 0)
    local title=Read(GetText,key,Read(UnitSex,"player") or 2)
    if type(title)~="string" or title==key or title=="" then title=_G[key] end
    return "Rank "..rank..(type(title)=="string" and title~="" and "  ·  "..title or "")
end
function P.AchievementTitle(id)
    if type(GetAchievementInfo)=="function" then
        local ok,which,name=pcall(GetAchievementInfo,id)
        if ok and W.IsPublic(which) and which==id and W.IsPublic(name) and type(name)=="string" and name~="" then return name end
    end
    return "PvP achievement #"..id
end
local function MapKey()
    if type(GetInstanceInfo)=="function" then
        local ok,name,kind,_,_,_,_,_,map=pcall(GetInstanceInfo)
        if ok and W.IsPublic(kind) and kind=="pvp" then
            for _,a in ipairs(P.activities) do
                if a.map and (W.IsPublic(map) and a.map==map or W.IsPublic(name) and name==a.name) then return a.key end
            end
        end
    end
    if Read(C_PvP and C_PvP.IsBattleground)==true or Read(IsInInstance)==true then
        local id=Read(C_Map and C_Map.GetBestMapForUnit,"player")
        if id==2524 then return "di" end
        local name=Read(GetRealZoneText)
        for _,a in ipairs(P.activities) do if a.map and a.name==name then return a.key end end
    end
end
local function MyScore()
    local guid=Read(UnitGUID,"player")
    if type(guid)=="string" and guid~="" then
        local score=Read(C_PvP and C_PvP.GetScoreInfoByPlayerGuid,guid)
        if type(score)=="table" and W.IsPublic(score.guid) and (score.guid==nil or score.guid==guid) then
            return {kills=Number(score.killingBlows),damage=Number(score.damageDone),healing=Number(score.healingDone)}
        end
    end
    local count=Read(GetNumBattlefieldScores)
    if not Int(count,1,160) then return end
    for i=1,count do
        local info=Read(C_PvP and C_PvP.GetScoreInfo,i)
        if type(info)=="table" then
            local id=info.guid
            if W.IsPublic(id) and (guid and id==guid or not id and W.Normalize(info.name)==W.player) then
                return {kills=Number(info.killingBlows),damage=Number(info.damageDone),healing=Number(info.healingDone)}
            end
        elseif type(GetBattlefieldScore)=="function" then
            local ok,name,kills,_,_,_,_,_,_,_,_,damage,healing=pcall(GetBattlefieldScore,i)
            if ok and W.Normalize(name)==W.player then
                return {kills=Number(kills),damage=Number(damage),healing=Number(healing)}
            end
        end
    end
end

local function Highlight(r,kind,value,where)
    local list=r.highlights
    for i,h in ipairs(list) do
        if h.kind==kind and h.value==value and h.where==where then return end
        if h.kind==kind and kind~="achievement" and h.where==where and r.updatedAt-h.at<=15 then
            table.remove(list,i)
            break
        end
    end
    table.insert(list,1,{kind=kind,value=value,at=r.updatedAt,where=where})
    list[7]=nil
end
local function Milestone(hk)
    if hk>=10000 then return math.floor(hk/10000)*10000 end
    if hk>=1000 then return math.floor(hk/1000)*1000 end
    if hk>=500 then return 500 end
    if hk>=100 then return 100 end
    return 0
end
local activeData,activePlayer,scheduled,weekTimer,match
local function AtReset(week,now)
    if weekTimer and weekTimer.week==week then return end
    if weekTimer and weekTimer.timer then weekTimer.timer:Cancel() end
    local ticket={week=week}
    weekTimer=ticket
    local function Reset()
        if weekTimer~=ticket then return end
        weekTimer=nil
        P.Sample()
        if W.RefreshPvP then W.RefreshPvP() end
    end
    local delay=week+604800-now+2
    if C_Timer.NewTimer then ticket.timer=C_Timer.NewTimer(delay,Reset) else C_Timer.After(delay,Reset) end
end
 
 
 
function P.Sample(score,where,achievement)
    if not P.CanParticipate() then return end
    local now=GetServerTime()
    if not Int(now,1,4102444799) then return end
    local week=P.Week(now)
    local data=W.EnsurePvP()
    local old=data.pvpProfiles[W.player]
    if not W.ValidPvPProfile(old) or old.member~=W.player then old=nil end
    local current=old and old.since>=week and old.since<=now
    local r={id=W.player,member=W.player,week=week,since=current and old.since or now,
        revision=old and old.revision+1 or 1,updatedAt=now,highlights={}}
    if old then
        for _,key in ipairs(P.columns) do r[key]=old[key] end
        for i,h in ipairs(old.highlights) do r.highlights[i]=h end
    end
    local rank=RankInfo()
    if rank then
         
         
        if old and old.rank==rank.rank then
            rank.threshold=rank.threshold or old.threshold
            rank.points=rank.points or old.points
            if not rank.total and old.total and old.points and rank.points then
                rank.total=old.total-old.points+rank.points
            end
        end
        r.rank,r.points,r.threshold,r.total=rank.rank,rank.points,rank.threshold,rank.total
        if old and old.rank and rank.rank>old.rank then Highlight(r,"rank",rank.rank,where or "world") end
    end
    P.rank=rank
    local hk=Number(Read(GetPVPLifetimeStats))
    if hk==nil or hk==0 then hk=Statistic(588) or hk end
    local values={hk=hk}
    for _,a in ipairs(P.activities) do if a.stat then values[a.key]=Statistic(a.stat) end end
    for _,key in ipairs(P.stats) do
        local was,amount=old and old[key],values[key]
        if amount and (not was or amount>=was) then r[key]=amount end
        local weekly="week"..key
        if current and old[weekly] and was and r[key] then
            r[weekly]=old[weekly]+r[key]-was
        else
            r[weekly]=amount and 0 or nil
        end
    end
    if old and old.hk and r.hk and Milestone(r.hk)>old.hk then Highlight(r,"hk",Milestone(r.hk),where or "world") end
    if score and where and P.byKey[where] then
        for _,key in ipairs({"healing","damage","kills"}) do
            if Number(score[key]) and score[key]>(r[key] or 0) then
                r[key]=score[key]
                Highlight(r,key,score[key],where)
            end
        end
    end
    if achievement then Highlight(r,"achievement",achievement,where or "world") end
    if not (old or rank or next(values) or #r.highlights>0) then return end
    AtReset(week,now)
    local changed=not current or old.week~=week or old.highlights[1]~=r.highlights[1]
    if not changed then
        for _,key in ipairs(P.columns) do if r[key]~=old[key] then changed=true;break end end
    end
    if changed then return P.Save("PvPProfile",r) end
    return false
end

local function Schedule(delay)
    local due=GetTime()+delay
    if scheduled and scheduled.due<=due or not P.CanParticipate() then return end
    local ticket={due=due}
    scheduled=ticket
    C_Timer.After(delay,function()
        if scheduled~=ticket then return end
        scheduled=nil
        if not P.Sample() and W.RefreshPvP then W.RefreshPvP("rank") end
    end)
end
function P.RosterChanged()
    if activeData==W.data and activePlayer==W.player then return end
    if weekTimer and weekTimer.timer then weekTimer.timer:Cancel() end
    P.rank,match,scheduled,weekTimer=nil,nil,nil,nil
    activeData,activePlayer=nil,nil
    if P.CanParticipate() then
        activeData,activePlayer=W.data,W.player
        Schedule(1)
    end
end
local function Complete()
    local state=Read(C_PvP and C_PvP.GetActiveMatchState)
    if state~=nil then return state==5 end
    return Int(Read(GetBattlefieldWinner),0,2)
end
local function FinalScore(entry)
    if entry~=match or not entry.complete or not P.CanParticipate() then return end
    local score=MyScore()
    if score and score.kills and score.damage and score.healing then entry.finished=true end
    P.Sample(score,entry.where)
end
local function Finish()
    local where=MapKey() or match and match.where
    if not where then return end
    if not match or match.where~=where then match={where=where} end
    if match.complete then return end
    match.complete=true
    local entry=match
    FinalScore(entry)
     
    for _,delay in ipairs({1.5,6,15}) do
        C_Timer.After(delay,function() if match==entry and MapKey()==where then FinalScore(entry) end end)
    end
end
local function Achievement(id)
    if not Int(id,1,10000000) then return end
    local where=MapKey()
    if not where then
        local category=Read(GetAchievementCategory,id)
        local found=false
        for _=1,8 do
            if not Int(category,1,10000000) then break end
            if category==95 then found=true;break end
            if type(GetCategoryInfo)~="function" then break end
            local ok,_,parent=pcall(GetCategoryInfo,category)
            if not ok or not W.IsPublic(parent) then break end
            category=parent
        end
        if not found then return end
    end
    P.Sample(nil,where,id)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","MAJOR_FACTION_RENOWN_LEVEL_CHANGED","MAJOR_FACTION_RENOWN_LEVEL_CHANGE",
    "UPDATE_FACTION","CURRENCY_DISPLAY_UPDATE","HONOR_XP_UPDATE","CHAT_MSG_COMBAT_HONOR_GAIN","PLAYER_PVP_KILLS_CHANGED",
    "PLAYER_ENTERING_BATTLEGROUND","PVP_MATCH_ACTIVE","PVP_MATCH_COMPLETE","PVP_MATCH_STATE_CHANGED","PVP_MATCH_INACTIVE",
    "UPDATE_BATTLEFIELD_SCORE","ACHIEVEMENT_EARNED","PLAYER_REGEN_ENABLED"}) do
    pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event,arg)
    if not P.CanParticipate() then return end
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_ENTERING_BATTLEGROUND" or event=="PVP_MATCH_ACTIVE" then
        local where=MapKey()
        if not where then match=nil
        elseif not match or event=="PVP_MATCH_ACTIVE" or match.where~=where then match={where=where} end
        if where and Complete() then Finish() end
        Schedule(1)
    elseif event=="PVP_MATCH_INACTIVE" then
        match=nil;Schedule(2)
    elseif event=="PVP_MATCH_COMPLETE" then Finish()
    elseif event=="PVP_MATCH_STATE_CHANGED" then
        if Complete() then Finish() end
    elseif event=="UPDATE_BATTLEFIELD_SCORE" then
        if not match or not match.complete then
            if Complete() then Finish() end
        elseif not match.finished and not match.pending then
            local entry=match
            entry.pending=true
            C_Timer.After(.5,function() entry.pending=nil;FinalScore(entry) end)
        end
    elseif event=="ACHIEVEMENT_EARNED" then Achievement(arg)
    elseif event=="CURRENCY_DISPLAY_UPDATE" then
        if W.IsPublic(arg) and (arg==3468 or arg==3473 or arg==1792) then Schedule(arg==1792 and 15 or 2) end
    elseif event=="PLAYER_REGEN_ENABLED" then
        if match and match.complete then Schedule(1) end
    elseif event=="UPDATE_FACTION" then Schedule(4)
    elseif event=="CHAT_MSG_COMBAT_HONOR_GAIN" or event=="PLAYER_PVP_KILLS_CHANGED" or event=="HONOR_XP_UPDATE" then Schedule(15)
    else Schedule(2) end
end)
