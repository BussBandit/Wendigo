local _,W=...
local C,U,P=W.UIComponents,W.LootUI,W.PvP
local window,ranking,detail,editor,wake
local OpenDetail,OpenEditor,RefreshDetail,RefreshRanking
local function Count(value)
    if value==nil then return "—" end
    local s=tostring(value):reverse():gsub("(%d%d%d)","%1,"):reverse()
    return (s:gsub("^,",""))
end
local function When(stamp,full)
    return W.RaidLocalDay(stamp,full).."  "..W.DisplayDate("%H:%M",stamp)
end
local function Label(parent,text,x,y,width,alignment,template)
    local l=C.DirectoryLabel(parent,text,x,y,width,template)
    if alignment then l:SetJustifyH(alignment) end
    return l
end
local function Muted(parent,text,x,y,width,alignment)
    return Label(parent,text,x,y,width,alignment,"GameFontHighlightSmall")
end
local function Title(parent,text,x,y,width)
    return Label(parent,text,x,y,width,nil,"GameFontNormalLarge")
end
local function Panel(parent,x,y,width,height)
    local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    f:SetSize(width,height);f:SetPoint("TOPLEFT",x,y)
    C.Backdrop(f,.04,.04,.055,.84)
    return f
end
local function Popup(name,title,width,height)
    local f=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    f:Hide();f:SetSize(width,height);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:SetFrameLevel(80)
    f:EnableMouse(true);f:SetClampedToScreen(true);f:RegisterForDrag("LeftButton")
    C.Backdrop(f,.04,.04,.055,1);W.TrackAddonWindow(f)
    f:SetScript("OnDragStart",function(self) if not W.settings.windowLocked and not W.CombatUIBlocked() then self:StartMoving() end end)
    f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f:SetScript("OnHide",function(self) self:StopMovingOrSizing();C.HideMenu() end)
    f:SetScript("OnShow",C.DismissHelp)
    f.banner=C.StoryBand(f,"pvp",12,-10,width-66,36,.29)
    f.heading=C.StoryText(f.banner,title,11,-10,width-88)
    W.PopupHeader(f,f.heading,40,f.banner)
    f.close=C.Button(f,"X",24,width-44,-13,function() f:Hide() end)
    table.insert(UISpecialFrames,name)
    return f
end
local function Blank(parent,y,width,title,hint)
    local empty=CreateFrame("Frame",nil,parent)
    empty:SetPoint("TOPLEFT",10,y);empty:SetSize(width-20,75)
    empty.head=Label(empty,title,0,0,width-20,"CENTER")
    empty.text=Muted(empty,hint,16,-25,width-52,"CENTER")
    empty.text:SetWordWrap(true)
    return empty
end
local function AccentText(label)
    W.ThemeColor(label,"SetTextColor","crimson")
    return label
end
local function CurrentProfile()
    local r=W.data and W.data.pvpProfiles and W.data.pvpProfiles[W.player]
    if W.ValidPvPProfile(r) then return r end
end
local function BuildRank()
    local f=C.StoryBand(window,"pvp",24,-55,802,106,.44)
    window.rank=f
    f.badge=f:CreateTexture(nil,"ARTWORK");f.badge:SetPoint("CENTER",f,"TOPLEFT",49,-53);f.badge:SetSize(66,77)
    f.fallback=C.ModuleMark(f,"pvp",25,-29,48)
    f.title=C.StoryText(f,"",96,-14,320,"title")
    local function Right(x,y,width,kind)
        local text=C.StoryText(f,"",x,y,width,kind);text:SetJustifyH("RIGHT");return text
    end
    f.percentage=Right(416,-16,124)
    f.trackEdge=f:CreateTexture(nil,"BORDER",nil,-1);f.trackEdge:SetPoint("TOPLEFT",96,-42);f.trackEdge:SetSize(444,13)
    f.trackEdge:SetColorTexture(.83,.62,.36,.82)
    f.track=f:CreateTexture(nil,"BORDER");f.track:SetPoint("TOPLEFT",97,-43);f.track:SetSize(442,11)
    f.track:SetColorTexture(.28,.22,.25,1)
    f.progressFill=f:CreateTexture(nil,"ARTWORK");f.progressFill:SetPoint("TOPLEFT",97,-43);f.progressFill:SetHeight(11)
    f.progressFill:SetColorTexture(.98,.62,.20,1)
    f.rpLabel=C.StoryText(f,"",96,-68,275)
    f.nextRank=Right(367,-70,173,"meta")
    local wash=f:CreateTexture(nil,"BACKGROUND",nil,1)
    if wash.SetGradient and CreateColor then
        wash:SetPoint("TOPRIGHT");wash:SetPoint("BOTTOMRIGHT");wash:SetWidth(281)
        wash:SetTexture("Interface\\Buttons\\WHITE8X8")
        wash:SetGradient("HORIZONTAL",CreateColor(.045,.022,.04,0),CreateColor(.045,.022,.04,.74))
    else
        wash:SetAllPoints(f);wash:SetColorTexture(.045,.022,.04,.18)
    end
    f.total=Right(583,-16,202)
    f.cap=Right(583,-43,202,"meta")
    f.kills=Right(583,-69,202,"meta")
    f:EnableMouse(true)
    C.Tooltip(f,"Rank Points",function() return f.info end,"ANCHOR_BOTTOM")
