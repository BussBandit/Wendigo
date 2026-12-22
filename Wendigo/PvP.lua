local _,W=...
local P={}
W.PvP=P
local DAY,WEEK=86400,604800
local floor=math.floor
local maxStat=999999999999
P.activities={
    {bit=1,key="world",name="World PvP",short="World"},
    {bit=2,key="ab",name="Arathi Basin",short="AB",stat=51,map=529},
    {bit=4,key="wsg",name="Warsong Gulch",short="WSG",stat=105,map=489},
    {bit=8,key="di",name="Darkspear Islands",short="DI",stat=64176,map=2997},
    {bit=16,key="av",name="Alterac Valley",short="AV",stat=49,map=30},
}
P.byKey={}
for _,a in ipairs(P.activities) do P.byKey[a.key]=a end
function P.Selected(mask,bit) return floor(mask/bit)%2==1 end
function P.ActivityText(mask,short)
    local names={}
    for _,a in ipairs(P.activities) do
        if P.Selected(mask,a.bit) then names[#names+1]=short and a.short or a.name end
    end
    return table.concat(names,", ")
end
function P.CanParticipate()
    return W.data and W.player and W.roster[W.player]~=nil or false
end
function P.Integer(n,min,max)
    return W.IsPublic(n) and type(n)=="number" and n>=min and n<=max and n%1==0
end
local Int=P.Integer
local function Text(value,max)
    return W.IsPublic(value) and type(value)=="string" and #value<=max and not value:find("[%z\001-\031\127|]")
end
local function Name(value) return Text(value,100) and W.Normalize(value)==value end
local function Now()
    local stamp=GetServerTime()
    if Int(stamp,1,4102444799) then return stamp end
end
 
 
local resetAnchor
function P.Week(now)
    now=now or Now()
    if not now then return end
    if C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset then
        local ok,left=pcall(C_DateAndTime.GetSecondsUntilWeeklyReset)
        if ok and W.IsPublic(left) and type(left)=="number" and left>0 and left<=WEEK+60 then
            local start=floor((now+left+30)/60)*60-WEEK
            if start<=now and now-start<WEEK then
                resetAnchor=start
                return start
            end
        end
    end
     
     
    local own=W.data and W.data.pvpProfiles and W.data.pvpProfiles[W.player]
    local anchor=resetAnchor or type(own)=="table" and own.week
    if Int(anchor,1,now) then return anchor+floor((now-anchor)/WEEK)*WEEK end
    return W.PeriodStart("week",now)
end

local scopes={
    PvPProfile={field="pvpProfiles",limit=5000},
    PvPEvent={field="pvpEvents",limit=3000},
    PvPSignup={field="pvpSignups",limit=30000},
}
local boards,eventsCache
local checked=setmetatable({},{__mode="k"})
local function Current(member) return W.roster[member] or W.guildPresence and W.guildPresence[member] end
 
 
function P.CheckRoster(oldRoster)
    if not boards and not eventsCache then return end
    for key in pairs(oldRoster) do
        if not W.roster[key] then boards,eventsCache=nil,nil;return end
    end
    for key in pairs(W.roster) do
        if not oldRoster[key] then boards,eventsCache=nil,nil;return end
    end
end
function W.EnsurePvP()
    local data=W.data
    if not data then return end
    for _,s in pairs(scopes) do
        if type(data[s.field])~="table" then data[s.field]={} end
    end
    return data
end
 
 
local function Expired(kind,r,now)
    return kind~="PvPProfile" and not r.weekly and r.start<(floor(now/DAY)-14)*DAY
end
function P.Prune(now)
    if not W.data then return end
    for _,kind in ipairs({"PvPEvent","PvPSignup"}) do
        local t=W.data[scopes[kind].field]
        if t then
            for id,r in pairs(t) do
                if type(r)=="table" and type(r.start)=="number" and Expired(kind,r,now) then
                    t[id]=nil;eventsCache=nil
                end
            end
        end
    end
end
local function ValidHeader(r)
    local now=Now()
    return now and type(r)=="table" and Int(r.revision,1,1099511627776)
        and Int(r.updatedAt,1,now+300)
end
P.stats={"hk","ab","wsg","di","av"}
P.columns={"rank","points","threshold","total","hk","ab","wsg","di","av",
    "weekhk","weekab","weekwsg","weekdi","weekav","kills","damage","healing"}
local best={kills=true,damage=true,healing=true}
local highlightKinds={kills=true,damage=true,healing=true,rank=true,hk=true,achievement=true}
function W.ValidPvPProfile(r)
    if not ValidHeader(r) or not Name(r.member) or r.id~=r.member or not Int(r.week,1,r.updatedAt)
        or r.updatedAt-r.week>=WEEK or not Int(r.since,r.week,r.updatedAt)
        or type(r.highlights)~="table" or #r.highlights>6 then return false end
    for _,key in ipairs(P.columns) do
        if r[key]~=nil and not Int(r[key],0,key=="rank" and 100 or maxStat) then return false end
    end
    if not r.rank and (r.points or r.threshold or r.total) then return false end
    for _,key in ipairs(P.stats) do
        if r["week"..key] and (not r[key] or r["week"..key]>r[key]) then return false end
    end
    for i=1,#r.highlights do
        local h=r.highlights[i]
        if type(h)~="table" or not highlightKinds[h.kind] or not Int(h.at,1,r.updatedAt)
            or not Int(h.value,1,maxStat) or not P.byKey[h.where] or best[h.kind] and h.where=="world"
            or best[h.kind] and (not r[h.kind] or r[h.kind]<h.value) then return false end
    end
    return true
end
local function EventKey(id,stamp)
    if not Text(id,130) then return end
    local owner,time,seq=id:match("^([^:]+):(%d+):(%d+)$")
    if Name(owner) and #time<=10 and Int(tonumber(time),1,stamp+300) and #seq<=5 then return owner end
end
function W.ValidPvPEvent(r)
    return ValidHeader(r) and Name(r.owner) and EventKey(r.id,r.updatedAt)==r.owner
        and Text(r.title,56) and W.Trim(r.title)~="" and Text(r.note,220)
        and Int(r.mask,1,31) and Int(r.start,1,r.updatedAt+732*DAY) and W.ValidRaidTimeZone(r.zone)
        and Int(r.generation,1,r.revision) and type(r.weekly)=="boolean" and type(r.deleted)=="boolean"
        and (r.deleted or r.weekly or r.start>r.updatedAt)
end
 
 
P.classes={{"DRUID","Druid"},{"HUNTER","Hunter"},{"MAGE","Mage"},{"PALADIN","Paladin"},
    {"PRIEST","Priest"},{"ROGUE","Rogue"},{"SHAMAN","Shaman"},{"WARLOCK","Warlock"},{"WARRIOR","Warrior"}}
local classes,roles={},{}
for _,entry in ipairs(P.classes) do classes[entry[1]]=entry[2] end
for _,entry in ipairs(W.LootRoles) do roles[entry[1]]=entry[2] end
local function ClassID(value)
    if W.IsPublic(value) and type(value)=="string" then
        local id=value:upper()
        if classes[id] then return id end
    end
end
function P.ClassName(id,member)
    local info=W.roster and W.roster[member]
    return classes[id] or classes[info and ClassID(info.class)] or "—"
end
function P.ValidSelection(class,role)
    return classes[class]~=nil and roles[role]~=nil
end
function P.SignupDefaults()
    local db=WendigoGamingDB
    local saved=db and type(db.pvpSignupDefaults)=="table" and db.pvpSignupDefaults[W.player]
    if type(saved)=="table" and classes[saved.class] and (saved.role==nil or roles[saved.role]) then return saved.class,saved.role end
    local info=W.roster and W.roster[W.player]
    if UnitClass then
        local ok,_,id=pcall(UnitClass,"player")
        if ok and ClassID(id) then return ClassID(id) end
    end
    return info and ClassID(info.class) or nil
end
function P.SetSignupDefaults(class,role,fromSignup)
    if not W.player or not classes[class] or (role and not roles[role]) then return false end
    local db=WendigoGamingDB
    if type(db.pvpSignupDefaults)~="table" then db.pvpSignupDefaults={} end
    local prior=db.pvpSignupDefaults[W.player]
    if fromSignup and type(prior)=="table" and prior.explicit and classes[prior.class]
        and (prior.role==nil or roles[prior.role]) then return true end
    db.pvpSignupDefaults[W.player]={class=class,role=role or nil,explicit=not fromSignup}
    return true
end

local answers={going=true,bench=true,[""]=true}
function W.ValidPvPSignup(r)
    return ValidHeader(r) and Name(r.member) and EventKey(r.event,r.updatedAt)
        and r.id==r.event..":"..r.member and Int(r.start,r.updatedAt+1,r.updatedAt+732*DAY)
        and Int(r.generation,1,1099511627776) and answers[r.status]==true
        and (r.class==nil and r.role==nil or r.status~="" and P.ValidSelection(r.class,r.role))
end

 
 
local function Split(text)
    if type(text)~="string" or #text>1600 then return end
    local t={}
    for v in (text.."|"):gmatch("(.-)|") do
        if #t>=32 then return end
        t[#t+1]=v
    end
    return t
end
function W.SerializePvPProfile(r)
    local out={"@PvPProfile",r.member,r.revision,r.updatedAt,r.week,r.since}
    for _,k in ipairs(P.columns) do out[#out+1]=r[k] or "" end
    for _,h in ipairs(r.highlights) do out[#out+1]=table.concat({h.at,h.kind,h.where,h.value},",") end
    return table.concat(out,"|")
end
function W.DeserializePvPProfile(text)
    local t=Split(text)
    local last=6+#P.columns
    if not t or t[1]~="@PvPProfile" or #t<last or #t>last+6 then return end
    local r={id=t[2],member=t[2],revision=tonumber(t[3]),updatedAt=tonumber(t[4]),
        week=tonumber(t[5]),since=tonumber(t[6]),highlights={}}
    for i,key in ipairs(P.columns) do
        local v=t[6+i]
        if v~="" then
            if not v:match("^%d+$") then return end
            r[key]=tonumber(v)
        end
    end
    for i=last+1,#t do
        local at,kind,where,value=t[i]:match("^(%d+),(%a+),(%a+),(%d+)$")
        r.highlights[#r.highlights+1]={at=tonumber(at),kind=kind,where=where,value=tonumber(value)}
    end
    if W.ValidPvPProfile(r) then return r end
end
function W.SerializePvPEvent(r)
    return table.concat({"@PvPEvent",r.id,r.owner,r.revision,r.updatedAt,r.generation,r.start,r.weekly and 1 or 0,
        r.zone,r.mask,r.deleted and 1 or 0,r.title,r.note},"|")
end
function W.DeserializePvPEvent(text)
    local t=Split(text)
    if not t or t[1]~="@PvPEvent" or #t~=13 or not t[8]:match("^[01]$") or not t[11]:match("^[01]$") then return end
    local r={id=t[2],owner=t[3],revision=tonumber(t[4]),updatedAt=tonumber(t[5]),generation=tonumber(t[6]),
        start=tonumber(t[7]),weekly=t[8]=="1",zone=t[9],mask=tonumber(t[10]),deleted=t[11]=="1",title=t[12],note=t[13]}
    if W.ValidPvPEvent(r) then return r end
end
function W.SerializePvPSignup(r)
    local out={"@PvPSignup",r.event,r.member,r.revision,r.updatedAt,r.generation,r.start,r.status}
    if r.class then out[9],out[10]=r.class,r.role end
    return table.concat(out,"|")
end
function W.DeserializePvPSignup(text)
    local t=Split(text)
    if not t or t[1]~="@PvPSignup" or (#t~=8 and #t~=10) then return end
    local r={id=t[2]..":"..t[3],event=t[2],member=t[3],revision=tonumber(t[4]),updatedAt=tonumber(t[5]),
        generation=tonumber(t[6]),start=tonumber(t[7]),status=t[8],class=t[9],role=t[10]}
    if W.ValidPvPSignup(r) then return r end
end

local function MoreRecent(kind,r,old)
    if kind=="PvPEvent" and r.deleted~=old.deleted then return r.deleted end
    if kind=="PvPSignup" then
        if r.generation~=old.generation then return r.generation>old.generation end
        if r.start~=old.start then return r.start>old.start end
    end
     
     
    if kind=="PvPProfile" and r.week~=old.week and r.updatedAt~=old.updatedAt then return r.updatedAt>old.updatedAt end
    if r.revision~=old.revision then return r.revision>old.revision end
    if r.updatedAt~=old.updatedAt then return r.updatedAt>old.updatedAt end
    local write=W["Serialize"..kind]
    return write(r)>write(old)
end
local function Count(field,rows)
    local count=W.SyncCount(field)
    if count then return count end
    count=0
    for _ in pairs(rows) do count=count+1 end
    return count
end
for kind,scope in pairs(scopes) do
    local field=scope.field
    local valid=W["Valid"..kind]
    W[kind.."List"]=function()
        local records={}
        for key,r in pairs(W.data and W.data[field] or {}) do
            if valid(r) and r.id==key then records[#records+1]=r end
        end
        table.sort(records,function(a,b) return a.id<b.id end)
        return records
    end
    W["Merge"..kind]=function(r,live)
        local data=W.EnsurePvP()
        if not data or not valid(r) or Expired(kind,r,GetServerTime()) then return false end
        local rows=data[field]
        local old=rows[r.id]
        if valid(old) and not MoreRecent(kind,r,old) then return false end
        if not old and Count(field,rows)>=scope.limit then return W.SyncFull(field) end
        rows[r.id]=r
        if kind=="PvPProfile" then boards=nil;checked[r]=true else eventsCache=nil end
        W.SyncChanged(field,r.id)
        local eventChange=kind~="PvPProfile"
        if W.receivingSync then W.SyncRefresh(eventChange and "pvpEvents" or "pvp",live)
        else
            if W.RefreshPvP then W.RefreshPvP(eventChange and "events" or "profiles") end
            if eventChange and W.RefreshHomeAgenda then W.RefreshHomeAgenda(nil,"pvp") end
        end
        return true
    end
end
function P.Save(kind,r)
    if not P.CanParticipate() or (r.member or r.owner)~=W.player then return false end
    if not W["Merge"..kind](r,true) then return false end
    W["Broadcast"..kind](r)
    return true
end

local function Occurrence(r,now)
    if not W.ValidPvPEvent(r) or r.deleted or not Current(r.owner) then return end
    return W.NextCalendarStart(r,now)
end
function P.Event(id)
    local record=W.data and W.data.pvpEvents and W.data.pvpEvents[id]
    local now=Now()
    local start=now and Occurrence(record,now)
    if start then return record,start end
end
function P.SaveEvent(draft)
    if not P.CanParticipate() then return false,"Wait for your guild roster to load." end
    local data=W.EnsurePvP()
    local now=Now()
    if not now or type(draft)~="table" then return false,"The game clock is unavailable." end
    local id=draft.id
    local old=id and data.pvpEvents[id]
    if id and (not W.ValidPvPEvent(old) or old.owner~=W.player or old.deleted) then
        return false,"Only the host can edit an active event."
    end
    if old and draft.revision and draft.revision~=old.revision then return false,"The event changed. Reopen it to edit." end
    if not Int(draft.mask,1,31) then return false,"Choose at least one PvP activity." end
    if not Text(draft.title,56) or not Text(draft.note or "",220) then return false,"Shorten the title or note and remove any links." end
    if not W.ValidRaidTimeZone(draft.zone) then return false,"Choose a time zone." end
    if not Int(draft.start,now+1,now+732*DAY) then return false,"Choose a future date within two years." end
    local weekly=draft.weekly==true
    local zone=draft.zone
    if weekly and (zone=="AEDT" or zone=="AEST") then zone=W.SydneyRaidZone end
    local previous=old and W.NextCalendarStart(old,now)
    if old and not previous then return false,"This event has ended. Create a new event instead." end
    local same=old and previous==draft.start and old.weekly==weekly and (not weekly or old.zone==zone)
    local title=W.Trim(draft.title)
    if title=="" then
        local names=P.ActivityText(draft.mask)
        title=#names<=56 and names or "Guild PvP"
    end
    if not id then
        local prefix=W.player..":"..now..":"
        local seq=1
        while data.pvpEvents[prefix..seq] do seq=seq+1 end
        id=prefix..seq
    end
    local revision=old and old.revision+1 or 1
    local r={id=id,owner=W.player,revision=revision,updatedAt=now,start=same and old.start or draft.start,
        weekly=weekly,zone=zone,title=title,note=W.Trim(draft.note),mask=draft.mask,deleted=false,
        generation=same and old.mask==draft.mask and old.generation or revision}
    if not P.Save("PvPEvent",r) then return false,"Could not save the event. Check the event details and guild sync." end
    return true,id
end
function P.CancelEvent(id,revision)
    local old=P.Event(id)
    if not old or old.owner~=W.player then return false,"Only the host can cancel this event." end
    if revision and revision~=old.revision then return false,"The event changed. Open it again." end
    local r={}
    for key,v in pairs(old) do r[key]=v end
    r.revision,r.updatedAt,r.deleted=old.revision+1,Now(),true
    if P.Save("PvPEvent",r) then return true end
    return false,"Could not cancel this event."
end
function P.Respond(id,start,status,generation,class,role)
    local e,upcoming=P.Event(id)
    if not e or start~=upcoming or generation and generation~=e.generation then return false,"This event has changed. Check the next start time." end
    if not P.CanParticipate() or not answers[status] then return false,"Choose a valid signup." end
    local key=id..":"..W.player
    local old=W.data.pvpSignups[key]
    if not W.ValidPvPSignup(old) then old=nil end
    local same=old and old.generation==e.generation and old.start==start
    if status=="" then
        class,role=nil,nil
    elseif class==nil and role==nil then
        if same and old.class then class,role=old.class,old.role
        else
            class,role=P.SignupDefaults()
            if not role then class=nil end
        end
    elseif not P.ValidSelection(class,role) then
        return false,"Choose a class and role to sign up."
    end
    if same and old.status==status and old.class==class and old.role==role then return true end
    if P.Save("PvPSignup",{id=key,event=id,member=W.player,revision=old and old.revision+1 or 1,
        updatedAt=Now(),start=start,status=status,generation=e.generation,class=class,role=role}) then
        if class then P.SetSignupDefaults(class,role,true) end
        return true
    end
    return false,"Could not save this signup. Check guild sync."
end

 
 
function P.Upcoming()
    local events,byID={},{}
    local now=Now()
    if not W.data or not now then return events,byID end
    if eventsCache and eventsCache.data==W.data and eventsCache.player==W.player and now>=eventsCache.at
        and now<eventsCache.untilAt then return eventsCache.events,eventsCache.byID end
    for id,r in pairs(W.data.pvpEvents or {}) do
        local start=Occurrence(r,now)
        if start and r.id==id then
            local e={id=id,record=r,start=start,going={},bench={},mine=""}
            byID[id]=e
            events[#events+1]=e
        end
    end
    if #events>0 then
        for key,r in pairs(W.data.pvpSignups or {}) do
            local e=type(r)=="table" and byID[r.event]
            if e and e.start==r.start and r.generation==e.record.generation and key==r.id and W.ValidPvPSignup(r)
                and r.status~="" and Current(r.member) then
                local list=e[r.status]
                list[#list+1]=r
                if W.player==r.member then e.mine,e.mySignup=r.status,r end
            end
        end
    end
    table.sort(events,function(a,b)
        if a.start~=b.start then return a.start<b.start end
        return a.id<b.id
    end)
    eventsCache={data=W.data,player=W.player,at=now,untilAt=events[1] and events[1].start or math.huge,events=events,byID=byID}
    return events,byID
end
function P.Signups(e)
    if e.sorted then return e.sorted end
    local result={}
    local function Earlier(a,b)
        if a.updatedAt~=b.updatedAt then return a.updatedAt<b.updatedAt end
        return a.member<b.member
    end
    for _,list in ipairs({e.going,e.bench}) do
        table.sort(list,Earlier)
        for _,r in ipairs(list) do result[#result+1]=r end
    end
    e.sorted=result
    return result
end

local function Directory()
    local week=P.Week()
    if boards and boards.data==W.data and boards.week==week then return boards end
    local board={data=W.data,week=week,profiles={},sorted={},codes={}}
    for member,r in pairs(W.data and W.data.pvpProfiles or {}) do
        if Current(member) and type(r)=="table" and member==r.member and (checked[r] or W.ValidPvPProfile(r)) then
            checked[r]=true
            board.profiles[#board.profiles+1]=r
        end
    end
    boards=board
    return board
end
local function Latest(a,b)
    if a.at~=b.at then return a.at>b.at end
    if a.member~=b.member then return a.member<b.member end
    return a.order<b.order
end
function P.Highlights()
    local board=Directory()
    if board.highlights then return board.highlights end
    local rows={}
    for _,r in ipairs(board.profiles) do
        for i,h in ipairs(r.highlights) do
            if #rows<50 or h.at>=rows[50].at then
                local item={member=r.member,kind=h.kind,value=h.value,where=h.where,at=h.at,order=i}
                local lo,hi=1,#rows+1
                while lo<hi do
                    local mid=floor((lo+hi)/2)
                    if Latest(item,rows[mid]) then hi=mid else lo=mid+1 end
                end
                if lo<=50 then table.insert(rows,lo,item);rows[51]=nil end
            end
        end
    end
    board.highlights=rows
    return rows
end
local sorts={rank=true,name=true,hk=true,ab=true,wsg=true,di=true,av=true}
local function Sorted(board,week,sort,ascending)
    local rows={}
    local prefix=week and "week" or ""
    for _,r in ipairs(board.profiles) do
        if not week or r.week==week then
            local name=W.DisplayName(r.member)
            local row={member=r.member,name=name,search=name:lower(),rank=r.rank,points=r.points,profile=r,week=week}
            for _,k in ipairs(P.stats) do row[k]=r[prefix..k] end
            rows[#rows+1]=row
        end
    end
    table.sort(rows,function(a,b)
        local av,bv=a[sort],b[sort]
        if av==bv and sort=="rank" then av,bv=a.points,b.points end
        if av==nil and bv~=nil then return false end
        if bv==nil and av~=nil then return true end
        if av~=bv then
            if ascending then return av<bv end
            return av>bv
        end
        if a.hk~=b.hk then return (a.hk or -1)>(b.hk or -1) end
        return a.member<b.member
    end)
    for i,row in ipairs(rows) do row.place=i end
    return rows
end
function P.Leaderboard(period,sort,ascending,query)
    local board=Directory()
    local week=period=="week" and board.week
    if not sorts[sort] then sort=week and "hk" or "rank" end
     
    local slot=not ascending and (week and sort=="hk" and "week" or not week and sort=="rank" and "all") or "extra"
    local code=(week and "week" or "all")..sort..(ascending and "+" or "-")
    local rows=board.sorted[slot]
    if not rows or board.codes[slot]~=code then
        rows=Sorted(board,week,sort,ascending)
        board.codes[slot]=code;board.sorted[slot]=rows
    end
    local search=W.Trim(query):lower():gsub("%-"," ")
    if search=="" then return rows end
    local visible={}
    for i,row in ipairs(rows) do
        if row.search:find(search,1,true) then visible[#visible+1]=row end
    end
    return visible
end
