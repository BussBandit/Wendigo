local _,W=...
local C,U=W.UIComponents,W.LootUI
local pages={}
local replies={{"going","Going"},{"tentative","Tentative"},{"declined","Can't make it"}}
local replyNames={[""]="No reply",unavailable="Access unverified"}
U.UnverifiedAccessTip="No reply is visible and Wendigo cannot confirm Raid access for these players. They have not been counted as declined."
function U.AccessSummary(n)
    return n.." without confirmed Raid access"
end
for _,entry in ipairs(replies) do replyNames[entry[1]]=entry[2] end
U.ReplyNames,U.ReplyChoices=replyNames,replies
function U.BindRaidReply(button,source,status,valid,onError)
     
    local pressed
    button:HookScript("OnMouseDown",function(_,key)
        if key=="LeftButton" then pressed=source.event end
    end)
    button:SetScript("OnClick",function()
        local event,original=source.event,pressed
        pressed=nil
        if not event or not button:IsVisible() or W.CombatUIBlocked() or not valid() then return end
        if original and (original.id~=event.id or original.start~=event.start) then
            onError("Raid changed. Check the date and reply again.")
            return
        end
        local previous=W.RaidResponse(event.id,event.start)
        local ok,msg=W.SetRaidResponse(event.id,event.start,previous==status and "" or status)
        if not ok then onError(msg) end
        C.RefreshHelp()
    end)
end
local filters={{"all","All replies"},{"","No reply"},replies[1],replies[2],replies[3],{"unavailable",replyNames.unavailable}}
local roles={}
for _,entry in ipairs(W.LootRoles) do roles[entry[1]]=entry[2] end

local function Feedback(s,ok,text)
    C.Feedback(s.notice,text,ok and "success" or "error")
end

 
 
local function EditorZone(event)
    if event and event.weekly then return event.zone or W.SydneyRaidZone end
    local saved=W.data and W.data.raidEditorZones
    local zone=event and type(saved)=="table" and saved[event.id]
    return W.ValidRaidTimeZone(zone) and zone or W.DefaultRaidTimeZone
end
local function RememberZone(id,zone)
    if zone==W.DefaultRaidTimeZone then zone=nil end
    if type(W.data.raidEditorZones)~="table" then
        if not zone then return end
        W.data.raidEditorZones={}
    end
    W.data.raidEditorZones[id]=zone
end
local function InviteClock(start,invite)
    local sameDate=W.RaidDate("%Y%m%d",invite)==W.RaidDate("%Y%m%d",start)
    return W.DisplayDate(sameDate and "%H:%M" or "%a %H:%M",invite)
end
U.InviteClock=InviteClock
local function DraftTimestamp(s)
     
     
    if s.original and s.defaults and s.zone==s.defaults.zone and s.date:GetText()==s.defaults[1]
        and s.start:GetText()==s.defaults[2] then return s.original.start end
    return W.RaidEditorTimestamp(s.date:GetText(),s.start:GetText(),s.zone)
end
local function PreviewLocal(s)
    if s.loading then return end
    s.dateLabel:SetText("Date ("..W.RaidDateHint(s.zone)..")")
    local start=DraftTimestamp(s)
    s.zoneLabel:SetText(start and s.zone==W.SydneyRaidZone and "Time zone · "..W.RaidSydneyAbbreviation(start) or "Time zone")
    if not start then s.localPreview:SetText("");return end
    local text=W.RaidTimeLabel().."  ·  "..W.RaidLocalDay(start).." "..W.DisplayDate("%H:%M",start)
    local lead=tonumber(s.invites:GetText())
    if lead and lead>=0 and lead<=180 and lead%1==0 then
        text=text.."    Invites "..InviteClock(start,start-lead*60)
    end
    s.localPreview:SetText(text)
end
local function ChangeZone(s,zone)
    local day=W.ConvertCalendarDate(s.date:GetText(),s.zone,zone)
    s.zone=zone
    s.date:SetText(day)
    PreviewLocal(s)
end

local function DraftChanged(s)
    if not s.defaults then return false end
    for i,box in ipairs(s.inputs) do
        if s.defaults[i]~=box:GetText() then return true end
    end
    return s.zone~=s.defaults.zone or s.weekly~=(s.original and s.original.weekly or false)
end

local function LoadDraft(s,event)
    s.loading=true
    s.editing=not event
    if not s.original or not event or s.original.id~=event.id or s.original.start~=event.start then
        s.filter="all"
    end
    s.original=event
    s.selected=event and event.id
    s.weekly=event and event.weekly or false
    s.zone=EditorZone(event)
    s.repeats:Refresh();s.timezone:Refresh()
    local now=GetServerTime()
    local start=event and event.start or W.IsPublic(now) and type(now)=="number" and now+86400
    s.date:SetText(W.RaidInputDate(start,s.zone))
    s.start:SetText(event and W.DisplayDate("%H:%M",start,s.zone) or W.ClockText("20:00"))
    s.invites:SetText(tostring(event and event.inviteMinutes or 15))
    s.note:SetText(event and event.note or "")
    s.notice:SetText("")
    s.attendance.offset=0
    s.defaults={zone=s.zone}
    for i,box in ipairs(s.inputs) do
        box:ClearFocus();box:SetCursorPosition(0)
        s.defaults[i]=box:GetText()
    end
    s.loading=false
    PreviewLocal(s)
    s.noteScroll:SetVerticalScroll(0)