end
local function Rank()
    local f=window.rank
    local mine=CurrentProfile()
    local r=P.rank or mine or {}
    local rank=r.rank
    local badge=false
    if rank and rank>0 and C_Texture and C_Texture.GetAtlasInfo then
        local atlas="UI-Character-Info-Honor-Icon-"..rank
        local ok,data=pcall(C_Texture.GetAtlasInfo,atlas)
        if ok and data then badge=pcall(f.badge.SetAtlas,f.badge,atlas,false) end
    end
    f.badge:SetShown(badge);f.fallback:SetShown(not badge)
    f.title:SetText(P.RankTitle(rank))
    local fraction=r.maximum and 1 or r.threshold and r.threshold>0 and r.points and math.min(1,r.points/r.threshold)
    f.progressFill:SetWidth(math.max(1,(fraction or 0)*442));f.progressFill:SetShown((fraction or 0)>0)
    f.percentage:SetText(r.maximum and "Maximum rank" or fraction and string.format("%.1f%%",fraction*100) or "")
    f.rpLabel:SetText(rank and ("This rank   "..Count(r.points)..(r.threshold and r.threshold>0 and " / "..Count(r.threshold) or "").." RP") or "Waiting for your PvP rank")
    local nextText=r.maximum and "Highest rank reached" or r.capped and "Weekly cap reached"
        or fraction and Count(math.max(0,r.threshold-r.points)).." to rank "..(rank+1) or ""
    f.nextRank:SetText(nextText)
    f.total:SetText(Count(r.total).." total RP")
    f.cap:SetText(r.capPoints and "Weekly cap   "..Count(r.capPoints).." RP" or r.cap and "Weekly cap   Rank "..r.cap or "Weekly cap   —")
    f.kills:SetText(Count(mine and mine.hk).." honorable kills")
    f.info=(P.rank and "The bar tracks your current rank. Total RP includes points from previous ranks." or
        mine and mine.rank and "Showing your last saved rank. The game has not reported your current rank yet." or
        "Your game has not reported any rank information yet.")
    if r.cap and r.capPoints and r.total then
        f.info=f.info.."\nWeekly limit  ·  Rank "..r.cap.."  ·  "..Count(math.max(0,r.capPoints-r.total)).." RP remaining"
    end
    if mine then f.info=f.info.."\nLast change  ·  "..When(mine.updatedAt,true) end
end

local function TotalWins(row)
    if row.ab and row.wsg and row.di and row.av then return row.ab+row.wsg+row.di+row.av end
