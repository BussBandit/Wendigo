local _,W=...
W.MAX_RAID_SCHEDULES=2000
W.MAX_RAID_RESPONSES=20000
local DAY,WEEK=86400,604800
local floor=math.floor
local waitingData,waiting,byGroup,wake
function W.EnsureRaidSchedules()
    local data=W.data
    if waitingData~=data then
        if wake and wake.timer then wake.timer:Cancel() end
        waitingData,waiting,byGroup,wake=data,{},nil,nil
    end
    if not data then return end
    if type(data.raidSchedules)~="table" then data.raidSchedules={} end
    if type(data.raidResponses)~="table" then data.raidResponses={} end
    return data
end

local function Int(n,min,max)
    return W.IsPublic(n) and type(n)=="number" and n>=min and n<=max and n%1==0
end
local function Now()
    local stamp=GetServerTime and GetServerTime()
    if Int(stamp,1,4102444799) then return stamp end
end
local function Text(s,limit)
    return W.IsPublic(s) and type(s)=="string" and #s<=limit and not s:find("[%z\001-\031\127|]")
end
local function Name(s) return Text(s,100) and W.Normalize(s)==s end
local function Count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end

W.DefaultRaidTimeZone="AEDT"
W.SydneyRaidZone="Sydney"
W.RaidTimeZones={}
local zoneSeconds={}
local function AddZone(minutes,name)
    local total=math.abs(minutes)
    local offset=string.format("UTC%s%02d",minutes<0 and "-" or "+",floor(total/60))
    if total%60~=0 then offset=offset..string.format(":%02d",total%60) end
    local id=name or offset
    local label=name and minutes~=0 and name.." ("..offset..")" or id
    zoneSeconds[id]=minutes*60
    W.RaidTimeZones[#W.RaidTimeZones+1]={id,label}
end
AddZone(660,"AEDT")
W.RaidTimeZones[#W.RaidTimeZones+1]={W.SydneyRaidZone,"Sydney (auto)"}
AddZone(600,"AEST")
AddZone(630,"ACDT")
AddZone(570,"ACST")
AddZone(480,"AWST")
AddZone(780,"NZDT")
AddZone(720,"NZST")
AddZone(0,"UTC")
local fractional={[-570]=true,[-210]=true,[-150]=true,[210]=true,[270]=true,[330]=true,
    [345]=true,[390]=true,[525]=true,[570]=true,[630]=true,[765]=true,[825]=true}
for minutes=-12*60,14*60,15 do
    if minutes~=0 and (minutes%60==0 or fractional[minutes]) then AddZone(minutes) end
end
W.WeeklyTimeZones={{W.SydneyRaidZone,"Sydney (auto)"}}
for _,choice in ipairs(W.RaidTimeZones) do
    local zone=choice[1]
    if zone~=W.SydneyRaidZone and zone~="AEDT" and zone~="AEST" then W.WeeklyTimeZones[#W.WeeklyTimeZones+1]=choice end
end
function W.ValidRaidTimeZone(zone)
    return W.IsPublic(zone) and type(zone)=="string" and (zone==W.SydneyRaidZone or zoneSeconds[zone]~=nil)
end

 
 
local function Years(y)
    y=y-1
    return 365*y+floor(y/4)-floor(y/100)+floor(y/400)
end
local monthDays={0,31,59,90,120,151,181,212,243,273,304,334}
local function MonthStart(y,m)
    local day=Years(y)-Years(1970)+monthDays[m]
    if m>2 and Years(y+1)-Years(y)==366 then day=day+1 end
    return day
end
local function CalendarStamp(y,m,d,h,minute)
    if not Int(y,1970,2099) or not Int(m,1,12) or not Int(d,1,31) or not Int(h,0,23) or not Int(minute,0,59) then return end
    local day=MonthStart(y,m)+d-1
    local stamp=day*DAY+h*3600+minute*60
    local ok,v=pcall(date,"!*t",stamp)
    if ok and v and v.month==m and v.day==d then return stamp end
end

 
 
local AEST,AEDT=zoneSeconds.AEST,zoneSeconds.AEDT
local seasons={}
local function Transition(year,month)
    local day=MonthStart(year,month)
    return (day+(-day-4)%7)*DAY-8*3600
end
local function SydneyOffset(stamp)
    local day=floor(stamp/DAY)
    local year=1970+floor(day/365.2425)
    if day<MonthStart(year,1) then year=year-1
    elseif day>=MonthStart(year+1,1) then year=year+1 end
    local season=seasons[year]
    if not season then
        season={ends=Transition(year,4),starts=Transition(year,10)}
        seasons[year]=season
    end
    return stamp>=season.ends and stamp<season.starts and AEST or AEDT
end
local function FromSydney(wall,recurring)
     
     
    if SydneyOffset(wall-AEDT)==AEDT then return wall-AEDT end
    if recurring or SydneyOffset(wall-AEST)==AEST then return wall-AEST end
    return nil,"Sydney skips 02:00 to 02:59 on this date. Choose another time."
end
function W.RaidSydneyAbbreviation(stamp)
    return SydneyOffset(stamp)==AEDT and "AEDT" or "AEST"
end

function W.RaidTimeLabel()
    return "Local time"
end
function W.RaidTimestamp(day,clock,zone)
    if W.IsPublic(zone) and zone==nil then zone=W.DefaultRaidTimeZone end
    if not W.ValidRaidTimeZone(zone) then return nil,"Choose a valid time zone." end
    if not Text(day,10) or not Text(clock,5) then return nil,"Use YYYY-MM-DD and HH:MM." end
    local y,m,d=day:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    local h,n=clock:match("^(%d%d):(%d%d)$")
    local stamp=CalendarStamp(tonumber(y),tonumber(m),tonumber(d),tonumber(h),tonumber(n))
    if not stamp then return nil,"Use a valid date (YYYY-MM-DD) and 24-hour time (HH:MM)." end
    if zone==W.SydneyRaidZone then return FromSydney(stamp) end
    return stamp-zoneSeconds[zone]
end
function W.RaidDate(format,stamp,zone)
    if not W.IsPublic(stamp) or not W.IsPublic(zone) then return "" end
    if stamp==nil then stamp=Now() end
    if not Int(stamp,1,4102444799) or not W.IsPublic(format) or type(format)~="string" then return "" end
     
     
    if zone~=nil then
        if not W.ValidRaidTimeZone(zone) then return "" end
        format,stamp="!"..format,stamp+(zoneSeconds[zone] or SydneyOffset(stamp))
    end
    local ok,value=pcall(date,format,stamp)
    return ok and value or ""
end

 
 
local layouts={}
local dayFirstZones={Sydney=true,AEDT=true,AEST=true,ACST=true,ACDT=true,AWST=true,NZDT=true,NZST=true}
local yearFirstLanguages={zhCN=true,zhTW=true,jaJP=true,koKR=true}
local function LocalMinutes(stamp)
     
     
    local t=W.RaidDate("*t",stamp)
    if type(t)~="table" then return end
    local wall=CalendarStamp(t.year,t.month,t.day,t.hour,t.min)
    if wall then return floor(wall/60)-floor(stamp/60) end
end
local function DetectLayout()
    local locale=GetLocale and GetLocale()
    local now=Now()
    local zone=W.RaidDate("%Z",now)
    zone=type(zone)=="string" and zone:lower() or ""
    local australian=dayFirstZones[zone:upper()] or zone:find("australia",1,true) or zone:find("tasmania",1,true)
        or zone:find("aus ",1,true)==1 or zone:find("new zealand",1,true) or zone:find("e. australia",1,true)
        or zone:find("lord howe",1,true) or zone:find("cen. australia",1,true) or zone:find("w. australia",1,true)
    local minutes=now and LocalMinutes(now)
    if australian and (not minutes or minutes>=390 and minutes<=825) or locale=="enAU" or locale=="enNZ" then return "dmy","/" end
     
     
     
    if yearFirstLanguages[locale] or zone:find("tokyo",1,true) or zone:find("china",1,true)
        or zone:find("korea",1,true) or zone:find("taipei",1,true) then return "ymd","-" end
    local english=not locale or locale=="enUS" or locale=="enGB"
    if english and (minutes==525 or minutes==570 or minutes==600 or minutes==630 or minutes==660 or
        minutes==720 or minutes==765 or minutes==780 or minutes==825 or
        minutes==480 and not zone:find("philippine",1,true)) then return "dmy","/" end
    local ok,sample=pcall(date,"%x",1006473600)  
    local order,sep
    if ok and W.IsPublic(sample) and type(sample)=="string" then
        local a,delimiter,b,c=sample:match("^(%d+)([./%-])(%d+)[./%-](%d+)$")
        a,b,c=tonumber(a),tonumber(b),tonumber(c)
        if a and b and c then
            sep=delimiter
            if a==2001 or a==1 then order="ymd"
            elseif a==11 then order="mdy"
            elseif b==11 then order="dmy" end
        end
    end
    if order=="mdy" or not order then
        if locale and locale~="enUS" or minutes and minutes>0 and not zone:find("philippine",1,true)
            or zone:find("gmt standard",1,true) or zone=="bst" or zone=="gmt" then return "dmy","/" end
    end
    if not order then
        if locale=="enUS" then order="mdy"
        else order="dmy" end
    end
    return order,sep
end
local function LocalLayout(preference,zone)
    local key=preference or W.settings and W.settings.raidDateFormat or "auto"
    if key=="auto" and W.IsPublic(zone) and dayFirstZones[zone] then key="dmy" end
    if layouts[key] then return layouts[key] end
    local order,sep=key
    if key=="auto" then order,sep=DetectLayout() end
    sep=sep or (order=="ymd" and "-" or "/")
    local parts=order=="mdy" and {"MM","DD","YYYY"} or order=="ymd" and {"YYYY","MM","DD"} or {"DD","MM","YYYY"}
    local formats={DD="%d",MM="%m",YYYY="%Y"}
    local layout={order=order,label=table.concat(parts,sep),short=order=="mdy" and "%b %d" or order=="ymd" and "%m"..sep.."%d" or "%d %b"}
    layout.format=table.concat({formats[parts[1]],formats[parts[2]],formats[parts[3]]},sep)
    layout.long=order=="ymd" and layout.format or layout.short.." %Y"
    layout.compact=layout.format:gsub("%%Y","%%y")
    layouts[key]=layout
    return layout
end
function W.RaidDateHint(zone) return LocalLayout(nil,zone).label end
function W.RaidInputDate(stamp,zone) return W.RaidDate(LocalLayout(nil,zone).format,stamp,zone) end
local function ParseClock(clock)
    if not Text(clock,10) then return end
    local h,m,period=clock:upper():match("^%s*(%d%d?):(%d%d)%s*(%a*)%s*$")
    h,m=tonumber(h),tonumber(m)
    if not h or m>59 or h>23 then return end
    if period~="" then
        if h<1 or h>12 or (period~="AM" and period~="PM") then return end
        h=h%12+(period=="PM" and 12 or 0)
    end
    return h,m
end
function W.ClockText(clock)
    local hour,minute=ParseClock(clock)
    if not hour then return clock end
    if W.settings and W.settings.timeFormat=="12h" then
        return string.format("%d:%02d %s",(hour+11)%12+1,minute,hour<12 and "AM" or "PM")
    end
    return string.format("%02d:%02d",hour,minute)
end
 
function W.DisplayDate(format,stamp,zone)
    if format:find("%d/%m/%y",1,true) then
        format=format:gsub("%%d/%%m/%%y",function() return LocalLayout(nil,zone).compact end)
    elseif format:find("%d %b %Y",1,true) then
        format=format:gsub("%%d %%b %%Y",function() return LocalLayout(nil,zone).long end)
    elseif format:find("%d %b",1,true) then
        format=format:gsub("%%d %%b",function() return LocalLayout(nil,zone).short end)
    end
    local value=W.RaidDate(format,stamp,zone)
    if W.settings and W.settings.timeFormat=="12h" and format:find("%H:%M",1,true) then
        value=value:gsub("%d%d:%d%d",W.ClockText,1)
    end
    return value
end
function W.RaidLocalDay(stamp,year)
    local fmt=LocalLayout()
    return W.RaidDate("%a "..(year and fmt.format or fmt.short),stamp)
end
function W.CalendarDateISO(day,zone,preference)
    if not Text(day,10) then return end
    local a,b,c=day:match("^(%d+)[./%-](%d+)[./%-](%d+)$")
    if a and #a==4 then  
        return string.format("%s-%02d-%02d",a,tonumber(b),tonumber(c))
    elseif c and #c==4 and LocalLayout(preference,zone).order~="ymd" then
        if LocalLayout(preference,zone).order=="dmy" then a,b=b,a end
        return string.format("%s-%02d-%02d",c,tonumber(a),tonumber(b))
    end
end
function W.ConvertCalendarDate(day,oldZone,newZone,previous)
    local iso=W.CalendarDateISO(day,oldZone,previous)
    local stamp=iso and W.RaidTimestamp(iso,"12:00","UTC")
    return stamp and W.RaidDate(LocalLayout(nil,newZone).format,stamp,"UTC") or day
end
function W.RaidEditorTimestamp(day,clock,zone,preference)
    local h,m=ParseClock(clock)
    if not h then return nil,"Enter a time such as 20:00 or 8:00 PM." end
    local iso=W.CalendarDateISO(day,zone,preference)
    local stamp,err=W.RaidTimestamp(iso,string.format("%02d:%02d",h,m),zone)
    if not stamp then
        if err:find("YYYY",1,true) then return nil,"Enter a valid date using "..W.RaidDateHint(zone).."." end
        return nil,err
    end
    return stamp
end

local function Header(r)
    local now=Now()
    return now~=nil and type(r)=="table" and Int(r.revision,1,1099511627776) and Int(r.updatedAt,1,now+300)
        and Int(r.start,1,r.updatedAt+732*DAY) and Text(r.team,160) and r.team~="" and W.LootRaid(r.raid)~=nil
end
 
 
local function ScheduleKey(r,key)
    if not Text(key,305) then return false end
    local prefix=r.team..":"..r.raid..":"
    if key:sub(1,#prefix)~=prefix then return false end
    local creator,stamp,rev=key:sub(#prefix+1):match("^([^:]+):(%d+):(%d+)$")
    return Name(creator) and #stamp<=10 and #rev<=13 and Int(tonumber(stamp),1,r.updatedAt+300)
        and Int(tonumber(rev),1,r.revision)
end
function W.ValidRaidSchedule(r)
    return Header(r) and ScheduleKey(r,r.id) and Name(r.actor) and Text(r.rank,60) and r.rank~=""
        and Text(r.grant,200) and r.grant~="" and (r.grant~="admin" or W.DashboardAllowedRank(r.rank))
        and type(r.weekly)=="boolean" and Int(r.inviteMinutes,0,180) and Text(r.note,240)
        and (r.zone==nil or r.weekly and W.ValidRaidTimeZone(r.zone))
        and type(r.deleted)=="boolean" and (r.deleted or r.weekly or r.start>r.updatedAt)
end
local statuses={going=true,tentative=true,declined=true,[""]=true}
function W.ValidRaidResponse(r)
    return Header(r) and ScheduleKey(r,r.schedule) and Name(r.member) and r.id==r.schedule..":"..r.member
        and r.updatedAt<r.start and statuses[r.status]==true
end
local schemas={
    RaidSchedule={"id","team","raid","actor","rank","grant","revision","updatedAt","start","weekly","inviteMinutes","note","deleted"},
    RaidResponse={"schedule","team","raid","member","revision","updatedAt","start","status"},
}
local numeric={revision=true,updatedAt=true,start=true,inviteMinutes=true}
for kind,keys in pairs(schemas) do
    W["Serialize"..kind]=function(r)
        local fields={"@"..kind}
        for _,key in ipairs(keys) do fields[#fields+1]=tostring(r[key]) end
        if kind=="RaidSchedule" and r.zone then fields[#fields+1]=r.zone end
        return table.concat(fields,"|")
    end
    W["Deserialize"..kind]=function(text)
        if type(text)~="string" or #text>1800 then return end
        local fields={}
        for field in (text.."|"):gmatch("(.-)|") do fields[#fields+1]=field end
        local r={}
        if kind=="RaidSchedule" and #fields==#keys+2 then r.zone=table.remove(fields) end
        if #fields~=#keys+1 or fields[1]~="@"..kind then return end
        for i,key in ipairs(keys) do
            local v=fields[i+1]
            if numeric[key] then v=tonumber(v)
            elseif key=="weekly" or key=="deleted" then
                if v~="true" and v~="false" then return end
                v=v=="true"
            end
            r[key]=v
        end
        if kind=="RaidResponse" then r.id=r.schedule..":"..r.member end
        if W["Valid"..kind](r) then return r end
    end
end
local function List(field,valid)
    local data=W.EnsureRaidSchedules()
    local list={}
    for key,r in pairs(data and data[field] or {}) do if valid(r) and key==r.id then list[#list+1]=r end end
    table.sort(list,function(a,b) return a.id<b.id end)
    return list
end
function W.RaidScheduleList() return List("raidSchedules",W.ValidRaidSchedule) end
function W.RaidResponseList() return List("raidResponses",W.ValidRaidResponse) end
local function Changed(record)
    if W.RefreshLootUI then
        if record then W.RefreshLootUI("schedules") else W.RefreshLootUI() end
    end
    if W.RefreshRaidSchedules then W.RefreshRaidSchedules() end
    if W.RefreshHomeAgenda and (not record or not record.member or record.member==W.player) then W.RefreshHomeAgenda(nil,"raids") end
end
local function Commit(field,r,limit,live)
    local data=W.data
    if not data[field][r.id] and (W.SyncCount(field) or Count(data[field]))>=limit then return W.SyncFull(field) end
    data[field][r.id]=r
     
     
    if field=="raidSchedules" then
        byGroup=nil
        data.raidScheduleClock=math.max(data.raidScheduleClock or 0,r.revision)
    end
    W.SyncChanged(field,r.id)
    if W.receivingSync then
        local otherReply=field=="raidResponses" and r.member~=W.player
        W.SyncRefresh(otherReply and "raidReplies" or "schedules",live)
    else Changed(r) end
    return true
end
local function Newer(r,old)
    if not old then return true end
     
     
    if r.deleted~=old.deleted then return r.deleted end
    if r.revision~=old.revision then return r.revision>old.revision end
    if r.actor~=old.actor then return r.actor>old.actor end
    if r.updatedAt~=old.updatedAt then return r.updatedAt>old.updatedAt end
    local serialize=r.actor and W.SerializeRaidSchedule or W.SerializeRaidResponse
    return serialize(r)>serialize(old)
end
function W.MergeRaidSchedule(r,live)
    local data=W.EnsureRaidSchedules()
    if not data or not W.ValidRaidSchedule(r) then return false end
    local old=data.raidSchedules[r.id]
    if W.ValidRaidSchedule(old) and not Newer(r,old) then return false end
    local allowed=W.RaidScheduleAuthority(r,live)
    if allowed==nil then
        local entry=waiting[r.id]
        if entry and Newer(r,entry.record) or not entry and Count(waiting)<256 then
            waiting[r.id]={record=r,live=live}
        end
        return false
    end
    return allowed and Commit("raidSchedules",r,W.MAX_RAID_SCHEDULES,live)
end
function W.RetryRaidSchedules()
    if waitingData~=W.data or not waiting then return end
    for id,entry in pairs(waiting) do
        if W.RaidScheduleAuthority(entry.record,entry.live)~=nil then
            waiting[id]=nil
            W.MergeRaidSchedule(entry.record,entry.live)
        end
    end
end

 
 
local function WakeAt(stamp,now)
    if not stamp or stamp<=now or wake and wake.data==W.data and wake.stamp<=stamp then return end
    if wake and wake.timer then wake.timer:Cancel() end
    local entry={stamp=stamp,data=W.data}
    wake=entry
    local function Tick()
        if wake~=entry then return end
        wake=nil
        if entry.data==W.data then Changed() end
    end
    if C_Timer.NewTimer then entry.timer=C_Timer.NewTimer(stamp-now,Tick)
    else C_Timer.After(stamp-now,Tick) end
end
 
 
local function SydneySeries(r)
    return r.weekly and (not r.zone or r.zone==W.SydneyRaidZone)
end
local function SydneyWall(r)
    return r.start+SydneyOffset(r.start)
end
local function NextStart(r,now,includePrevious)
    if r.start>now then return r.start end
    if not r.weekly then return end
    if not SydneySeries(r) then
        local start=r.start+(floor((now-r.start)/WEEK)+1)*WEEK
        return start,includePrevious and start-WEEK or nil
    end
     
     
    local wall=SydneyWall(r)
    local n=math.max(1,floor((now-r.start-3600)/WEEK)+1)
    local start=FromSydney(wall+n*WEEK,true)
    if start<=now then
        n=n+1
        start=FromSydney(wall+n*WEEK,true)
    end
    if includePrevious then return start,n==1 and r.start or FromSydney(wall+(n-1)*WEEK,true) end
    return start
end
W.NextCalendarStart=NextStart
local function GroupSchedules(team,raid)
    if not byGroup then
        byGroup={}
        for key,r in pairs(W.data.raidSchedules) do
            if W.ValidRaidSchedule(r) and key==r.id and not r.deleted then
                local id=r.team..":"..r.raid
                byGroup[id]=byGroup[id] or {}
                byGroup[id][#byGroup[id]+1]=r
            end
        end
    end
    return byGroup[team..":"..raid] or {}
end
function W.RaidSchedules(team,raid,includePast)
    local list={}
    local now=Now()
    if not now or not W.EnsureRaidSchedules() or not W.LootRaidEnabled(W.LootConfig(team),raid) then return list end
    local leader=W.CanEditLootRoster(team,raid)
    if not leader and not (W.CanViewLoot() and W.LootRosterEntry(team,raid,W.player)) then return list end
    local boundary
    for _,r in ipairs(GroupSchedules(team,raid)) do
        local start,previous=NextStart(r,now,includePast)
        if not start and includePast and leader and r.start>now-WEEK then start=r.start end
        if start and W.RaidScheduleAuthority(r,false) then
            local invite=start-r.inviteMinutes*60
            list[#list+1]={id=r.id,team=team,raid=raid,start=start,firstStart=r.start,weekly=r.weekly,
                previousStart=previous,zone=r.zone or (r.weekly and W.SydneyRaidZone or nil),
                inviteMinutes=r.inviteMinutes,inviteAt=invite,note=r.note,actor=r.actor,revision=r.revision,updatedAt=r.updatedAt}
            local nextTime=invite>now and invite or start>now and start or start+WEEK
            if not boundary or nextTime<boundary then boundary=nextTime end
        end
    end
    table.sort(list,function(a,b)
        if (a.start>now)~=(b.start>now) then return a.start>now end
        if a.start~=b.start then return a.start<b.start end
        return a.id<b.id
    end)
    WakeAt(boundary,now)
    return list
end
function W.NextRaid(team,raid)
    return W.RaidSchedules(team,raid)[1]
end
local function Current(id,team,raid,expected)
    local data=W.EnsureRaidSchedules()
    local old=data and data.raidSchedules[id]
    if not W.ValidRaidSchedule(old) or old.deleted or old.team~=team or old.raid~=raid then return end
    if type(expected)=="table" then
        if expected.id~=id or expected.actor~=old.actor or expected.revision~=old.revision then return end
    elseif expected~=nil and expected~=old.revision then return end
    return old
end
local function Conflicts(a,b)
    if a.start==b.start then return true end
    if a.start>b.start then a,b=b,a end
    if not a.weekly then return false end
    if NextStart(a,b.start-1)==b.start then return true end
    if not b.weekly then return false end
    if not SydneySeries(a) then a,b=b,a end
    if not SydneySeries(a) then return false end
    local wall=SydneyWall(a)
    if not SydneySeries(b) then
         
        return (wall-b.start-AEDT)%WEEK==0 or (wall-b.start-AEST)%WEEK==0
    end
    local other=SydneyWall(b)
    if (wall-other)%WEEK==0 then return true end
     
    if wall%WEEK>other%WEEK then wall,other=other,wall end
    return (floor(wall/DAY)+4)%7==0 and floor(wall%DAY/3600)==2 and (other-wall)%WEEK==3600
end
local function Save(team,raid,id,start,weekly,invite,note,expected,deleted,zone)
    local now=Now()
    if not now then return false,"Could not read the current time. Try again shortly." end
    local data=W.EnsureRaidSchedules()
    if not data or not W.CanEditLootRoster(team,raid) then return false,"Choose a raid group you lead." end
    local old=id and Current(id,team,raid,expected)
    if id and not old then return false,"This schedule changed. Select it again before saving." end
    if not deleted and (not Int(start,1,now+732*DAY) or start<=now and not (old and old.weekly and weekly and start==old.start)) then
        return false,"Choose a future start within two years."
    end
    if not Int(invite,0,180) then return false,"Invites must start 0 to 180 minutes before the raid." end
    if type(weekly)~="boolean" or type(note)~="string" or #note>240 then return false,"Use a shorter raid note." end
    if zone~=nil and not W.ValidRaidTimeZone(zone) then return false,"Choose a valid time zone." end
    if zone==nil and old then zone=old.zone end
    local revision=math.max(data.raidScheduleClock or 0,data.clock or 0,old and old.revision or 0)+1
    local r={id=id or team..":"..raid..":"..W.player..":"..now..":"..revision,
        actor=W.player,rank=W.roster[W.player].rank,revision=revision,updatedAt=now,team=team,raid=raid,
        grant=W.LootAdmin() and "admin" or W.LootConfig(team).id,start=start,weekly=weekly,
        inviteMinutes=invite,note=W.Clean(note,240),deleted=deleted}
    if weekly and zone~=W.SydneyRaidZone then r.zone=zone end
    if not deleted then
        for _,slot in ipairs(GroupSchedules(team,raid)) do
            if slot.id~=id and Conflicts(r,slot) then return false,"This group already has a raid at that time." end
        end
    end
    if not W.MergeRaidSchedule(r,true) then return false,"The schedule could not be saved. Check the team and sync status." end
    W.BroadcastRaidSchedule(r)
    return true,r.id
end
function W.SaveRaidSchedule(team,raid,id,start,weekly,inviteMinutes,note,expected,zone)
    return Save(team,raid,id,start,weekly,inviteMinutes,note or "",expected,false,zone)
end
function W.DeleteRaidSchedule(id,expected)
    local data=W.EnsureRaidSchedules()
    local old=data and data.raidSchedules[id]
    if not W.ValidRaidSchedule(old) or old.deleted then return false,"This raid schedule no longer exists." end
    local ok,result=Save(old.team,old.raid,id,old.start,old.weekly,old.inviteMinutes,"",expected,true)
    if ok then return true,nil end
    return false,result
end

 
 
local function Upcoming(id,start)
    local data=W.EnsureRaidSchedules()
    local r=data and data.raidSchedules[id]
    if W.ValidRaidSchedule(r) and not r.deleted and start and start==NextStart(r,GetServerTime())
        and W.LootRaidEnabled(W.LootConfig(r.team),r.raid) and W.RaidScheduleAuthority(r,false) then return r end
end
function W.CanRaidRespond(id,start,member)
    local r=Upcoming(id,start)
    return r~=nil and W.CanViewLoot(member) and W.LootRosterEntry(r.team,r.raid,member or W.player)~=nil
end
function W.MergeRaidResponse(r,live)
    local data=W.EnsureRaidSchedules()
    if not data or not W.ValidRaidResponse(r) then return false end
    if live and not W.CanRaidRespond(r.schedule,r.start,r.member) then return false end
    local old=data.raidResponses[r.id]
    if W.ValidRaidResponse(old) and not Newer(r,old) then return false end
    return Commit("raidResponses",r,W.MAX_RAID_RESPONSES,live)
end
function W.SetRaidResponse(id,start,status)
    if not statuses[status] or not W.CanRaidRespond(id,start) then
        return false,"Choose an upcoming raid you are assigned to."
    end
    local data=W.data
    local slot=data.raidSchedules[id]
    local key=id..":"..W.player
    local prior=data.raidResponses[key]
    local revision=math.max(slot.revision,W.ValidRaidResponse(prior) and prior.revision or 0)+1
    local r={id=key,schedule=id,team=slot.team,raid=slot.raid,member=W.player,start=start,
        revision=revision,updatedAt=GetServerTime(),status=status}
    if not W.MergeRaidResponse(r,true) then return false,"Your availability could not be saved." end
    W.BroadcastRaidResponse(r)
    return true
end
local function Response(slot,start,member)
    local answer=W.data.raidResponses[slot.id..":"..member]
    if W.ValidRaidResponse(answer) and answer.start==start and answer.member==member and answer.schedule==slot.id
        and W.CanViewLoot(member) then
        return answer.status
    end
    return ""
end
function W.RaidResponse(id,start,member)
    local r=Upcoming(id,start)
    member=member or W.player
    if not r or not W.CanViewLootProfile(r.team,r.raid,member) then return "" end
    return Response(r,start,member)
end
function W.RaidAttendance(id,start)
    local r=Upcoming(id,start)
    local answers,rows={},{}
    if r and W.CanEditLootRoster(r.team,r.raid) then
        rows=W.LootMembers(r.team,r.raid)
        for _,row in ipairs(rows) do
            local status=Response(r,start,row.member)
            if status~="" then answers[row.member]=status end
        end
    end
    return answers,rows
end
function W.RaidResponses(id,start)
    return (W.RaidAttendance(id,start))
end