end

local function ClearContext(s)
    if s.page:IsVisible() and s.team then C.HideMenu() end
    s.team,s.raid,s.selected,s.original,s.creating=nil,nil,nil,nil,false
    s.defaults,s.zone,s.conflict=nil,nil,false
    s.list.offset,s.attendance.offset,s.filter=0,0,"all"
    s.list:Refresh({});s.attendance:Refresh({})
    for _,box in ipairs(s.inputs) do box:ClearFocus();box:SetText("") end
    s.notice:SetText("")
end

local function GroupChoices(s,team,raid)
    s.teams={}
    local selected
    for _,t in ipairs(W.LootTeams(nil,true)) do
        local groups={}
        for _,g in ipairs(W.LootRaidGroups(t)) do
            if W.CanEditLootRoster(t.key,g[1]) then groups[#groups+1]=g end
        end
        if #groups>0 then
            local entry={t.key,t.name,groups=groups}
            s.teams[#s.teams+1]=entry
            if team==t.key then selected=entry end
        end
    end
    selected=selected or s.teams[1]
    s.groups=selected and selected.groups or {}
    if not selected then return end
    for _,g in ipairs(s.groups) do
        if g[1]==raid then return selected[1],raid end
    end
    return selected[1],s.groups[1][1]
end

local function AttendanceDetails(event,rows,filter)
    if not event then return "" end
    local answers,members=W.RaidAttendance(event.id,event.start)
    local counts={going=0,tentative=0,declined=0,[""]=0,unavailable=0}
    local mine=false
    for _,r in ipairs(members) do
         
        local status=answers[r.member] or (W.CanViewLoot(r.member) and "" or "unavailable")
        answers[r.member]=status
        counts[status]=counts[status]+1
        if rows and (filter=="all" or filter==status) then
            rows[#rows+1]={member=r.member,role=r.role,status=status}
        end
        if r.member==W.player then mine=true end
    end
    return string.format("%d going   ·   %d tentative   ·   %d declined   ·   %d awaiting reply",
        counts.going,counts.tentative,counts.declined,counts[""]),mine,#members,answers,counts
end
U.AttendanceDetails=AttendanceDetails
function U.RaidReplyLabel(event,member)
    if not event or not W.CanEditLootRoster(event.team,event.raid) then return end
    if not W.CanViewLoot(member) then return replyNames.unavailable end
    return replyNames[W.RaidResponse(event.id,event.start,member)]
end
function U.RaidScheduleTip(event)
    if not event or not W.CanEditLootRoster(event.team,event.raid) then return "Set the next raid date, invite time and leader note for this group." end
    local summary,_,_,_,counts=AttendanceDetails(event)
    return W.RaidLocalDay(event.start,true)..W.DisplayDate(" · %H:%M",event.start).." · "..W.RaidTimeLabel()..
        "\n"..summary..(counts.unavailable>0 and "\n"..U.AccessSummary(counts.unavailable) or "").."\nEdit dates and check availability."
end
local function Attendance(s,event)
    local list={}
    local summary,mine,total,answers,counts="",false,0
    if event then summary,mine,total,answers,counts=AttendanceDetails(event,list,s.filter) end
    local missing=counts and counts.unavailable or 0
    s.access:SetShown(missing>0)
    s.access:SetText(U.AccessSummary(missing))
    local extra=missing>0 and 18 or 0
    if s.accessOffset~=extra then
        s.attendance:ClearAllPoints();s.attendance:SetPoint("TOPLEFT",0,-63-extra)
        s.accessOffset=extra
    end
    s.attendance:SetViewportHeight(148+s.reclaimed-extra)
    s.filterChoice:SetShown(event~=nil)
    if event then s.filterChoice:Refresh() end
    s.answer:SetShown(mine)
    if mine then s.answer:Refresh() end
    s.attendance:Refresh(list)
    s.counts:SetText(summary)
    s.noResponses:SetText(not event and "Save a raid to start collecting replies." or total==0 and "No raiders assigned to this group."
        or #list==0 and "No raiders match this filter." or "")
end

local function LayoutSchedule(s,event)
    local compact=event~=nil and not s.editing
    local reclaimed=compact and 90 or 0
    if s.reclaimed~=reclaimed then
        s.reclaimed=reclaimed
        s.editor:SetShown(not compact)
        s.summary:SetShown(compact)
        s.list:SetViewportHeight(220-reclaimed)
        s.new:ClearAllPoints();s.new:SetPoint("TOPLEFT",0,-290+reclaimed)
        s.notice:ClearAllPoints();s.notice:SetPoint("TOPLEFT",0,-322+reclaimed)
        s.replies:ClearAllPoints();s.replies:SetPoint("TOPLEFT",0,-344+reclaimed)
        s.replies:SetHeight(216+reclaimed)
    end
    s.cancel:SetShown(event~=nil)
    if compact then
        s.localTime:SetText(W.RaidLocalDay(event.start,true)..W.DisplayDate("  ·  %H:%M",event.start).."  ·  "..W.RaidTimeLabel())
        s.inviteTime:SetText("Invites at "..InviteClock(event.start,event.inviteAt).."  ·  "..(event.weekly and "Weekly" or "One time"))
        s.savedNote:SetText(event.note~="" and event.note or "No raid note.")
    end
end

local function Refresh(s,team,raid,pick)
    if s.guild~=W.guildKey or s.player~=W.player then
        ClearContext(s)
        s.guild,s.player=W.guildKey,W.player
    end
    if not team and not s.team then
        local editor=s.root.optionPages["raids:Teams"].body
        team,raid=editor.team,editor.raid
    end
    if not team then team,raid=s.team,s.raid end
    local t,r=GroupChoices(s,team,raid)
    local changed=t~=s.team or r~=s.raid
    if changed then ClearContext(s) end
    s.form:SetShown(t~=nil);s.empty:SetShown(t==nil)
    if not t then return end
    s.team,s.raid=t,r
    s.teamChoice:Refresh();s.raidChoice:Refresh()
    local events=W.RaidSchedules(t,r)
    local selected
    if pick then s.selected=pick;s.creating=false end
    local selectedIndex
    for i,e in ipairs(events) do
        if e.id==s.selected then
            selected,selectedIndex=e,i
            break
        end
    end
    local previous=s.original
    local dirty=DraftChanged(s)
    if not selected and not s.creating and (previous or not dirty) then selected,selectedIndex=events[1],1 end
    local revised=previous and (not selected or previous.id~=selected.id or selected.start~=previous.start
        or selected.actor~=previous.actor or selected.revision~=previous.revision)
    s.conflict=not pick and revised and dirty or false
    if revised and s.page:IsVisible() then C.HideMenu() end
    if s.conflict then
        selected=nil
        Feedback(s,false,"Schedule changed. Select a date again or choose New raid.")
    elseif pick or changed or not s.defaults or revised or selected and not previous then
        LoadDraft(s,selected)
    end
    LayoutSchedule(s,selected)
    if selected and (pick or revised or changed) then
        if selectedIndex<=s.list.offset or selectedIndex>s.list.offset+s.list.visibleCount then s.list.offset=selectedIndex-1 end
    end
    s.list:Refresh(events)
    s.noDates:SetShown(#events==0)
    s.save:SetText(selected and "Save changes" or "Schedule raid")
    s.save:SetEnabled(not s.conflict);s.remove:SetEnabled(selected~=nil)
    Attendance(s,selected)
end

local function Save(s)
    if s.conflict or s.guild~=W.guildKey or s.player~=W.player or not W.CanEditLootRoster(s.team,s.raid) then return end
    local zone=s.zone
    local stamp,err=DraftTimestamp(s)
    if not stamp then Feedback(s,false,err);return end
    local prior=s.original
    if prior and (stamp==prior.start or stamp==prior.start-prior.start%60) then
         
         
        stamp=prior.weekly and s.weekly and prior.zone==zone and prior.firstStart or prior.start
    end
    local ok,result=W.SaveRaidSchedule(s.team,s.raid,s.selected,stamp,s.weekly,
        tonumber(s.invites:GetText()),s.note:GetText(),prior,zone)
    if not ok then Feedback(s,false,result);return end
    RememberZone(result,not s.weekly and zone or nil)
    Refresh(s,s.team,s.raid,result)
    Feedback(s,true,"Saved to the raid group's schedule.")
end

local function Remove(s)
    local prior,guild=s.original,s.guild
    if not prior or s.conflict then return end
    local caption=W.LootConfig(s.team).name.." · "..W.LootRaidLabel(s.raid)
    U.Confirm(prior.weekly and "Delete weekly series?" or "Delete raid?",
        caption.."\n"..W.RaidLocalDay(prior.start,true)..W.DisplayDate(" · %H:%M",prior.start).." · "..W.RaidTimeLabel()..
        (prior.weekly and "\nThis removes all future dates in this series." or ""),function()
            if guild~=W.guildKey or s.original~=prior or s.conflict or not W.CanEditLootRoster(prior.team,prior.raid) then return end
            local ok,msg=W.DeleteRaidSchedule(prior.id,prior)
            if ok then RememberZone(prior.id,nil);Refresh(s) end
            Feedback(s,ok,msg or "Raid removed from the schedule.")
        end)
end

local function NoteField(s,form,x,width)
    local visible=54
    local surface=CreateFrame("Frame",nil,form,"BackdropTemplate")
    surface:SetPoint("TOPLEFT",x,-211);surface:SetSize(width,visible+12);C.Backdrop(surface,.015,.015,.02,.95)
    local scroll=CreateFrame("ScrollFrame",nil,surface)
    scroll:SetPoint("TOPLEFT",8,-6);scroll:SetPoint("BOTTOMRIGHT",-8,6)
    local note=CreateFrame("EditBox",nil,scroll)
    note:SetMultiLine(true);note:SetAutoFocus(false);note:SetMaxBytes(240)
    note:SetFontObject("ChatFontNormal");W.TrackFont(note,"ChatFontNormal");W.ThemeColor(note,"SetTextColor","bone")
    note:SetSize(width-16,visible);scroll:SetScrollChild(note)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(self,d)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*30)))
    end)
    note:SetScript("OnCursorChanged",function(_,_,y,_,height)
        local top,offset=-y,scroll:GetVerticalScroll()
        if top<offset then scroll:SetVerticalScroll(top)
        elseif top+height>offset+visible then scroll:SetVerticalScroll(top+height-visible) end
    end)
    local function Blur(self) self:ClearFocus() end
    note:SetScript("OnEscapePressed",Blur);note:SetScript("OnEnterPressed",Blur)
    surface:EnableMouse(true);surface:SetScript("OnMouseDown",function() note:SetFocus() end)
    s.note,s.noteScroll=note,scroll
end

function W.BuildRaidSchedules(root,page,pageWidth)
    local s={root=root,page=page,teams={},groups={},filter="all"}
    page.schedule=s;pages[#pages+1]=s
    local width=pageWidth-(root.directory and 48 or 72)
    local left=math.floor(width*.39)
    local right=width-left-18
    local x=left+18
    local half=math.floor((right-10)/2)
    s.empty=U.Text(page,"Enable a raid group in Teams or ask for a group assignment to start scheduling.",24,-40,width)
    s.empty:SetWordWrap(true)
    local form=CreateFrame("Frame",nil,page)
    form:SetSize(width,560);form:SetPoint("TOPLEFT",24,0);form:Hide();s.form=form
    U.Text(form,"Team",0,0,left)
    U.Text(form,"Raid group",x,0,right)
    s.teamChoice=U.Choice(form,left,0,-17,function() return s.teams end,function() return s.team end,
        function(id) Refresh(s,id) end)
    s.raidChoice=U.Choice(form,right,x,-17,function() return s.groups end,function() return s.raid end,
        function(id) Refresh(s,s.team,id) end)
    s.list=U.ScrollList(form,0,-58,left,220,45,function(row,e)
        if not row.name then
            row.name=C.DirectoryLabel(row,"",5,-5,left-46)
            row.meta=U.Text(row,"",5,-24,left-46)
            row:EnableMouse(true)
            row:SetScript("OnMouseUp",function(self) Refresh(s,s.team,s.raid,self.record.id) end)
        end
        row.record=e
        row.name:SetText(W.RaidLocalDay(e.start,W.RaidDate("%Y",e.start)~=W.RaidDate("%Y"))..W.DisplayDate("  ·  %H:%M",e.start))
        row.meta:SetText((e.weekly and "Weekly" or "One time").."   ·   "..W.DisplayName(e.actor))
        C.DirectoryRow(row,e.id==s.selected)
    end,28)
    U.Text(s.list.header,"UPCOMING RAIDS",11,-8,left-100)
    U.Text(s.list.header,W.RaidTimeLabel(),left-88,-8,74):SetJustifyH("RIGHT")
    s.noDates=U.Text(s.list,"No raids scheduled.",16,-103,left-32);s.noDates:SetJustifyH("CENTER")
    s.new=C.Button(form,"New raid",left,0,-290,function()
        s.creating=true;LoadDraft(s,nil);Refresh(s);s.date:SetFocus();s.date:HighlightText()
    end)
    local summary=CreateFrame("Frame",nil,form)
    summary:SetPoint("TOPLEFT",x,-58);summary:SetSize(right,168);s.summary=summary
    s.localTime=C.DirectoryLabel(summary,"",0,-6,right,"GameFontNormal")
    s.inviteTime=U.Text(summary,"",0,-30,right)
    s.savedNote=C.DirectoryLabel(summary,"",0,-57,right)
    s.savedNote:SetWordWrap(true);s.savedNote:SetHeight(72);s.savedNote:SetJustifyV("TOP")
    local noteHover=CreateFrame("Frame",nil,summary)
    noteHover:SetPoint("TOPLEFT",0,-57);noteHover:SetSize(right,72);noteHover:EnableMouse(true)
    C.Tooltip(noteHover,"Raid leader note",function() return s.savedNote:GetText() end)
    s.edit=C.Button(summary,"Edit raid",half,0,-142,function()
        if not s.original or s.conflict then return end
        s.editing=true;Refresh(s)
    end)
    s.editor=CreateFrame("Frame",nil,form)
    s.editor:SetAllPoints()
    local dayWidth=130
    local timeX=x+dayWidth+8
    local zoneX=timeX+92
    local zoneWidth=x+right-zoneX
    s.dateLabel=U.Text(s.editor,"Date ("..W.RaidDateHint()..")",x,-58,dayWidth)
    U.Text(s.editor,"Start",timeX,-58,84)
    s.zoneLabel=U.Text(s.editor,"Time zone",zoneX,-58,zoneWidth)
    s.date=C.Input(s.editor,dayWidth,x,-76,10)
    C.Tooltip(s.date,"Raid date",function()
        return "Use "..W.RaidDateHint(s.zone).." in the selected time zone. You can also paste YYYY-MM-DD. Change the format under Options > General."
    end)
    s.start=C.Input(s.editor,84,timeX,-76,10)
    C.Tooltip(s.start,"Raid start","Enter a time such as 20:30 or 8:30 PM.")
    s.timezone=U.Choice(s.editor,zoneWidth,zoneX,-76,function() return s.weekly and W.WeeklyTimeZones or W.RaidTimeZones end,
        function() return s.zone end,function(zone)
            ChangeZone(s,zone)
        end)
    C.Tooltip(s.timezone,"Schedule time zone","Sydney (auto) follows AEDT and AEST so a weekly 20:00 raid stays at 20:00 in Sydney. Other choices use a fixed offset. Everyone sees their own local time.")
    s.localPreview=U.Text(s.editor,"",x,-109,right)
    U.Text(s.editor,"Repeat",x,-135,half)
    U.Text(s.editor,"Invite lead (minutes)",x+half+10,-135,half)
    s.repeats=U.Choice(s.editor,half,x,-153,function() return {{"once","One time"},{"weekly","Weekly"}} end,
        function() return s.weekly and "weekly" or "once" end,function(value)
            s.weekly=value=="weekly"
            if s.weekly and (s.zone=="AEDT" or s.zone=="AEST") then ChangeZone(s,W.SydneyRaidZone) end
            s.timezone:Refresh()
            PreviewLocal(s)
        end)
    s.invites=C.Input(s.editor,half,x+half+10,-153,3)
    s.invites:SetNumeric(true)
    for _,box in ipairs({s.date,s.start,s.invites}) do
        box:HookScript("OnTextChanged",function() PreviewLocal(s) end)
    end
    C.Tooltip(s.invites,"Invite time","Show when invites begin, 0 to 180 minutes before the start. Use Invite All in Raid to send invites.")
    U.Text(s.editor,"Raid leader note",x,-193,right)
    NoteField(s,s.editor,x,right)
    s.inputs={s.date,s.start,s.invites,s.note}
    for i,box in ipairs(s.inputs) do
        local nextInput=s.inputs[i%#s.inputs+1]
        box:SetScript("OnTabPressed",function() nextInput:SetFocus();nextInput:HighlightText() end)
    end
    s.remove=C.Button(s.editor,"Delete",84,x,-290,function() Remove(s) end)
    C.Destructive(s.remove)
    C.Tooltip(s.remove,"Delete schedule","Removes the selected raid date or weekly series after confirmation.")
    s.cancel=C.Button(s.editor,"Cancel",84,x+94,-290,function()
        if s.original then Refresh(s,s.team,s.raid,s.original.id) end
    end)
    s.save=C.Button(s.editor,"Schedule raid",right-188,x+188,-290,function() Save(s) end,true)
    s.notice=U.Text(form,"",0,-322,width)
    s.replies=CreateFrame("Frame",nil,form);s.replies:SetWidth(width)
    C.Divider(s.replies,0,0,width,1)
    C.DirectoryLabel(s.replies,"Availability",0,-13,165,"GameFontNormalLarge")
    s.filterChoice=U.Choice(s.replies,math.min(170,width-377),167,-7,function() return filters end,
        function() return s.filter end,function(value)
            if not s.original or s.conflict then return end
            s.filter=value;s.attendance.offset=0;Attendance(s,s.original)
        end)
    C.Tooltip(s.filterChoice,"Filter replies","Counts cover the whole group. Access unverified means Wendigo cannot confirm Raid access.")
    s.answer=U.Choice(s.replies,194,width-194,-7,function()
        return {{"","Clear my reply"},replies[1],replies[2],replies[3]}
    end,function()
        local e=s.original
        return e and W.RaidResponse(e.id,e.start) or ""
    end,function(status)
        local e=s.original
        if not e then return end
        local ok,msg=W.SetRaidResponse(e.id,e.start,status)
        Feedback(s,ok,msg or "Your reply was saved.")
    end)
    function s.answer:Refresh()
        local e=s.original
        self:SetText("My reply · "..replyNames[e and W.RaidResponse(e.id,e.start) or ""])
    end
    s.counts=U.Text(s.replies,"",0,-39,width)
    s.access=C.Button(s.replies,"",260,0,-55,function()
        if not s.original or s.conflict then return end
        s.filter=s.filter=="unavailable" and "all" or "unavailable"
        s.attendance.offset=0;Attendance(s,s.original)
    end)
    C.QuietAction(s.access);s.access:SetHeight(20)
    s.access.label:ClearAllPoints();s.access.label:SetPoint("LEFT",0,0)
    C.Tooltip(s.access,replyNames.unavailable,U.UnverifiedAccessTip.." Click to filter these players. Click again to clear.")
    s.attendance=U.ScrollList(s.replies,0,-63,width,148,22,function(row,r)
        if not row.name then
            row.name=C.DirectoryLabel(row,"",5,-4,width-340)
            row.role=U.Text(row,"",width-330,-5,136)
            row.status=C.DirectoryLabel(row,"",width-180,-4,140)
        end
        row.name:SetText(W.DisplayName(r.member))
        row.role:SetText(roles[r.role] or "")
        row:EnableMouse(r.status=="unavailable")
        if r.status=="unavailable" then C.Tooltip(row,replyNames.unavailable,U.UnverifiedAccessTip) end
        C.Feedback(row.status,replyNames[r.status],r.status=="going" and "success" or r.status=="declined" and "error" or "info")
    end,26)
    local head=s.attendance.header
    U.Text(head,"RAIDER",12,-7,width-340);U.Text(head,"ROLE",width-323,-7,130);U.Text(head,"REPLY",width-173,-7,132)
    s.noResponses=U.Text(s.attendance,"",16,-81,width-32);s.noResponses:SetJustifyH("CENTER")
    page:HookScript("OnShow",function()
        local editor=root.optionPages["raids:Teams"].body
        if editor.team and (editor.team~=s.lastTeam or editor.raid~=s.lastRaid) then
            s.lastTeam,s.lastRaid=editor.team,editor.raid
            Refresh(s,editor.team,editor.raid)
        else Refresh(s) end
    end)
    page:HookScript("OnHide",function() for _,box in ipairs(s.inputs) do box:ClearFocus() end end)
end

function W.RefreshRaidSchedules()
    for _,s in ipairs(pages) do
        if s.page:IsVisible() then Refresh(s)
        elseif s.team and (s.guild~=W.guildKey or s.player~=W.player or not W.CanEditLootRoster(s.team,s.raid)) then
            ClearContext(s)
        end
    end
end

function W.RefreshRaidDateFormat(previous)
     
     
    for _,s in ipairs(pages) do
        s.dateLabel:SetText("Date ("..W.RaidDateHint(s.zone)..")")
        if s.defaults then
            s.loading=true
            if previous then
                s.defaults[1]=W.ConvertCalendarDate(s.defaults[1],s.defaults.zone,s.defaults.zone,previous)
                s.date:SetText(W.ConvertCalendarDate(s.date:GetText(),s.zone,s.zone,previous))
            else
                s.defaults[2]=W.ClockText(s.defaults[2])
                s.start:SetText(W.ClockText(s.start:GetText()))
            end
            s.loading=false
            PreviewLocal(s)
        end
    end
    W.RefreshLootUI("schedules")
end

function W.OpenRaidSchedule(team,raid)
    if not W.CanEditLootRoster(team,raid) or W.CombatUIBlocked() then return end
    W.OpenOptions("raids","Schedules")
    for _,s in ipairs(pages) do
        if s.root.directory then Refresh(s,team,raid) end
    end
end

local function Place(frame,x,y,width)
    frame:ClearAllPoints();frame:SetPoint("TOPLEFT",x,y)
    if width then frame:SetWidth(width) end
end

function U.RaidArt(texture,raid)
     
    local left=raid.base=="barrow" and (758-128)/1024 or .635
    texture:SetTexture("Interface\\AddOns\\Wendigo\\Media\\Raid-"..raid.base..".tga")
    texture:SetTexCoord(left,left+.25,0,1)
end

local function Banner(pane)
    local header=CreateFrame("Frame",nil,pane)
    header:Hide();header:SetSize(446,106);header:SetPoint("TOPLEFT")
    local head=C.SectionBar(header,"",0,0,446,48)
    header.bar=head
    header.name=C.DirectoryLabel(head,"",16,-14,226,"GameFontNormalLarge")
    header.total=C.DirectoryLabel(head,"",248,-14,58,"GameFontNormalLarge");header.total:SetJustifyH("RIGHT")
    local rule=C.Divider(header,0,-105,446,1)
    rule:ClearAllPoints();rule:SetPoint("BOTTOMLEFT")
    header.separator=C.Divider(header,149,-58,1,36)
    header.role=C.DirectoryLabel(header,"",44,-60,100)
    U.Text(header,"My role",44,-79,100)
    local crown=header:CreateTexture(nil,"ARTWORK")
    crown:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    crown:SetPoint("TOPLEFT",159,-66);crown:SetSize(21,21)
    local leaders=CreateFrame("Frame",nil,header)
    leaders:SetPoint("TOPLEFT",154,-49);leaders:SetPoint("BOTTOMRIGHT",0,2);leaders:EnableMouse(true)
    local scroll=CreateFrame("ScrollFrame",nil,leaders)
    scroll:SetPoint("TOPLEFT",32,-6);scroll:SetSize(252,21)
    local names=CreateFrame("Frame",nil,scroll)
    names:SetSize(252,21);scroll:SetScrollChild(names)
    header.leader=C.DirectoryLabel(names,"",0,0,252)
    header.leader:SetWordWrap(true);header.leader:ClearAllPoints();header.leader:SetPoint("LEFT")
    header.leaderLabel=U.Text(leaders,"Raid leader",32,-30,252)
    leaders:SetScript("OnMouseWheel",function(_,delta)
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()-delta*15)))
    end)
    C.Tooltip(leaders,"Raid leaders",function() return header.names end)
    function header:DisplayLeaders(team,raid,mixed)
        local list={}
        for _,id in ipairs(W.LootGroupLeaders(team,raid)) do list[#list+1]=W.DisplayName(id) end
        local text=#list>0 and table.concat(list,"\n") or "No leader assigned"
        if self.names~=text then
            self.names=text
            scroll:SetVerticalScroll(0)
            self.leader:SetText(#list>0 and table.concat(list,", ") or "Unassigned")
            self.leaderLabel:SetText(#list>1 and "Raid leaders" or "Raid leader")
        end
         
         
        local height=math.max(21,math.ceil(self.leader:GetStringHeight() or 0)+2)
        local extra=math.min(height-21,mixed and 24 or 100)
        if names:GetHeight()~=height or scroll:GetHeight()~=21+extra then
            names:SetHeight(height);scroll:SetHeight(21+extra)
            leaders:EnableMouseWheel(height>21+extra)
            self:SetHeight(106+extra);self.separator:SetHeight(36+extra)
            Place(self.leaderLabel,32,-30-extra)
        end
        return extra
    end
    return header
end

function U.BuildRaidBrief(pane)
    pane.banner=Banner(pane)
    pane.brief=C.Button(pane,"Raid brief",142,0,-115,function() pane.mode="brief";W.RefreshLootUI() end)
    local b=CreateFrame("Frame",nil,pane,"BackdropTemplate")
    pane.briefPanel=b;b:SetSize(446,365);b:SetPoint("TOPLEFT",0,-151);b:Hide()
    C.Backdrop(b,0,0,0,.78)
    local head=CreateFrame("Frame",nil,b,"BackdropTemplate")
    head.journalTableHeader=true
    head:SetSize(444,31);head:SetPoint("TOPLEFT",1,-1);C.Backdrop(head,.035,.035,.045,1)
    U.Text(head,"NEXT RAID",14,-9,120)
    b.team=U.Text(head,"",142,-9,286);b.team:SetJustifyH("RIGHT")
    b.blank=CreateFrame("Frame",nil,b);b.blank:SetAllPoints()
    local none=C.DirectoryLabel(b.blank,"No upcoming raid",18,-110,410,"GameFontNormalLarge")
    none:SetJustifyH("CENTER")
    b.wait=U.Text(b.blank,"",32,-141,382);b.wait:SetJustifyH("CENTER");b.wait:SetWordWrap(true)
    local details=CreateFrame("Frame",nil,b)
    b.details=details;details:SetAllPoints()
    b.calendar=C.CalendarBox(details,16,-46)
    b.month,b.day=b.calendar.month,b.calendar.day
    b.when=C.DirectoryLabel(details,"",86,-51,344,"GameFontNormalLarge")
    b.invite=U.Text(details,"",86,-79,344)
    b.author=C.DirectoryLabel(details,"",16,-116,414)
    b.note=C.DirectoryLabel(details,"",16,-137,414)
    b.note:SetJustifyV("TOP");b.note:SetWordWrap(true)
    local hover=CreateFrame("Frame",nil,details)
    b.hover=hover;hover:SetPoint("TOPLEFT",14,-115);hover:SetWidth(418);hover:EnableMouse(true)
    C.Tooltip(hover,function() return b.event and "Raid note · "..W.DisplayName(b.event.actor) or "Raid note" end,
        function() return b.event and b.event.note or "" end)
    local footer=CreateFrame("Frame",nil,details)
    footer:SetSize(446,73);footer:SetPoint("BOTTOMLEFT")
    C.Divider(footer,1,0,444,1)
    U.Text(footer,"Your availability",16,-10,160)
    b.answer=U.Text(footer,"",162,-10,268);b.answer:SetJustifyH("RIGHT")
    b.buttons={}
    local function Valid() return pane.guild==W.guildKey and pane.member==W.player end
    local function Failed(message) C.Feedback(b.answer,message,"error") end
    for i,choice in ipairs(replies) do
        local status=choice[1]
        local button=C.Button(footer,choice[2],134,15+(i-1)*141,-34)
        U.BindRaidReply(button,b,status,Valid,Failed)
        C.Tooltip(button,choice[2],"Share your availability for this date with your raid leaders. Click your choice again to clear it.")
        C.ButtonIcon(button,"reply_"..status,true)
        b.buttons[status]=button
    end
end

local function DisplayNext(b,team,raid,compact)
    local e=W.NextRaid(team,raid)
    local extra=b:GetParent().leaderOffset
    b.event=e
    b.team:SetText(W.LootConfig(team).name)
    b:SetHeight((compact and U.rosterHeight-151 or 365)-extra)
    b.blank:SetShown(not e);b.details:SetShown(e~=nil)
    if not e then
        b.wait:SetText("Your raid leader hasn't scheduled a date for "..W.LootRaidLabel(raid).." yet. The next date and invite time will appear here.")
        return
    end
    b.calendar:Display(e.start)
    b.when:SetText(W.RaidLocalDay(e.start,true)..W.DisplayDate("  ·  %H:%M",e.start))
    local invites=(e.inviteAt<=GetServerTime() and "Invites from " or "Invites at ")..InviteClock(e.start,e.inviteAt)
    b.invite:SetText(invites.."   ·   "..W.RaidTimeLabel()..(e.weekly and "   ·   Weekly" or ""))
    b.author:SetText(W.DisplayName(e.actor))
    b.note:SetText(e.note~="" and e.note or "No raid note.")
    b.note:SetHeight((compact and 42 or 132)-extra);b.hover:SetHeight((compact and 64 or 154)-extra)
    b.hover:SetShown(e.note~="")
    local status=W.RaidResponse(e.id,e.start)
    C.Feedback(b.answer,status~="" and replyNames[status] or "Awaiting reply","info")
    for value,button in pairs(b.buttons) do C.SelectButton(button,value==status,true) end
end

function U.RefreshRaidBrief(pane)
    if pane.briefPanel:IsVisible() and pane.guild==W.guildKey and pane.member==W.player then
        DisplayNext(pane.briefPanel,pane.team,pane.raid,pane.mixedMode)
    end
end

function U.DisplayRaidBrief(pane,personal,mixed,role)
    local header=pane.banner
    local active=personal and pane.mode=="brief"
    header:SetShown(personal);pane.brief:SetShown(personal);pane.briefPanel:SetShown(active)
    C.SelectButton(pane.brief,active)
    if personal and pane.mode=="audit" then pane.mode="awards" end
    pane.audit:SetShown(not personal)
    pane.divider:SetShown(not personal)
    pane.title:SetShown(not personal);pane.points:SetShown(not personal)
    pane.role:SetShown(not personal);pane.context:SetShown(not personal)
    pane.roleIcon:SetShown(not personal and roles[role]~=nil)
    header.roleIcon:SetShown(personal and roles[role]~=nil)
    local extra=personal and header:DisplayLeaders(pane.team,pane.raid,mixed) or 0
    if pane.personalMode~=personal or pane.mixedMode~=mixed or pane.leaderOffset~=extra then
        pane.personalMode,pane.mixedMode,pane.leaderOffset=personal,mixed,extra
        Place(pane.origin,380,personal and (mixed and -U.rosterTop or -C.bannerContentTop) or 38-U.rosterTop)
        local height=mixed and U.rosterHeight or 516
        pane:SetHeight(personal and height or U.rosterHeight+38)
        local body=pane.content
        body:ClearAllPoints();body:SetPoint("TOPLEFT",0,personal and -10-extra or 0);body:SetSize(446,personal and height-10-extra or 410)
        if personal then
            Place(pane.brief,0,-115-extra);Place(pane.briefPanel,0,-151-extra)
            Place(pane.history,150,-105,146);Place(pane.totals,304,-105,142)
            pane.history:SetText("Allocations")
            Place(pane.entries,0,-141);pane.entries:SetViewportSize(446,height-151-extra)
            Place(pane.empty,20,-141-math.floor((height-151-extra)/2))
        else
            pane.history:SetText("Loot history")
            Place(pane.history,20,-106,140);Place(pane.audit,168,-106,140);Place(pane.totals,316,-106,122)
            Place(pane.entries,20,-146);pane.entries:SetViewportSize(426,260)
            Place(pane.empty,30,-269)
        end
        pane.expand:ClearAllPoints()
        if personal then
            pane.expand:SetParent(header.bar);pane.expand:SetWidth(114)
            pane.expand:SetPoint("TOPRIGHT",header.bar,"TOPRIGHT",-12,-11)
            C.Tooltip(pane.expand,"Full loot profile","View your allocations for this raid across all teams.")
        else
            pane.expand:SetParent(pane);pane.expand:SetWidth(148)
            pane.expand:SetPoint("TOPLEFT",186,-420)
            C.Tooltip(pane.expand,"Full loot profile","View all records, move or remove eligible awards and see the complete audit history.")
        end
    end
    if not personal then return end
    local raid=W.LootRaid(pane.raid)
    header.name:SetText(raid[2].." #"..raid.group)
    header.total:SetText(W.LootPointsLabel(W.LootPoints(pane.team,pane.raid,pane.member)))
    if active then DisplayNext(pane.briefPanel,pane.team,pane.raid,mixed) end
end