end
local function StandingTip(row)
    local p=row.profile
    local lines={"Current rank   "..Count(row.rank).."     Honorable kills   "..Count(row.hk)}
    for _,a in ipairs(P.activities) do
        if a.stat then lines[#lines+1]=a.name.." wins   "..Count(row[a.key]) end
    end
    if row.week then lines[#lines+1]="Tracked from   "..When(p.since,true) end
    lines[#lines+1]="Last change   "..When(p.updatedAt,true)
    return table.concat(lines,"\n")
end
local function HoverStanding(row)
    row:EnableMouse(true)
    C.Tooltip(row,function() return row.record.name end,function() return StandingTip(row.record) end)
end
local function RowLabel(row,r)
    row.record=r
    C.DirectoryRow(row,r.member==W.player)
end
local boardTitles={all="All time",week="This week"}
local function BuildTop(parent,x,period)
    local f=Panel(parent,x,-179,395,200)
    Title(f,boardTitles[period],14,-14,134)
    Muted(f,"TOP 5",150,-17,66)
    f.full=C.Button(f,"Full list",114,269,-9,function() W.OpenPvPLeaderboard(period) end)
    C.ButtonIcon(f.full,"popout",true)
    C.Tooltip(f.full,boardTitles[period].." rankings",period=="week" and
        "Top five by honorable kills since the first reading after reset. Open the full list to sort by rank or battleground wins." or
        "Top five by current rank and Rank Points. Open the full list to search by player or sort by another stat.")
    Muted(f,"PLAYER",14,-46,156)
    Muted(f,"RANK",182,-46,50,"RIGHT")
    Muted(f,"HKs",238,-46,76,"RIGHT")
    Muted(f,"WINS",321,-46,60,"RIGHT")
    C.Divider(f,12,-63,371,1)
    f.rows={}
    for i=1,5 do
        local row=CreateFrame("Button",nil,f)
        row:SetPoint("TOPLEFT",9,-67-(i-1)*25);row:SetSize(377,25)
        C.TableShade(row,i)
        row.place=Muted(row,tostring(i),6,-7,20)
        row.name=Label(row,"",26,-6,145)
        row.rank=Label(row,"",173,-6,50,"RIGHT")
        row.hk=Label(row,"",229,-6,76,"RIGHT")
        row.wins=Label(row,"",312,-6,60,"RIGHT")
        HoverStanding(row)
        row:SetScript("OnClick",function() W.OpenPvPLeaderboard(period) end)
        f.rows[i]=row
    end
    f.empty=Blank(f,-105,395,"No standings yet",period=="week" and "Weekly standings begin when guild members share their first reading after reset." or "Guild members appear here when their game reports PvP statistics.")
    f.solo=Muted(f,period=="week" and "Only your weekly stats have been reported so far." or
        "Showing your stats while waiting for guild data.",20,-121,355,"CENTER")
    f.solo:SetWordWrap(true)
    return f
end
local function Top(f,period)
    local list=P.Leaderboard(period)
    f.empty:SetShown(#list==0)
    f.solo:SetShown(#list==1 and list[1].member==W.player)
    for i,row in ipairs(f.rows) do
        local r=list[i]
        row:SetShown(r~=nil)
        if r then
            RowLabel(row,r)
            row.name:SetText(r.name);row.rank:SetText(Count(r.rank))
            row.hk:SetText(Count(r.hk));row.wins:SetText(Count(TotalWins(r)))
        end
    end
end
local columns={
    {"name","Player",188,"Guild member"},{"rank","Rank",76,"Current PvP rank"},
    {"hk","HKs",94,"Honorable kills"},{"ab","AB wins",97,"Arathi Basin wins"},
    {"wsg","WSG wins",115,"Warsong Gulch wins"},{"di","DI wins",94,"Darkspear Islands wins"},
    {"av","AV wins",96,"Alterac Valley wins"},
}
local function LeaderboardPeriod(period)
    local r=ranking
    r.period=period;r.sort=period=="week" and "hk" or "rank";r.ascending=false
    r.list.offset=0
    RefreshRanking()
end
local function BuildRanking()
    ranking=Popup("WendigoGamingPvPLeaderboard","Guild PvP rankings",874,590)
    local r=ranking
    r.tabs={};r.headers={}
    for i,period in ipairs({"all","week"}) do
        r.tabs[period]=C.Button(r,boardTitles[period],128,20+(i-1)*132,-56,function() LeaderboardPeriod(period) end)
    end
    r.search=C.Search(C.Input(r,308,310,-56,100),"Find a player...","Filter by character name. Position reflects the full guild list.")
    r.count=Muted(r,"",630,-63,222,"RIGHT")
    r.caption=Muted(r,"",22,-94,828)
    r.list=U.ScrollList(r,20,-118,834,133,30,function(row,item)
        if not row.name then
            local x=0
            for i,col in ipairs(columns) do
                row[col[1]]=Label(row,"",x+7,-8,col[3]-12,i==1 and "LEFT" or "CENTER")
                x=x+col[3]+5
            end
            HoverStanding(row)
        end
        RowLabel(row,item)
        for i,col in ipairs(columns) do
            local key=col[1]
            row[key]:SetText(i==1 and item.place..".  "..item.name or Count(item[key]))
        end
    end,31)
    local x=7
    for _,col in ipairs(columns) do
        local key=col[1]
        local button=C.Button(r.list.header,col[2],col[3],x,-3,function()
            if r.sort==key then r.ascending=not r.ascending else r.sort=key;r.ascending=key=="name" end
            r.list.offset=0;RefreshRanking()
        end)
        r.headers[key]=button
        C.Tooltip(button,col[4],function()
            local scope=key=="name" and "Sort by character name." or key=="rank" and "Current rank in both views."
                or r.period=="week" and "Counted since each player's first reading after reset."
                or "Lifetime total reported by the game."
            return scope.." Click to sort or reverse the order."
        end,"ANCHOR_TOP")
        x=x+col[3]+5
    end
    r.blank=Blank(r.list,-52,834,"No matching players","Try another name or clear the search.")
    r.search:HookScript("OnTextChanged",function() r.list.offset=0;RefreshRanking() end)
    r:HookScript("OnHide",function() r.search:ClearFocus() end)
end
RefreshRanking=function()
    local r=ranking
    if not r or not r.period then return end
    for key,b in pairs(r.tabs) do C.SelectButton(b,r.period==key) end
    for _,col in ipairs(columns) do C.SortIndicator(r.headers[col[1]],col[2],col[1]==r.sort,r.ascending) end
    local list=P.Leaderboard(r.period,r.sort,r.ascending,r.search:GetText())
    r.count:SetText(#list.." player"..(#list==1 and "" or "s"))
    local week=P.Week()
    r.caption:SetText(r.period=="week" and ("Current rank  ·  HKs and wins since each member's first reading from "..(week and When(week) or "reset").."  ·  Local time")
        or "Current rank  ·  Lifetime honorable kills and battleground wins  ·  A dash means the game has not shared a value.")
     
    if r.search:GetText()=="" then
        local height=43+30*math.max(3,math.min(13,#list))
        if r:GetHeight()~=height+138 then r:SetHeight(height+138) end
        r.list:SetViewportHeight(height)
    end
    r.list:Refresh(list)
    r.blank:ClearAllPoints();r.blank:SetPoint("CENTER",r.list,"CENTER",0,-26)
    r.blank:SetShown(#list==0)
    r.blank.text:SetText(r.search:GetText()~="" and "Try another name or clear the search." or "Waiting for guild members to share PvP stats.")
end
function W.OpenPvPLeaderboard(period)
    if W.CombatUIBlocked() then return end
    if not ranking then BuildRanking() end
    if detail then detail:Hide() end
    if editor then editor:Hide() end
    ranking.search:SetText("")
    LeaderboardPeriod(period=="week" and "week" or "all")
    ranking:Show()
end

local function DatePreview(f)
    if f.loading then return end
    f.dayLabel:SetText("Date ("..W.RaidDateHint(f.zone)..")")
    local start,err=W.RaidEditorTimestamp(f.day:GetText(),f.clock:GetText(),f.zone)
    if f.defaults and f.zone==f.defaults.zone and f.day:GetText()==f.defaults.day and f.clock:GetText()==f.defaults.clock then start=f.defaults.start end
    local zone=f.zone=="Sydney" and start and W.RaidSydneyAbbreviation(start) or f.zone
    f.zoneLabel:SetText(f.zone=="Sydney" and start and "Time zone  ·  "..zone or "Time zone")
    f.preview:SetText(start and "Your local time  ·  "..When(start,true) or "")
    return start,err
end
local function EditorZone(f,zone)
    local date=W.ConvertCalendarDate(f.day:GetText(),f.zone,zone)
    f.zone=zone;f.day:SetText(date);DatePreview(f)
end
local function EditorMask(f)
    local mask=0
    for _,a in ipairs(P.activities) do if f.checks[a.key]:GetChecked() then mask=mask+a.bit end end
    return mask
end
local function EditorMessage(f)
    if f.loading then return end
    local old=f.original
    local start,err=DatePreview(f)
    local mask=EditorMask(f)
    local now=GetServerTime()
    if start and (start<=now or start>now+732*86400) then err="Choose a future date within two years." end
    if err or mask==0 then
        f.save:SetEnabled(false)
        C.Feedback(f.notice,err or "Choose at least one PvP activity.",err and "error" or "info")
        return
    end
    f.save:SetEnabled(true)
    local resets=old and (start~=f.defaults.start or f.weekly~=old.weekly or old.mask~=mask
        or f.weekly and f.zone~=old.zone)
    C.Feedback(f.notice,resets and "Changing the start, repeat or activities clears current signups." or "",resets and "error" or "info")
end
local function Submit()
    local f=editor
    if not f:IsShown() or f.guild~=W.guildKey or f.player~=W.player then return end
    local start,err=DatePreview(f)
    if not start then C.Feedback(f.notice,err,"error");return end
    local old=f.original
    local ok,id=P.SaveEvent({id=old and old.id,revision=old and old.revision,title=f.titleBox:GetText(),note=f.note:GetText(),
        zone=f.zone,weekly=f.weekly,mask=EditorMask(f),start=start})
    if not ok then C.Feedback(f.notice,id,"error");return end
    f:Hide()
    OpenDetail(id)
end
local function BuildEditor()
    editor=Popup("WendigoGamingPvPEditor","Host a PvP event",554,468)
    local f=editor
    f.loading=true;f.zone="Sydney";f.weekly=false
    Muted(f,"Event name",22,-58,310)
    Muted(f,"Repeat",356,-58,172)
    f.titleBox=C.Input(f,322,22,-76,56)
    f.titleBox:SetMaxBytes(56)
    C.Tooltip(f.titleBox,"Event name","Leave blank to use the activity names.")
    f.repeatChoice=U.Choice(f,176,356,-76,function() return {{"once","One time"},{"weekly","Weekly"}} end,
        function() return f.weekly and "weekly" or "once" end,function(choice)
            f.weekly=choice=="weekly"
            if f.weekly and (f.zone=="AEDT" or f.zone=="AEST") then EditorZone(f,"Sydney") end
            f.timezone:Refresh();EditorMessage(f)
        end)
    C.Tooltip(f.repeatChoice,"Repeat","Weekly events open a fresh signup list at each start. Sydney follows daylight saving automatically.")
    f.dayLabel=Muted(f,"Date",22,-117,149)
    Muted(f,"Start",185,-117,100)
    f.zoneLabel=Muted(f,"Time zone",300,-117,230)
    f.day=C.Input(f,151,22,-136,10)
    f.clock=C.Input(f,103,185,-136,10)
    C.Tooltip(f.day,"Event date",function() return "Enter "..W.RaidDateHint(f.zone).." or paste YYYY-MM-DD." end)
    C.Tooltip(f.clock,"Start time","Enter a time such as 20:00 or 8:00 PM.")
    f.timezone=U.Choice(f,232,300,-136,function() return f.weekly and W.WeeklyTimeZones or W.RaidTimeZones end,
        function() return f.zone end,function(value) EditorZone(f,value);EditorMessage(f) end)
    C.Tooltip(f.timezone,"Host time zone","Sydney follows AEDT and AEST. The guild sees the event in each player's local time.")
    f.preview=AccentText(Label(f,"",22,-175,510))
    C.Divider(f,22,-202,510,1)
    Label(f,"Activities",22,-217,180)
    f.checks={}
    for i,a in ipairs(P.activities) do
        local col=(i-1)%3
        local check=C.Toggle(f,a.name,nil,18+col*176,-239-math.floor((i-1)/3)*32)
        check:SetScript("OnShow",nil);check:SetScript("OnClick",function() EditorMessage(f) end)
        f.checks[a.key]=check
    end
    Muted(f,"Meeting point or notes",22,-313,510)
    f.note=C.Input(f,510,22,-332,220)
    f.note:SetMaxBytes(220)
    f.notice=Muted(f,"",22,-370,510)
    f.notice:SetWordWrap(true)
    f.inputs={f.titleBox,f.day,f.clock,f.note}
    for i,input in ipairs(f.inputs) do
        local target=f.inputs[i%#f.inputs+1]
        input:SetScript("OnTabPressed",function() target:SetFocus();target:HighlightText() end)
        input:SetScript("OnEnterPressed",function(self) self:ClearFocus();EditorMessage(f) end)
    end
    f.day:HookScript("OnTextChanged",function() EditorMessage(f) end)
    f.clock:HookScript("OnTextChanged",function() EditorMessage(f) end)
    f:HookScript("OnHide",function() for _,input in ipairs(f.inputs) do input:ClearFocus() end end)
    f.back=C.Button(f,"Cancel",132,22,-418,function()
        f:Hide()
        if f.original then OpenDetail(f.original.id) end
    end)
    f.save=C.Button(f,"Create event",176,356,-418,Submit,true)
end
OpenEditor=function(id)
    if not P.CanParticipate() or W.CombatUIBlocked() then return end
    local event,start=P.Event(id)
    if id and (not event or event.owner~=W.player) then return end
    if ranking then ranking:Hide() end
    if detail then detail:Hide() end
    if not editor then BuildEditor() end
    local f=editor
    f.loading=true
    f.guild,f.player=W.guildKey,W.player
    f.original=event or false
    f.heading:SetText(event and "Edit PvP event" or "Host a PvP event")
    f.save:SetText(event and "Save changes" or "Create event")
    f.zone=event and event.zone or W.SydneyRaidZone
    f.weekly=event and event.weekly or false
    f.repeatChoice:Refresh();f.timezone:Refresh()
    f.titleBox:SetText(event and event.title or "")
    f.note:SetText(event and event.note or "")
    f.day:SetText(W.RaidInputDate(start or GetServerTime()+86400,f.zone))
    f.clock:SetText(start and W.DisplayDate("%H:%M",start,f.zone) or W.ClockText("20:00"))
    f.defaults=start and {start=start,zone=f.zone,day=f.day:GetText(),clock=f.clock:GetText()} or false
    for _,a in ipairs(P.activities) do f.checks[a.key]:SetChecked(event and P.Selected(event.mask,a.bit) or false) end
    for _,input in ipairs(f.inputs) do input:SetCursorPosition(0) end
    f.loading=false;EditorMessage(f);f:Show();f.titleBox:SetFocus()
end
function W.RefreshPvPDateFormat(previous)
    local f=editor
    if not f or not f:IsShown() then return end
    f.loading=true
    if previous then
        if f.defaults then f.defaults.day=W.ConvertCalendarDate(f.defaults.day,f.defaults.zone,f.defaults.zone,previous) end
        f.day:SetText(W.ConvertCalendarDate(f.day:GetText(),f.zone,f.zone,previous))
    else
        if f.defaults then f.defaults.clock=W.ClockText(f.defaults.clock) end
        f.clock:SetText(W.ClockText(f.clock:GetText()))
    end
    f.loading=false;EditorMessage(f)
end

local defaultRoles={{false,"Ask each time"}}
for _,role in ipairs(W.LootRoles) do defaultRoles[#defaultRoles+1]=role end
function C.PvPSelection(parent,x,y,width,onChange,defaults)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(width,48);f:SetPoint("TOPLEFT",x,y)
    f.class,f.role=false,false
    local col=math.floor((width-12)/2)
    Muted(f,"Your class",0,0,col)
    Muted(f,"Your role",col+12,0,col)
    f.classPicker=U.Choice(f,col,0,-18,function() return P.classes end,function() return f.class end,
        function(class) f.class=class;if onChange then onChange(f) end end)
    f.rolePicker=U.Choice(f,col,col+12,-18,function() return defaults and defaultRoles or W.LootRoles end,function() return f.role end,
        function(role) f.role=role;if onChange then onChange(f) end end)
    function f:SetSelection(class,role)
        self.class,self.role=class or false,role or false
        self.classPicker:Refresh();self.rolePicker:Refresh()
    end
    function f:Load(record)
        if record and record.class then self:SetSelection(record.class,record.role)
        else self:SetSelection(P.SignupDefaults()) end
    end
    return f
end
function C.PvPDefaults(parent,x,y,width)
    local control=C.PvPSelection(parent,x,y,width,function(choice)
        P.SetSignupDefaults(choice.class,choice.role)
    end,true)
    C.Tooltip(control.rolePicker,"Default PvP role","Preselect a role on new event signups. Choose Ask each time to leave it blank. Existing signups stay unchanged.")
    C.Tooltip(control.classPicker,"Default PvP class","Applies to this character only. You can change it for an individual event.")
    control:SetScript("OnShow",function(self) self:Load() end)
    return control
end
local statusName={going="Going",bench="Bench",[""]="No signup"}
local function ShowDraft()
    local f=detail
    if f.confirming then return end
    local choice,mine=f.choice,f.mySignup
    local changed=mine and (mine.class~=choice.class or mine.role~=choice.role)
    local ready=P.ValidSelection(choice.class,choice.role)
    f.join:SetText(changed and mine.status=="going" and "Update" or "Join")
    f.bench:SetText(changed and mine.status=="bench" and "Update bench" or "Bench")
    f.join:SetEnabled(ready and (not mine or mine.status~="going" or changed))
    f.bench:SetEnabled(ready and (not mine or mine.status~="bench" or changed))
    local message
    if not ready then
        local missing=choice.class and "role" or choice.role and "class" or "class and role"
        if mine then
            message=(mine.status=="bench" and "You're on the bench. " or "You're attending this event. ")..
                "Choose your "..missing.." to complete your signup."
        else message="Choose your "..missing.." to sign up." end
    elseif changed then message="Update your signup to save these changes."
    else message=f.weekly and "Signups apply to this start only." or "Your class and role will be visible to the guild." end
    C.Feedback(f.notice,message,"info")
end
local function Act(status)
    local f=detail
    if not f:IsShown() or f.guild~=W.guildKey or f.player~=W.player or f.confirming then return end
    local ok,message=P.Respond(f.eventID,f.start,status,f.generation,f.choice.class,f.choice.role)
    if not ok then C.Feedback(f.notice,message,"error") end
end
local function ConfirmCancel()
    local f=detail
    local e=P.Event(f.eventID)
    if not e or e.owner~=W.player or f.guild~=W.guildKey then return end
    if not f.confirming then
        f.confirming=e.revision
        RefreshDetail()
        return
    end
    local ok,message=P.CancelEvent(f.eventID,f.confirming)
    if ok then f:Hide() else f.confirming=false;C.Feedback(f.notice,message,"error") end
end
local function BuildDetail()
    detail=Popup("WendigoGamingPvPEvent","PvP event",600,598)
    local f=detail
    f.when=AccentText(Label(f,"",20,-58,560))
    f.host=Muted(f,"",20,-82,560)
    f.activities=Label(f,"",20,-106,560)
    f.activities:SetWordWrap(true);f.activities:SetHeight(37);f.activities:SetJustifyV("TOP")
    f.note=Muted(f,"",20,-144,560)
    f.note:SetWordWrap(true);f.note:SetHeight(48);f.note:SetJustifyV("TOP")
    f.count=Label(f,"",20,-199,313)
    f.mine=Muted(f,"",336,-200,244,"RIGHT")
    f.list=U.ScrollList(f,20,-223,560,211,28,function(row,r)
        if not row.name then
            C.TableShade(row,row.slot,7)
            row.name=Label(row,"",7,-7,190)
            row.className=Muted(row,"",205,-8,103)
            row.role=Muted(row,"",336,-8,108)
            row.roleIcon=U.RoleIcon(row,row.role,16)
            row.state=Muted(row,"",448,-8,70,"RIGHT")
        end
        row.name:SetText(W.DisplayName(r.member))
        row.className:SetText(P.ClassName(r.class,r.member))
        U.SetMainRole(row,r.role)
        if not r.role then row.role:SetText("—") end
        row.state:SetText(statusName[r.status])
        C.DirectoryRow(row,r.member==W.player)
    end,30)
    f.list.fillRows=true
    Muted(f.list.header,"PLAYER",14,-9,180)
    Muted(f.list.header,"CLASS",212,-9,100)
    Muted(f.list.header,"ROLE",322,-9,110)
    Muted(f.list.header,"STATUS",455,-9,70,"RIGHT")
    f.empty=Blank(f.list,-96,560,"No signups yet","Join the group or volunteer for the bench.")
    f.choice=C.PvPSelection(f,20,-448,560,ShowDraft)
    f.choice.classPicker.openAbove=true;f.choice.rolePicker.openAbove=true
    f.notice=Muted(f,"",20,-513,560)
    f.join=C.Button(f,"Join",90,20,-550,function() Act("going") end,true)
    f.bench=C.Button(f,"Bench",114,116,-550,function() Act("bench") end)
    C.Tooltip(f.bench,"Bench signup","Volunteer as a substitute for this start only.")
    f.withdraw=C.Button(f,"Withdraw",94,236,-550,function() Act("") end)
    f.edit=C.Button(f,"Edit",76,352,-51,function()
        if f.confirming then f.confirming=false;RefreshDetail() else OpenEditor(f.eventID) end
    end)
    f.cancel=C.Button(f,"Cancel event",146,434,-51,ConfirmCancel)
    C.Destructive(f.cancel)
    C.Destructive(f.withdraw)
    C.Tooltip(f.withdraw,"Withdraw","Remove only your signup for this occurrence.")
    C.Tooltip(f.cancel,"Host controls","Cancel the event for the whole guild. You will be asked to confirm.")
end
RefreshDetail=function(lookup)
    local f=detail
    if not f or not f.eventID then return end
    if not lookup then local _,current=P.Upcoming();lookup=current end
    local e=lookup[f.eventID]
    if not e or f.guild~=W.guildKey or f.player~=W.player then f:Hide();return end
    local r=e.record
    if f.confirming and f.confirming~=r.revision then f.confirming=false end
    local host=r.owner==W.player
    if f.start~=e.start or f.generation~=r.generation then
        f.list.offset=0;f.choice:Load(e.mySignup)
    elseif e.mySignup and f.mySignup~=e.mySignup then f.choice:Load(e.mySignup) end
    f.start,f.generation,f.weekly,f.mySignup=e.start,r.generation,r.weekly,e.mySignup or false
    f.heading:SetText(r.title)
    f.when:SetWidth(host and 324 or 560)
    f.when:SetText(When(e.start,true).."  ·  Local time  ·  "..(r.weekly and "Weekly" or "One time"))
    f.host:SetText("Hosted by "..W.DisplayName(r.owner).."    ·    "..W.DisplayDate("%H:%M",e.start,r.zone).." "..(r.zone=="Sydney" and W.RaidSydneyAbbreviation(e.start) or r.zone))
    f.activities:SetText(P.ActivityText(r.mask))
    f.note:SetText(r.note)
    f.count:SetText(#e.going.." going    ·    "..#e.bench.." on bench")
    f.mine:SetText("You  ·  "..statusName[e.mine])
    f.list:Refresh(P.Signups(e));f.empty:SetShown(#e.going+#e.bench==0)
    for _,b in ipairs({f.join,f.bench,f.withdraw,f.choice}) do b:SetShown(not f.confirming) end
    C.SelectButton(f.join,e.mine=="going");C.SelectButton(f.bench,e.mine=="bench")
    f.withdraw:SetEnabled(e.mine~="")
    f.edit:SetShown(host);f.cancel:SetShown(host)
    f.edit:SetText(f.confirming and "Keep" or "Edit")
    f.cancel:SetText(f.confirming and "Confirm cancel" or r.weekly and "Cancel series" or "Cancel event")
    C.Emphasize(f.cancel,f.confirming and true or false)
    if f.confirming then
        C.Feedback(f.notice,r.weekly and "Cancel this entire weekly series and all signups?" or "Cancel this event for the guild?","error")
    else ShowDraft() end
end
OpenDetail=function(id)
    if W.CombatUIBlocked() or not P.Event(id) then return end
    if not detail then BuildDetail() end
    if ranking then ranking:Hide() end
    if editor then editor:Hide() end
    local f=detail
    f.guild,f.player=W.guildKey,W.player
    f.eventID,f.confirming,f.start=id,false,false
    f.list.offset=0
    RefreshDetail()
    f:Show()
end

function W.OpenPvPEvent(id)
    if not W.OpenModule("pvp") then return end
    if id then OpenDetail(id) elseif P.CanParticipate() then OpenEditor() end
end
local function HighlightText(h)
    if h.kind=="rank" then return "Reached PvP rank "..h.value end
    if h.kind=="hk" then return Count(h.value).." honorable kills" end
    if h.kind=="achievement" then return P.AchievementTitle(h.value) end
    local what=h.kind=="kills" and "killing blows" or h.kind=="healing" and "healing" or "damage"
    return "New best  ·  "..Count(h.value).." "..what
end
local function BuildLists()
    local list=U.ScrollList(window,24,-392,395,272,55,function(row,e)
        if not row.name then
            C.TableShade(row,row.slot,7)
            row.name=Label(row,"",7,-7,244)
            row.when=Muted(row,"",7,-30,193)
            row.count=Muted(row,"",203,-30,148,"RIGHT")
            row.action=C.Button(row,"View",94,260,-3,function() OpenDetail(row.event.id) end)
            row.action:ClearAllPoints();row.action:SetPoint("TOPRIGHT",-8,-3)
            row.count:ClearAllPoints();row.count:SetPoint("TOPRIGHT",-10,-32)
            row:EnableMouse(true)
            row:SetScript("OnMouseUp",function(self,button) if button=="LeftButton" then OpenDetail(self.event.id) end end)
            C.Tooltip(row,function() return row.event.record.title end,function()
                local r=row.event.record
                return When(row.event.start,true).." local  ·  "..(r.weekly and "Weekly" or "One time")..
                    "\nHosted by "..W.DisplayName(r.owner).."\n"..P.ActivityText(r.mask)..(r.note~="" and "\n"..r.note or "")
            end)
        end
        row.event=e
        row.name:SetText(e.record.title)
        row.when:SetText(When(e.start))
        row.count:SetText(#e.going.." going  ·  "..#e.bench.." bench")
        row.action:SetText(e.mine~="" and statusName[e.mine] or e.record.owner==W.player and "Manage" or "Sign up")
        C.DirectoryRow(row,e.mine~="")
    end,40)
    list.fillRows=true;window.eventList=list
    Title(list.header,"Upcoming events",12,-12,235)
    list.create=C.Button(list.header,"Host event",126,257,-7,function() OpenEditor() end,true)
    C.Tooltip(list.create,"Host an event","Any guild member can create an event. Choose World PvP or any combination of battlegrounds.")
    list.empty=Blank(list,-120,395,"No upcoming events","Host a one-time or weekly event for your guild.")
    local feed=U.ScrollList(window,431,-392,395,272,44,function(row,h)
        if not row.name then
            row.name=Label(row,"",7,-3,228)
            C.TableShade(row,row.slot,7)
            row.when=Muted(row,"",226,-5,126,"RIGHT")
            row.when:ClearAllPoints();row.when:SetPoint("TOPRIGHT",-10,-5)
            row.summary=Muted(row,"",7,-22,344)
            row:EnableMouse(true)
            C.Tooltip(row,function() return W.DisplayName(row.item.member) end,function()
                local item=row.item
                local location=item.kind=="hk" or item.kind=="rank" or item.where=="world"
                return HighlightText(item).."\n"..(location and "" or P.byKey[item.where].name.."  ·  ")..When(item.at,true).." local"
            end)
        end
        row.item=h
        row.name:SetText(W.DisplayName(h.member))
        row.when:SetText(W.DisplayDate("%d %b  %H:%M",h.at))
        local where=h.kind=="rank" or h.kind=="hk" or h.where=="world"
        row.summary:SetWidth(row:GetWidth()-15)
        row.summary:SetText((where and "" or P.byKey[h.where].short.."  ·  ")..HighlightText(h))
        C.DirectoryRow(row,false)
    end,40)
    feed.fillRows=true;window.highlights=feed
    Title(feed.header,"Recent highlights",12,-12,254)
    Muted(feed.header,"GUILD",263,-15,112,"RIGHT")
    feed.empty=Blank(feed,-149,395,"No guild highlights yet","New battleground records, rank gains and honorable kill milestones will appear here automatically.")
    local mark=C.EmptyMark(feed.empty,"pvp")
    mark:SetPoint("BOTTOM",feed.empty,"TOP",0,12)
end
local function WakeAt(start)
    if wake and wake.start==start then return end
    if wake and wake.timer then wake.timer:Cancel() end
    wake=nil
    if not start then return end
    local ticket={start=start}
    wake=ticket
    local function Tick()
        if wake~=ticket then return end
        wake=nil
        W.RefreshPvP("events")
    end
    local delay=math.max(1,start-GetServerTime()+.5)
    if C_Timer.NewTimer then ticket.timer=C_Timer.NewTimer(delay,Tick) else C_Timer.After(delay,Tick) end
end
local function HidePopups()
    if detail then detail:Hide() end
    if ranking then ranking:Hide() end
    if editor then editor:Hide() end
end
local function Build()
    window=CreateFrame("Frame","WendigoGamingPvPWindow",UIParent,"BackdropTemplate")
    window:Hide();window:SetSize(850,700)
    window.flatSurface=true
    C.Backdrop(window,0,0,0,0)
    BuildRank()
    window.all=BuildTop(window,24,"all")
    window.week=BuildTop(window,431,"week")
    BuildLists()
    window:HookScript("OnHide",function()
        WakeAt(nil)
        if not W.CombatUIBlocked() then HidePopups() end
    end)
end
function W.RefreshPvP(area)
    if not window or not window:IsVisible() then return end
    if window.guild~=W.guildKey or window.player~=W.player then
        window.guild,window.player=W.guildKey,W.player
        window.eventList.offset,window.highlights.offset=0,0
        HidePopups()
        area=nil
    end
    if area~="events" then
        Rank()
        if area=="rank" then return end
        Top(window.all,"all");Top(window.week,"week")
        if ranking and ranking:IsShown() then RefreshRanking() end
        local feed=P.Highlights()
        window.highlights:Refresh(feed)
        window.highlights.empty:SetShown(#feed==0)
    end
    if area~="profiles" then
        local events,lookup=P.Upcoming()
        window.eventList:Refresh(events)
        window.eventList.empty:SetShown(#events==0)
        window.eventList.create:SetEnabled(P.CanParticipate())
        window.eventList.empty.text:SetText(P.CanParticipate() and "Host a one-time or weekly event for your guild." or "Your guild roster is required to host or join an event.")
        if detail and detail:IsShown() then RefreshDetail(lookup) end
        WakeAt(events[1] and events[1].start)
    end
end
function W.OpenPvPWindow()
    if W.CombatUIBlocked() then return end
    if not window then Build() end
    W.AttachModuleWindow("pvp",window)
    P.Sample()
    window:Show()
    W.RefreshPvP()
end
