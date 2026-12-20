local _,W=...
local C,T=W.UIComponents,W.Theme
local U={};W.LootUI=U
local window,adjust,confirm,dropsPopup,rollPopup,enablePopup,testPopup,importPopup,leaderEditor,renamePopup,rosterPopup
local profiles={}
local teamID,raidID,refreshing,refreshingOptions
local optionPages={}
local popupFrames={}
local popupStack={}
local anchors={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
local function PositionNumber(value,limit)
    return W.IsPublic(value) and type(value)=="number" and value==value and math.abs(value)<=limit
end
local function RestorePopupPosition(f)
    if f.lootPopupDragging or f.lootPopupResizing==true then return false end
    local positions=WendigoGamingDB and WendigoGamingDB.lootPopupPositions
    local saved=type(positions)=="table" and positions[f.lootPopupID]
    if type(saved)~="table" or not anchors[saved.point] or not anchors[saved.relativePoint]
        or not PositionNumber(saved.x,100000) or not PositionNumber(saved.y,100000) then return false end
    local scale=f:GetEffectiveScale();local ratio=1
    if PositionNumber(saved.scale,100) and saved.scale>0 and PositionNumber(scale,100) and scale>0 then ratio=saved.scale/scale end
    f:ClearAllPoints();f:SetPoint(saved.point,UIParent,saved.relativePoint,saved.x*ratio,saved.y*ratio)
    f.lootPopupMoved=true;return true
end
local function SavePopupPosition(f)
    local point,relative,relativePoint,x,y=f:GetPoint(1)
    relativePoint=relativePoint or point;x=x or 0;y=y or 0
    if not WendigoGamingDB or not anchors[point] or not anchors[relativePoint] or relative and relative~=UIParent
        or not PositionNumber(x,100000) or not PositionNumber(y,100000) then return end
    if type(WendigoGamingDB.lootPopupPositions)~="table" then WendigoGamingDB.lootPopupPositions={} end
    local scale=f:GetEffectiveScale()
    WendigoGamingDB.lootPopupPositions[f.lootPopupID]={point=point,relativePoint=relativePoint,x=x,y=y,
        scale=PositionNumber(scale,100) and scale>0 and scale or 1}
end
function W.RestoreLootPopupPositions()
    for _,f in pairs(popupFrames) do RestorePopupPosition(f) end
end
local function PlaceProfiles()
    local count=0
    for _,f in ipairs(profiles) do if f:IsShown() then count=count+1 end end
    if count==0 then return end
    local width=UIParent.GetWidth and UIParent:GetWidth()
    local space=type(width)=="number" and width*UIParent:GetEffectiveScale()/profiles[1]:GetEffectiveScale() or 0
    local paired=count>=2 and space>=1240
     
    local right,left=306,-306
    if window and window:IsVisible() and space>=1100 then
        local center=window:GetCenter()
        local ratio=window:GetEffectiveScale()/profiles[1]:GetEffectiveScale()
        local offset=type(center)=="number" and center*ratio-space/2 or 0
        right=math.max(308-space/2,math.min(space/2-308,offset+310-54*ratio))
        left=math.max(308-space/2,offset-310-152*ratio)
        if paired and right-left<612 then right,left=306,-306 end
    elseif not paired then right=0 end
    local index=0
    for _,f in ipairs(profiles) do
        if f:IsShown() then
            if not f.lootPopupMoved and not f.lootPopupDragging then
                local step=paired and math.floor(index/2) or index
                local x=paired and (index%2==0 and right or left) or right-(step%6)*36
                f:ClearAllPoints();f:SetPoint("CENTER",UIParent,"CENTER",x,-(step%6)*36)
            end
            index=index+1
        end
    end
end
function W.ResetLootPopupPositions()
    if WendigoGamingDB then WendigoGamingDB.lootPopupPositions={} end
    for _,f in pairs(popupFrames) do
        if f.lootPopupDragging or f.lootPopupResizing==true then f:StopMovingOrSizing() end
        f.lootPopupMoved=false;f.lootPopupDragging=false;f.lootPopupResizing=false;f.lootPopupPlacement=false
        f:ClearAllPoints();f:SetPoint("CENTER")
    end
    PlaceProfiles()
    if W.RefreshLootTrackingUI then W.RefreshLootTrackingUI() end
end
local function Text(parent,value,x,y,width,large)
    local label=C.Label(parent,value,x,y,large and "GameFontNormalLarge" or "GameFontHighlightSmall")
    label:SetWidth(width);label:SetJustifyH("LEFT");label:SetWordWrap(false);return label
end
local function RaiseLootPopup(f)
    local stack={}
    for _,other in ipairs(popupStack) do if other~=f and other:IsShown() then stack[#stack+1]=other end end
    stack[#stack+1]=f;popupStack=stack
    for i,other in ipairs(stack) do other:SetFrameLevel(100+(i-1)*20) end
end
local function Popup(name,title,width,height)
    local f=CreateFrame("Frame",name,UIParent,"BackdropTemplate");f:Hide();f:SetSize(width,height);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:EnableMouse(true)
    f.lootPopupMoved=false;f.lootPopupDragging=false;f.lootPopupResizing=false;f.lootPopupPlacement=false
    f.lootPopupID=name;popupFrames[name]=f
    C.Backdrop(f,.015,.015,.022,.99);f:SetClampedToScreen(true);W.TrackAddonWindow(f);W.TrackCombatFrame(f)
    function f:BringToFront() RaiseLootPopup(self) end
    RestorePopupPosition(f);f:HookScript("OnShow",function() RestorePopupPosition(f);f:BringToFront() end)
    local function Start()
        if W.settings.windowLocked or W.CombatUIBlocked() or f.lootPopupResizing then return end
        f.lootPopupDragging=true;f:StartMoving()
    end
    local function Stop()
        if not f.lootPopupDragging then return end
        f:StopMovingOrSizing();f.lootPopupDragging=false;f.lootPopupMoved=true;SavePopupPosition(f)
    end
    f:RegisterForDrag("LeftButton");f:SetScript("OnDragStart",Start);f:SetScript("OnDragStop",Stop);f:HookScript("OnHide",Stop)
    f.dragBar=CreateFrame("Frame",nil,f);f.dragBar:SetPoint("TOPLEFT",8,-3);f.dragBar:SetPoint("TOPRIGHT",-44,-3);f.dragBar:SetHeight(34)
    f.dragBar:EnableMouse(true);f.dragBar:RegisterForDrag("LeftButton");f.dragBar:SetScript("OnDragStart",Start);f.dragBar:SetScript("OnDragStop",Stop)
    C.Tooltip(f.dragBar,"Move window",function() return W.settings.windowLocked and "Window positions are locked in Options." or "Drag this title bar to move the window." end)
    f.title=Text(f,title,20,-16,width-60,true);f.close=C.Button(f,"X",24,width-42,-12,function() f:Hide() end)
    f.notice=Text(f,"",20,-height+28,width-40)
    table.insert(UISpecialFrames,name);return f
end
local function PlacePopup(f,mode,x)
    if f.lootPopupMoved or f.lootPopupDragging or f.lootPopupResizing==true or f.lootPopupPlacement==mode then return end
    f:ClearAllPoints();f:SetPoint("CENTER",UIParent,"CENTER",x,0);f.lootPopupPlacement=mode
end
local function FooterNotice(f,x,y,width)
    f.notice:ClearAllPoints();f.notice:SetPoint("TOPLEFT",x,y);f.notice:SetWidth(width);f.notice:SetWordWrap(true)
end
local function Feedback(label,ok,message) C.Feedback(label,message or (ok and "Saved." or "Could not save."),ok and "success" or "error") end
local function Confirm(title,message,action)
    if not confirm then
        confirm=Popup("WendigoGamingLootConfirm","",380,168);confirm:SetFrameLevel(100)
        confirm.message=Text(confirm,"",16,-48,348);confirm.message:SetWordWrap(true)
        C.Button(confirm,"Cancel",112,16,-118,function() confirm:Hide() end)
        C.Button(confirm,"Confirm",112,252,-118,function()
            local fn=confirm.action;confirm:Hide();if fn then fn() end
        end,true)
    end
    confirm.title:SetText(title);confirm.message:SetText(message);confirm.action=action;confirm:BringToFront();confirm:Show()
end
function W.ShowLootTeamRename(teamID)
    if not W.CanConfigureLootTeam(teamID) or W.CombatUIBlocked() then return false end
    local team=W.LootConfig(teamID);if not team or not team.enabled then return false end
    if not renamePopup then
        renamePopup=Popup("WendigoGamingLootRenameTeam","Rename team",380,206)
        Text(renamePopup,"Team name",16,-48,348)
        renamePopup.name=C.Input(renamePopup,348,16,-72,60)
        C.Button(renamePopup,"Cancel",112,16,-126,function() renamePopup:Hide() end)
        local function SaveName()
            if renamePopup.guild~=W.guildKey then Feedback(renamePopup.notice,false,"Your guild changed. Reopen this window.");return end
            local ok,message=W.RenameLootTeam(renamePopup.team,renamePopup.name:GetText())
            if ok then renamePopup:Hide() else Feedback(renamePopup.notice,false,message) end
        end
        renamePopup.save=C.Button(renamePopup,"Save name",112,252,-126,SaveName,true)
        FooterNotice(renamePopup,16,-172,348)
        renamePopup.name:SetScript("OnEnterPressed",SaveName)
    end
    renamePopup.team,renamePopup.guild=team.key,W.guildKey;renamePopup.notice:SetText("")
    renamePopup.name:SetText(team.name);renamePopup:Show();renamePopup.name:SetFocus();renamePopup.name:HighlightText();return true
end
local function Choice(parent,width,x,y,choices,selected,change)
    local button=C.Button(parent,"",width,x,y,function(self)
        C.Pick(self,choices(),selected(),function(id) change(id);self:Refresh() end)
    end)
    C.Dropdown(button)
    function button:Refresh()
        local id=selected();self:SetText("Select...")
        for _,entry in ipairs(choices()) do if entry[1]==id then self:SetText(entry[2]);break end end
    end
    button:Refresh();return button
end
local function TeamChoices(all,managed)
    local choices={};for _,team in ipairs(W.LootTeams(nil,all)) do if not managed or W.CanManageLoot(team.key) then choices[#choices+1]={team.key,team.name} end end;return choices
end
local function People()
    local choices={};for name in pairs(W.roster) do if W.LootEligibleMember(name) then choices[#choices+1]={name,W.DisplayName(name)} end end
    table.sort(choices,function(a,b) return a[2]<b[2] end);return choices
end
local function ResolveTeam(id,all,managed)
    local teams=W.LootTeams(nil,all)
    local first
    for _,team in ipairs(teams) do if not managed or W.CanManageLoot(team.key) then first=first or team;if team.key==id then return team end end end
    return first
end
local function ResolveRosterRaid(team,id)
    if not team then return end
    if W.CanEditLootRoster(team.key,id) then return id end
    for _,raid in ipairs(W.LootRaidGroups(team)) do if W.CanEditLootRoster(team.key,raid[1]) then return raid[1] end end
end
local function ScrollList(parent,x,y,width,height,rowHeight,render,headerHeight)
    headerHeight=headerHeight or 0
    local box=CreateFrame("Frame",nil,parent,"BackdropTemplate");box:SetPoint("TOPLEFT",x,y);box:SetSize(width,height);C.Backdrop(box,0,0,0,.78)
    box.rows={};box.offset=0;box.items={};box.header=false;box.wheelParent=false
    local count=math.max(1,math.floor((height-12-headerHeight)/rowHeight))
    box.visibleCount=count;box.onRefresh=false
    if headerHeight>0 then
        box.header=CreateFrame("Frame",nil,box,"BackdropTemplate");box.header:SetPoint("TOPLEFT",1,-1);box.header:SetSize(width-2,headerHeight)
        box.header.journalTableHeader=true
        C.Backdrop(box.header,.035,.035,.045,1)
    end
    local slider=CreateFrame("Slider",nil,box,headerHeight>0 and "BackdropTemplate" or "UIPanelScrollBarTemplate")
    if headerHeight>0 then
        slider:SetPoint("TOPRIGHT",-8,-8-headerHeight);slider:SetPoint("BOTTOMRIGHT",-8,8);slider:SetWidth(12)
        C.Backdrop(slider,.025,.025,.032,1)
        box.thumb=slider:CreateTexture(nil,"OVERLAY");box.thumb:SetTexture("Interface\\Buttons\\WHITE8X8");box.thumb:SetSize(10,30)
        W.ThemeColor(box.thumb,"SetVertexColor","crimson");slider:SetThumbTexture(box.thumb)
        W.TrackThemeWidget(slider,"scroll",{thumb=box.thumb,width=10,height=30})
    else slider:SetPoint("TOPRIGHT",-2,-18);slider:SetPoint("BOTTOMRIGHT",-2,18);slider:SetWidth(14) end
    box.slider=slider
    slider:SetOrientation("VERTICAL");slider:SetValueStep(1);slider:SetObeyStepOnDrag(true)
    local function EnsureRows()
        for i=#box.rows+1,count do
            local row=CreateFrame("Frame",nil,box);row:SetPoint("TOPLEFT",8,-6-headerHeight-(i-1)*rowHeight);row:SetSize(width-38,rowHeight)
            row.label=false;row.name=false;row.item=false
            box.rows[i]=row
        end
    end
    EnsureRows()
    function box:Refresh(items)
        self.items=items or self.items;self.offset=math.min(self.offset,math.max(0,#self.items-count))
        slider.updating=true;slider:SetMinMaxValues(0,math.max(0,#self.items-count));slider:SetValue(self.offset);slider.updating=false
        slider:SetShown(#self.items>count)
        for i,row in ipairs(self.rows) do local item=i<=count and self.items[self.offset+i];row:SetShown(item~=nil and item~=false);if item then render(row,item) end end
        if self.onRefresh then self.onRefresh(self) end
    end
    function box:SetViewportSize(newWidth,newHeight)
        newWidth=math.max(64,math.min(2000,newWidth));newHeight=math.max(headerHeight+12+rowHeight,math.min(2200,newHeight))
        local visible=math.max(1,math.floor((newHeight-12-headerHeight)/rowHeight))
        if visible==count and self:GetHeight()==newHeight and self:GetWidth()==newWidth then return end
        width=newWidth;count=visible;self.visibleCount=count;self:SetSize(width,newHeight);EnsureRows()
        if self.header then self.header:SetWidth(width-2) end
        for _,row in ipairs(self.rows) do row:SetWidth(width-38) end
        self:Refresh()
    end
    function box:SetViewportHeight(value)
        self:SetViewportSize(width,value)
    end
    slider:SetScript("OnValueChanged",function(self,value) if not self.updating then C.HideMenu();box.offset=math.floor(value+.5);box:Refresh() end end)
    local function Wheel(_,delta)
        C.HideMenu()
        local outer=box.wheelParent
        if outer then
            local current,limit=outer:GetVerticalScroll(),outer:GetVerticalScrollRange()
            if current<limit-.5 or delta>0 and box.offset==0 and current>0 then
                outer:SetVerticalScroll(math.max(0,math.min(limit,current-delta*40)));return
            end
        end
        slider:SetValue(box.offset-delta*3)
    end
    box:EnableMouseWheel(true);box:SetScript("OnMouseWheel",Wheel)
    slider:EnableMouseWheel(true);slider:SetScript("OnMouseWheel",Wheel)
    if type(box.SetPropagateMouseWheel)=="function" then box:SetPropagateMouseWheel(false);slider:SetPropagateMouseWheel(false) end
    return box
end
local function RefreshLeaderEditor()
    leaderEditor.list:Refresh(leaderEditor.selected)
    leaderEditor.add:SetEnabled(#leaderEditor.selected<W.MAX_LOOT_LEADERS)
    leaderEditor.add:SetText("Add Raid Leader ("..#leaderEditor.selected.." selected)")
end
function W.ShowLootLeaderEditor(teamID,raid)
    if not W.LootAdmin() or W.CombatUIBlocked() then return false end
    local team=W.LootConfig(teamID);if not team or raid and not W.LootRaidEnabled(team,raid) then return false end
    if not leaderEditor then
        leaderEditor=Popup("WendigoGamingLootLeaders","Raid Leaders",600,440)
        leaderEditor.context=Text(leaderEditor,"",20,-50,560)
        leaderEditor.add=C.Button(leaderEditor,"Add Raid Leader",560,20,-86,function(self)
            local selected={};for _,name in ipairs(leaderEditor.selected) do selected[name]=true end
            local choices={};for _,entry in ipairs(People()) do if not selected[entry[1]] then choices[#choices+1]=entry end end
            C.Pick(self,choices,nil,function(name)
                if #leaderEditor.selected<W.MAX_LOOT_LEADERS then leaderEditor.selected[#leaderEditor.selected+1]=name;RefreshLeaderEditor() end
            end)
        end)
        C.Dropdown(leaderEditor.add)
        C.Tooltip(leaderEditor.add,"Add a Raid Leader","Select up to "..W.MAX_LOOT_LEADERS.." guild members ranked Raider or above. Save leaders applies the whole selection.")
        leaderEditor.list=ScrollList(leaderEditor,20,-130,560,210,34,function(row,name)
            if not row.label then
                row.label=Text(row,"",2,-6,388)
                row.remove=C.Button(row,"Remove",110,398,-2,function()
                    for i,value in ipairs(leaderEditor.selected) do if value==row.member then table.remove(leaderEditor.selected,i);break end end
                    RefreshLeaderEditor()
                end)
            end
            row.member=name;row.label:SetText(W.DisplayName(name))
        end)
        leaderEditor.defaults=C.Button(leaderEditor,"Use team defaults",170,20,-362,function()
            if leaderEditor.guild~=W.guildKey then Feedback(leaderEditor.notice,false,"Your guild changed. Reopen this window.");return end
            local ok,message=W.SetLootGroupLeader(leaderEditor.team,leaderEditor.raid,nil);Feedback(leaderEditor.notice,ok,ok and "Team defaults applied." or message)
            if ok then leaderEditor:Hide() end
        end)
        C.Button(leaderEditor,"Clear selection",150,200,-362,function() leaderEditor.selected={};RefreshLeaderEditor() end)
        leaderEditor.save=C.Button(leaderEditor,"Save leaders",160,420,-362,function()
            if leaderEditor.guild~=W.guildKey then Feedback(leaderEditor.notice,false,"Your guild changed. Reopen this window.");return end
            local ok,message
            if leaderEditor.raid then ok,message=W.SetLootGroupLeaders(leaderEditor.team,leaderEditor.raid,leaderEditor.selected)
            else ok,message=W.SetLootTeamLeaders(leaderEditor.team,leaderEditor.selected) end
            Feedback(leaderEditor.notice,ok,ok and "Raid Leaders updated." or message);if ok then leaderEditor:Hide() end
        end,true)
    end
    C.HideMenu();leaderEditor.team,leaderEditor.raid,leaderEditor.guild=teamID,raid or false,W.guildKey
    leaderEditor.selected=raid and W.LootGroupLeaders(team,raid) or W.LootDefaultLeaders(team)
    leaderEditor.title:SetText(raid and "Group Raid Leaders" or "Default Raid Leaders")
    leaderEditor.context:SetText(team.name.." | "..(raid and W.LootRaidLabel(raid) or "Team defaults"))
    leaderEditor.defaults:SetShown(raid~=nil);leaderEditor.notice:SetText("");RefreshLeaderEditor();leaderEditor:Show();return true
end
local function LeadersButton(parent,width,x,y,teamID,raidID,group)
    local button=C.Button(parent,"",width,x,y,function() W.ShowLootLeaderEditor(teamID(),group and raidID() or nil) end);C.Dropdown(button)
    function button:Refresh()
        local team=W.LootConfig(teamID());local raid=group and raidID() or nil
        local leaders=group and W.LootGroupLeaders(team,raid) or W.LootDefaultLeaders(team)
        local inherited=group and team and not (team.groupLeaders and team.groupLeaders[raid]~=nil) and not (team.groupLeaderLists and team.groupLeaderLists[raid]~=nil)
        self:SetText((inherited and "Team defaults: " or "")..(#leaders==0 and "Unassigned" or W.DisplayName(leaders[1])..(#leaders>1 and " +"..(#leaders-1) or "")))
    end
    C.Tooltip(button,group and "Raid Leaders for this group" or "Default Raid Leaders",function()
        local team=W.LootConfig(teamID());local names=group and W.LootGroupLeaders(team,raidID()) or W.LootDefaultLeaders(team)
        local labels={};for _,name in ipairs(names) do labels[#labels+1]=W.DisplayName(name) end
        return (#labels>0 and table.concat(labels,"\n").."\n\n" or "").."Click to add or remove Raid Leaders. "..
            (group and "These assignments apply to this numbered raid group." or "Groups without individual assignments use these team defaults.")
    end)
    button:Refresh();return button
end
local function RaidTabs(parent,x,y,totalWidth,onselect)
    local tabs={entries={},byID={},totalWidth=totalWidth,x=x,y=y,starts={},page=1}
     
    tabs.viewport=CreateFrame("ScrollFrame",nil,parent)
    tabs.viewport:SetSize(totalWidth,36)
    tabs.strip=CreateFrame("Frame",nil,tabs.viewport)
    tabs.strip:SetSize(totalWidth,36)
    tabs.viewport:SetScrollChild(tabs.strip)
    local function Step(delta)
        local first=tabs.starts[tabs.page+delta]
        if first then onselect(tabs.entries[first][1]) end
    end
    tabs.previous=C.Button(parent,"<",24,x,y,function() Step(-1) end)
    tabs.next=C.Button(parent,">",24,x+tabs.totalWidth-24,y,function() Step(1) end)
    C.Tooltip(tabs.previous,"Previous raid groups","Show the previous numbered raid groups.")
    C.Tooltip(tabs.next,"Next raid groups","Show the next numbered raid groups.")
    for i,raid in ipairs(W.LootRaidGroups(nil,true)) do
        local button=C.NavigationTab(tabs.strip,raid[2],raid[1],0,-6,totalWidth,function() onselect(raid[1]) end)
        button.label:SetWordWrap(false);C.Tooltip(button,raid[2],"This group has its own roster. Each player's +1 total is shared across all teams and groups for this raid.")
        tabs[i]=button;tabs.byID[raid[1]]=button
    end
    return tabs
end
local function RefreshRaidTabs(tabs,entries,selected)
    local gap,padding=4,24
    local widths,total={},0
    for i,raid in ipairs(entries) do
        local label=tabs.byID[raid[1]].label
         
        local width=label.GetUnboundedStringWidth and label:GetUnboundedStringWidth()
        if type(width)~="number" or width<=0 then
            label:SetWidth(0)
            width=label:GetStringWidth()
        end
        if type(width)~="number" or width<=0 then width=#raid[2]*7 end
        widths[i]=math.ceil(width)+padding
        total=total+widths[i]+(i>1 and gap or 0)
    end
    local paged=total>tabs.totalWidth and #entries>1
    local inset=paged and 30 or 0
    local available=tabs.totalWidth-2*inset
    local starts,positions,used,page={1},{},0,1
    local length=0
    for i,raid in ipairs(entries) do
        widths[i]=math.min(widths[i],available)
        if used+widths[i]>available then starts[#starts+1]=i;used=0 end
        if raid[1]==selected then page=#starts end
        positions[i]=length
        length=length+widths[i]+gap
        used=used+widths[i]+gap
    end
    tabs.entries,tabs.starts,tabs.page=entries,starts,page
    local y=tabs.y
     
    local stripWidth=math.max(available,length-gap)
    local offset=math.min(positions[starts[page]] or 0,stripWidth-available)
    tabs.viewport:ClearAllPoints();tabs.viewport:SetPoint("TOPLEFT",tabs.x+inset,y+6)
    tabs.viewport:SetWidth(available);tabs.strip:SetWidth(stripWidth)
    tabs.viewport:SetHorizontalScroll(offset)
    local visible={}
    for i,raid in ipairs(entries) do
        local left=positions[i]-offset
        local right=left+widths[i]
        if right>0 and left<available then
            local button=tabs.byID[raid[1]]
            visible[button]=true
            button.tabX=positions[i]
            button:SetWidth(widths[i]);button.label:SetWidth(widths[i]-16)
            button:SetHitRectInsets(math.max(0,-left),math.max(0,right-available),0,0)
            W.SetJournalTabClip(button,math.max(0,-left),math.max(0,right-available))
            C.SelectButton(button,selected==button.tabID)
        end
    end
    for _,button in ipairs(tabs) do
        if not visible[button] and button.selected then C.SelectButton(button,false) end
        button:SetShown(visible[button]==true)
    end
    tabs.previous:ClearAllPoints();tabs.previous:SetPoint("TOPLEFT",tabs.x,y)
    tabs.next:ClearAllPoints();tabs.next:SetPoint("TOPLEFT",tabs.x+tabs.totalWidth-24,y)
    tabs.previous:SetShown(paged);tabs.next:SetShown(paged)
    tabs.previous:SetEnabled(page>1);tabs.next:SetEnabled(page<#starts)
end
local function AuditText(record)
    local team=W.LootConfig(record.team)
    return date("%d/%m/%y %H:%M",record.updatedAt).." | "..(team and team.name or "Former team").." | "..W.LootRaidLabel(record.raid).." | "..W.DisplayName(record.member).." | "..
        (record.action=="award" and (record.spec=="main" and "+1" or "Off spec (+0)") or record.action=="move" and "Transferred" or "Removed")..
        " | "..record.item.." | "..W.DisplayName(record.actor)..(record.reason~="" and " | "..record.reason or "")
end
local function AuditList(parent,x,y,width,height)
    return ScrollList(parent,x,y,width,height,40,function(row,record)
        if not row.label then row.label=Text(row,"",2,-2,width-52);row.label:SetWordWrap(true) end
        row.label:SetText(AuditText(record));C.Tooltip(row,"Loot audit",AuditText(record));row:EnableMouse(true)
    end)
end
local importStatus={ready="Ready",added="Added",existing="Already in group",duplicate="Duplicate in paste",unknown="Not found in guild",
    ineligible="Not eligible",full="Raid group full",invalid="Use one name per row",failed="Could not add"}
local function RenderImport(report)
    importPopup.report=report
    importPopup.preview:Refresh(report and report.rows or {})
    local ready=report and report.ready or 0
    local skipped=report and #report.rows-ready-report.added or 0
    importPopup.summary:SetText(report and (report.added>0 and (report.added.." added | "..skipped.." skipped") or ready.." ready | "..skipped.." skipped") or "")
    importPopup.commit:SetText(ready>0 and "Import "..ready.." player"..(ready==1 and "" or "s") or "Import players")
    importPopup.commit:SetEnabled(ready>0 and not importPopup.busy)
end
function W.RefreshLootImport()
    if not importPopup or not importPopup:IsShown() or importPopup.busy then return end
    if importPopup.guild~=W.guildKey or not W.CanEditLootRoster(importPopup.team,importPopup.raid) then
        RenderImport(nil);importPopup:Hide();return
    end
    local report,message=W.PreviewLootImport(importPopup.team,importPopup.raid,importPopup.input:GetText())
    RenderImport(report);importPopup.notice:SetText(message or "")
end
function W.ShowLootImport(team,raid)
    if W.CombatUIBlocked() or not W.CanEditLootRoster(team,raid) then return false end
    if not importPopup then
        importPopup=Popup("WendigoGamingLootImport","Import raid players",700,650);importPopup.busy=false
        importPopup.context=Text(importPopup,"",20,-50,660)
        Text(importPopup,"Paste one player per line. Tables and bold names are accepted.",20,-82,660)
        local surface=CreateFrame("Frame",nil,importPopup,"BackdropTemplate");surface:SetPoint("TOPLEFT",20,-112);surface:SetSize(660,176);C.Backdrop(surface,0,0,0,.95)
        local scroll=CreateFrame("ScrollFrame",nil,surface,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",8,-8);scroll:SetPoint("BOTTOMRIGHT",-28,8)
        scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",function(self,delta)
            self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*40)))
        end)
        local input=CreateFrame("EditBox",nil,scroll);input:SetMultiLine(true);input:SetAutoFocus(false);input:SetFontObject("ChatFontNormal");W.TrackFont(input,"ChatFontNormal")
        input:SetSize(620,160);input:SetTextInsets(2,2,2,2);W.ThemeColor(input,"SetTextColor","bone");input:SetMaxLetters(32768)
        input:EnableMouseWheel(false);if type(input.SetPropagateMouseWheel)=="function" then input:SetPropagateMouseWheel(true) end
        scroll:SetScrollChild(input);importPopup.input=input;importPopup.inputScroll=scroll
        input:SetScript("OnTextChanged",W.RefreshLootImport)
        input:SetScript("OnCursorChanged",function(_,_,y,_,height)
            local visible=scroll:GetHeight()
            if type(y)~="number" or type(height)~="number" or type(visible)~="number" then return end
            local top=-y;local offset=scroll:GetVerticalScroll()
            if top<offset then scroll:SetVerticalScroll(top)
            elseif top+height>offset+visible then scroll:SetVerticalScroll(top+height-visible) end
        end)
        input:SetScript("OnEscapePressed",function() importPopup:Hide() end)
        surface:EnableMouse(true);surface:SetScript("OnMouseDown",function() input:SetFocus() end)
        Text(importPopup,"PREVIEW",20,-308,660,true)
        importPopup.preview=ScrollList(importPopup,20,-338,660,192,28,function(row,record)
            if not row.label then row.label=Text(row,"",2,-4,384);row.status=Text(row,"",390,-4,218) end
            row.label:SetText(record.label);row.status:SetText(importStatus[record.status] or record.status)
            local ready=record.status=="ready" or record.status=="added"
            local skipped=record.status=="existing" or record.status=="duplicate"
            if W.IsBlizzlikeTheme() then
                row.status:SetTextColor(unpack(ready and {.16,.35,.075} or skipped and T.muted or T.crimson))
            else row.status:SetTextColor(unpack(ready and W.AppearanceColors.emerald or skipped and T.muted or W.AppearanceColors.gold)) end
            row:EnableMouse(true);C.Tooltip(row,record.label,record.detail or importStatus[record.status])
        end)
        importPopup.summary=Text(importPopup,"",20,-550,660)
        C.Button(importPopup,"Cancel",150,20,-594,function() importPopup:Hide() end)
        importPopup.commit=C.Button(importPopup,"Import players",180,500,-594,function()
            importPopup.busy=true;importPopup.commit:SetEnabled(false);C.HideMenu()
            local ok,message,report=W.ImportLootMembers(importPopup.team,importPopup.raid,importPopup.input:GetText(),importPopup.guild)
            importPopup.busy=false;RenderImport(report);Feedback(importPopup.notice,ok,message)
        end,true)
        C.Tooltip(importPopup.commit,"Import into this raid group","Add only the ready players. Existing players, roles and +1 totals are preserved. New players start as Ranged DPS; change their roles in the roster afterward.")
        importPopup:SetScript("OnHide",function() input:ClearFocus() end)
    end
    C.HideMenu();importPopup.team,importPopup.raid,importPopup.guild=team,raid,W.guildKey
    importPopup.context:SetText(W.LootConfig(team).name.." | "..W.LootRaidLabel(raid))
    importPopup.input:SetText("");importPopup.inputScroll:SetVerticalScroll(0);importPopup:Show();W.RefreshLootImport();importPopup.input:SetFocus();return true
end
local inlineAdjustment
local allocationLinkHooks={}
local function InsertAllocationLink(link)
    if W.CombatUIBlocked() then return end
    local form=inlineAdjustment and inlineAdjustment:IsVisible() and inlineAdjustment.item:HasFocus() and inlineAdjustment or adjust
    if dropsPopup and dropsPopup:IsVisible() and dropsPopup.item:HasFocus() then
        if not W.LootTrackingValid() then return end
        form=dropsPopup
    elseif not form or not form:IsVisible() or not form.item:HasFocus()
        or form.guild~=W.guildKey or not W.CanManageLootGroup(form.team,form.raid) then return end
    if not W.IsPublic(link) or type(link)~="string" or #link>400 or not link:find("|Hitem:",1,true) then return end
    local id=tonumber(link:match("|Hitem:(%d+)"));if not id or id<1 or id>2147483647 then return end
    if form.item:GetText()~=link then form.item:SetText(link) end
    form.item:SetCursorPosition(#link);form.item:HighlightText(0,0);form.notice:SetText("")
end
local function HookAllocationLinks()
    if type(hooksecurefunc)~="function" then return end
    if not allocationLinkHooks.modern and type(ChatFrameUtil)=="table" and type(ChatFrameUtil.InsertLink)=="function" then
        hooksecurefunc(ChatFrameUtil,"InsertLink",InsertAllocationLink);allocationLinkHooks.modern=true
    end
    if not allocationLinkHooks.legacy and type(ChatEdit_InsertLink)=="function" then
        hooksecurefunc("ChatEdit_InsertLink",InsertAllocationLink);allocationLinkHooks.legacy=true
    end
end
local function OpenAdjustment(team,raid,member,pane)
    if not W.CanManageLootGroup(team,raid) then return end
    local form=pane and inlineAdjustment
    if not pane then form=adjust end
    if not form then
        if pane then
            form=CreateFrame("Frame","WendigoGamingInlineAllocation",pane,"BackdropTemplate")
            form:Hide();form:SetSize(420,304);form:SetPoint("TOPLEFT",18,-106)
            form:SetFrameLevel(pane:GetFrameLevel()+10);form:EnableMouse(true)
            C.Backdrop(form,.11,.11,.125,1)
            Text(form,"Add a loot allocation",20,-14,380,true)
            form.notice=Text(form,"",20,-272,380)
            C.Button(form,"Cancel",120,20,-232,function() form:Hide() end)
            form:SetScript("OnShow",function()
                pane.history:Hide();pane.audit:Hide();pane.entries:Hide();pane.empty:Hide()
                pane.add:SetEnabled(false);pane.expand:SetEnabled(false)
            end)
            form:HookScript("OnHide",function()
                pane.history:Show();pane.audit:Show();pane.entries:Show();pane.empty:Show()
                pane.add:SetEnabled(true);pane.expand:SetEnabled(true)
            end)
            inlineAdjustment=form
        else
            form=Popup("WendigoGamingLootAdjustment","Add a loot allocation",420,300)
            adjust=form
        end
        Text(form,"Item link or item ID",20,-48,380);form.item=C.Input(form,380,20,-66,400)
        C.Tooltip(form.item,"Item link or item ID","Focus this field, then Shift-click an item from your bags, equipment, loot or chat. Each item replaces the previous selection. You can also type an item ID or paste a link.")
        Text(form,"Date (YYYY-MM-DD)",20,-106,160);form.date=C.Input(form,160,20,-124,10)
        Text(form,"Spec",200,-106,200);form.specValue="main"
        form.spec=Choice(form,200,200,-124,function() return {{"main","Main spec (+1)"},{"off","Off spec (+0)"}} end,function() return form.specValue end,function(id) form.specValue=id end)
        Text(form,"Reason / note",20,-164,380);form.reason=C.Input(form,380,20,-182,200)
        C.Button(form,"Add allocation",180,220,-232,function()
            if form.guild~=W.guildKey then return end
            local value=form.item:GetText();local id=tonumber(value) or tonumber(value:match("item:(%d+)"));local stamp=W.LootDate(form.date:GetText())
            if not id or not stamp then Feedback(form.notice,false,"Enter an item link/ID and a valid date.");return end
            local link=value
            if tonumber(value) then
                if type(GetItemInfo)=="function" then local _,itemLink=GetItemInfo(id);if W.IsPublic(itemLink) and type(itemLink)=="string" then link=itemLink end end
                if tonumber(link) then link="|Hitem:"..id.."|h[Item "..id.."]|h" end
            end
            local ok,message=W.RecordLootAward(form.team,form.raid,form.member,form.specValue,link,id,stamp,"Manual: "..form.reason:GetText())
            Feedback(form.notice,ok,message);if ok then form:Hide();U.RefreshProfile() end
        end,true)
        form:HookScript("OnHide",function() form.item:ClearFocus();form.date:ClearFocus();form.reason:ClearFocus() end)
    end
    HookAllocationLinks()
    form.team,form.raid,form.member,form.guild=team,raid,member,W.guildKey
    if not pane then form.title:SetText("Allocate to "..W.DisplayName(member)) end
    form.item:SetText("");form.date:SetText(date("%Y-%m-%d",GetServerTime()));form.reason:SetText("");form.specValue="main";form.spec:Refresh();form.notice:SetText("");if not pane then form:BringToFront() end;form:Show();form.item:SetFocus()
end
local function ProfileHistory(raid,member,audit)
    local records=audit and W.LootRaidAudit(raid,member) or W.LootRaidAwards(raid,member)
    if member==W.player or W.LootAdmin() then return records end
    local visible={}
    for _,record in ipairs(records) do
        local source=record.record or record
        if W.CanManageLootGroup(source.team,source.raid) then visible[#visible+1]=record end
    end
    return visible
end
local function RefreshProfileWindow(profile)
    if profile.guild~=W.guildKey or not W.CanViewLootProfile(profile.team,profile.raid,profile.member) then profile:Hide();return end
    local team=W.LootConfig(profile.team)
    profile.title:SetText(W.DisplayName(profile.member).." | +"..W.LootPoints(profile.team,profile.raid,profile.member))
    profile.context:SetText(team.name.." | "..W.LootRaidLabel(profile.raid))
    profile.add:SetShown(W.CanManageLootGroup(profile.team,profile.raid))
    profile.awards:Refresh(ProfileHistory(profile.raid,profile.member))
    profile.audit:Refresh(ProfileHistory(profile.raid,profile.member,true))
end
function U.RefreshProfile()
    if adjust and adjust:IsShown() and (adjust.guild~=W.guildKey or not W.CanManageLootGroup(adjust.team,adjust.raid)) then adjust:Hide() end
    local correction=U.reasonPopup
    if correction and correction:IsShown() then
        local source=correction.record.record
        if correction.guild~=W.guildKey or not W.CanManageLootGroup(source.team,source.raid) then correction:Hide() end
    end
    for _,profile in ipairs(profiles) do
        if profile:IsShown() then RefreshProfileWindow(profile) end
    end
end
local function Correction(record,action,member)
    if not W.CanManageLootGroup(record.record.team,record.record.raid) then return end
    if not U.reasonPopup then
        U.reasonPopup=Popup("WendigoGamingLootCorrection","Reason for correction",380,184)
        U.reasonPopup.reason=C.Input(U.reasonPopup,340,20,-62,200)
        C.Button(U.reasonPopup,"Save correction",160,200,-106,function()
            local f=U.reasonPopup;if f.guild~=W.guildKey then return end
            local ok,message=W.ChangeLootAward(f.record.id,f.action,f.member,f.reason:GetText())
            Feedback(f.notice,ok,message);if ok then f:Hide();U.RefreshProfile() end
        end,true)
        FooterNotice(U.reasonPopup,20,-140,340)
    end
    local f=U.reasonPopup;f.record=record;f.action=action;f.member=member;f.guild=W.guildKey;f.reason:SetText("");f.notice:SetText("");f:BringToFront();f:Show();f.reason:SetFocus()
end
function W.ShowLootProfile(team,raid,member)
    if W.CombatUIBlocked() or not W.CanViewLootProfile(team,raid,member) then return false end
    local profile
    for _,candidate in ipairs(profiles) do
        if not candidate:IsShown() then
            profile=profile or candidate
        elseif candidate.guild==W.guildKey and candidate.team==team and candidate.raid==raid and candidate.member==member then
            candidate:BringToFront();RefreshProfileWindow(candidate);return true
        end
    end
    if not profile then
        local slot=#profiles+1
        profile=Popup("WendigoGamingLootProfile"..(slot==1 and "" or slot),"",600,450)
        profiles[slot]=profile
        local function Raise() profile:BringToFront() end
        profile:SetScript("OnMouseDown",Raise);profile.dragBar:SetScript("OnMouseDown",Raise)
        profile:HookScript("OnShow",function() RefreshProfileWindow(profile) end)
        profile.context=Text(profile,"",20,-48,376);profile.context:SetWordWrap(true)
        profile.add=C.Button(profile,"Add allocation",170,414,-48,function() OpenAdjustment(profile.team,profile.raid,profile.member) end)
        profile.awards=ScrollList(profile,20,-90,560,150,38,function(row,record)
            if not row.label then
                row.label=Text(row,"",2,-4,330)
                row.remove=C.Button(row,"Remove",80,336,-2,function(self) Correction(self:GetParent().record,"remove") end)
                row.move=C.Button(row,"Move",80,420,-2,function(self)
                    local r=self:GetParent().record;local choices={}
                    for _,m in ipairs(W.LootMembers(r.record.team,r.record.raid)) do if m.member~=r.member then choices[#choices+1]={m.member,W.DisplayName(m.member)} end end
                    C.Pick(self,choices,nil,function(id) Correction(r,"move",id) end)
                end)
            end
            row.record=record;row.label:SetText(date("%d/%m/%y",record.date).." | "..(record.spec=="main" and "+1" or "OS +0").." | "..record.item)
            local source=record.record;local team=W.LootConfig(source.team)
            local editable=W.CanManageLootGroup(profile.team,profile.raid) and W.CanManageLootGroup(source.team,source.raid)
            row.remove:SetShown(editable);row.move:SetShown(editable)
            C.Tooltip(row,"Allocation",record.item.."\n"..(team and team.name or "Former team").." | "..W.LootRaidLabel(source.raid).."\nAllocated by "..W.DisplayName(record.actor));row:EnableMouse(true)
        end)
        Text(profile,"AUDIT HISTORY",20,-260,560,true);profile.audit=AuditList(profile,20,-288,560,120)
    end
    profile.team,profile.raid,profile.member,profile.guild=team,raid,member,W.guildKey
    profile.awards.offset=0;profile.audit.offset=0;profile.notice:SetText("")
    profile:Show();PlaceProfiles();return true
end
local function MemberClass(name)
    local info=W.roster[name]
    return info and info.class or ""
end

local function SetMemberName(label,name)
    local class=MemberClass(name)
    local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class:upper()]
    local hasColor=color~=nil
    if label.classColored~=hasColor then
        label.classColored=hasColor
        W.TrackFont(label)
    end
    label:SetText(W.DisplayName(name))
    if color then label:SetTextColor(color.r,color.g,color.b)
    else label:SetTextColor(unpack(W.ThemeTextColor(label,"bone"))) end
end

local roleLabels={}
for _,role in ipairs(W.LootRoles) do roleLabels[role[1]]=role[2] end
local swordCoords={20/64,39/64,22/64,41/64}
local roleCoords={
    tank={0,19/64,22/64,41/64},
    healer={20/64,39/64,1/64,20/64},
    melee=swordCoords,
    ranged=swordCoords,
}

local function RoleIcon(parent,label,size)
    local icon=parent:CreateTexture(nil,"ARTWORK")
    icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    icon:SetSize(size,size)
    icon:SetPoint("RIGHT",label,"LEFT",-5,0)
    return icon
end

local function SetMainRole(view,role)
    local coords=roleCoords[role]
    if coords then view.roleIcon:SetTexCoord(unpack(coords)) end
    view.roleIcon:SetShown(coords~=nil)
    view.role:SetText(roleLabels[role] or "")
end

local function DirectoryProfile(parent)
    local pane=CreateFrame("Frame",nil,parent)
    pane:SetPoint("TOPLEFT",380,-160);pane:SetSize(446,465)
    C.Divider(pane,0,0,1,465)
    pane.title=C.DirectoryLabel(pane,"",45,-8,319,"GameFontNormalLarge")
    pane.roleIcon=RoleIcon(pane,pane.title,20)
    pane.points=C.DirectoryLabel(pane,"",366,-8,76,"GameFontNormalLarge");pane.points:SetJustifyH("RIGHT")
    pane.role=Text(pane,"",45,-40,391)
    pane.context=Text(pane,"",20,-67,416)
    pane.mode="awards"
    pane.history=C.Button(pane,"Loot history",140,20,-106,function() pane.mode="awards";W.RefreshLootUI() end)
    pane.audit=C.Button(pane,"Adjustments",140,168,-106,function() pane.mode="audit";W.RefreshLootUI() end)
    pane.entries=ScrollList(pane,20,-146,426,260,48,function(row,r)
        if not row.name then
            row.name=C.DirectoryLabel(row,"",4,-6,332)
            row.meta=Text(row,"",4,-26,376)
            row.points=Text(row,"",340,-8,44)
            row:EnableMouse(true)
        end
        local source=r.record or r
        row.name:SetText(r.item)
        row.meta:SetText(date("%d %b %Y",r.date or r.updatedAt).."  /  "..W.DisplayName(r.actor).."  /  "..(source.reason~="" and source.reason or W.LootRaidLabel(source.raid)))
        row.points:SetText(r.action=="remove" and "Void" or r.action=="move" and "Move" or r.spec=="main" and "+1" or "+0")
        C.Tooltip(row,"Loot history",AuditText(source))
    end)
    pane.empty=Text(pane,"",40,-180,380)
    pane.add=C.Button(pane,"Add allocation",156,20,-426,function()
        if pane.guild==W.guildKey then OpenAdjustment(pane.team,pane.raid,pane.member,pane) end
    end,true)
    pane.expand=C.Button(pane,"Full profile",148,186,-426,function()
        if pane.guild==W.guildKey then W.ShowLootProfile(pane.team,pane.raid,pane.member) end
    end)
    C.Tooltip(pane.expand,"Full loot profile","View all records, move or remove eligible awards and see the complete audit history.")
    pane:HookScript("OnHide",function() if inlineAdjustment then inlineAdjustment:Hide() end end)
    function pane:Display(team,raid,member,role)
        if not W.CanViewLootProfile(team,raid,member) then member=nil end
        if inlineAdjustment and inlineAdjustment:IsShown() and (team~=self.team or raid~=self.raid or member~=self.member
            or self.guild~=W.guildKey or not W.LootLeader() or not W.CanManageLootGroup(team,raid)) then
            inlineAdjustment:Hide()
        end
        self:SetShown(type(member)=="string")
        if type(member)~="string" then self.member=false;return end
        if self.member~=member or self.team~=team or self.raid~=raid or self.guild~=W.guildKey then
            self.entries.offset=0;self.mode="awards"
        end
        self.team,self.raid,self.member,self.guild=team,raid,member,W.guildKey
        SetMemberName(self.title,member)
        self.points:SetText("+"..W.LootPoints(team,raid,member))
        SetMainRole(self,role)
        self.context:SetText(W.LootConfig(team).name.."  /  "..W.LootRaidLabel(raid))
        local audit=self.mode=="audit"
        C.SelectButton(self.history,not audit);C.SelectButton(self.audit,audit)
        local entries={}
        if audit then
            for _,r in ipairs(ProfileHistory(raid,member,true)) do
                if r.action~="award" or r.reason:match("^Manual:") then entries[#entries+1]=r end
            end
        else entries=ProfileHistory(raid,member) end
        self.entries:Refresh(entries)
        self.empty:SetText(#entries>0 and "" or audit and "No manual adjustments." or "No loot allocated for this raid.")
        local manages=W.CanManageLootGroup(team,raid)
        self.add:SetShown(manages)
        self.expand:ClearAllPoints();self.expand:SetPoint("TOPLEFT",manages and 186 or 20,-426)
    end
    return pane
end
 
 
local function DirectoryTeams()
    local admin=W.LootAdmin()
    local choices,selected,firstLed,first={}
    for _,team in ipairs(W.LootTeams(nil,true)) do
        local entry={team=team,groups={}}
        for _,raid in ipairs(W.LootRaidGroups(team)) do
            local id=raid[1]
            local leads=W.CanManageLootGroup(team.key,id)
            if leads or W.LootRosterEntry(team.key,id,W.player) then
                entry.groups[#entry.groups+1]=raid
                if leads then entry.firstLed=entry.firstLed or id end
                if id==raidID then entry.selected=id end
            end
        end
        if admin or #entry.groups>0 then
            choices[#choices+1]={team.key,team.name}
            if team.key==teamID then selected=entry end
            if entry.firstLed then firstLed=firstLed or entry end
            first=first or entry
        end
    end
    return choices,selected or firstLed or first,admin or firstLed~=nil
end
local function BuildWindow()
    window=CreateFrame("Frame","WendigoGamingLootWindow",UIParent,"BackdropTemplate");window:Hide();window:SetSize(850,700)
    C.Backdrop(window,0,0,0,1);W.CreateWindowArtwork(window,616,.2);window.shellChrome={}
    window.leaderPanel=CreateFrame("Frame",nil,window);window.leaderPanel:SetAllPoints()
    local content=window.leaderPanel
    local function SelectGroup(team,raid)
        if teamID==team and raidID==raid then return end
        if adjust then adjust:Hide() end
        if U.reasonPopup then U.reasonPopup:Hide() end
        teamID,raidID=team,raid
        window.list.offset=0;window.selectedMember=false
        if window.search:GetText()~="" then window.search:SetText("") end
        W.RefreshLootUI()
    end
    window.teamChoices={}
    window.selector=Choice(content,410,24,-66,function() return window.teamChoices end,function() return teamID end,function(id) SelectGroup(id,nil) end)
    window.view=Text(content,"",458,-72,360)
    window.raidTabs=RaidTabs(content,24,-110,802,function(id) SelectGroup(teamID,id) end)
    window.directory=DirectoryProfile(window)
    window.search=C.Input(content,334,24,-158,100)
    window.personalLabel=Text(content,"My loot",24,-163,334,true)
    C.Search(window.search,"Find a raider...")
    window.summary=Text(content,"",458,-89,364)
    window.list=ScrollList(content,24,-198,334,426,46,function(row,member)
        if not row.name then
             
            local foreground=CreateFrame("Frame",nil,row)
            foreground:SetAllPoints();foreground:EnableMouse(false)
            row.name=C.DirectoryLabel(foreground,"",29,-5,199);row.role=Text(foreground,"",29,-24,199)
            row.roleIcon=RoleIcon(foreground,row.name,16)
            row.points=Text(foreground,"",236,-14,36)
            row.details=C.Button(row,"",26,270,-10,function(self)
                local r=self:GetParent().record;W.ShowLootProfile(teamID,raidID,r.member)
            end)
            row.details:SetSize(26,26)
            C.ButtonIcon(row.details,"popout");C.Tooltip(row.details,"Pop out loot profile","Open a separate window to compare allocations and history with other players.")
            row:EnableMouse(true)
            row:SetScript("OnMouseUp",function(self)
                window.selectedMember=self.record.member;W.RefreshLootUI()
            end)
        end
        row.record=member
        SetMemberName(row.name,member.member)
        SetMainRole(row,member.role)
        row.points:SetText("+"..W.LootPoints(teamID,raidID,member.member))
        row.details:SetShown(W.CanManageLootGroup(teamID,raidID))
        C.DirectoryRow(row,window.selectedMember==member.member)
    end)
    window.selectedMember=false
    window.search:SetScript("OnTextChanged",function() window.list.offset=0;W.RefreshLootUI() end)
    window:SetScript("OnHide",function() window.search:ClearFocus() end)
    window.empty=Text(content,"",34,-250,304);window.empty:SetWordWrap(true)
    window.tracking=C.Button(content,"Enable loot tracking",216,24,-648,function()
        local session,roll=W.LootTrackingState()
        if session then
            W.ShowLootDrops()
            if roll and (roll.status=="rolling" or roll.status=="pending") then W.ShowLootRolls() end
            return
        end
        local contexts=W.LootTrackingContext();if contexts then W.ShowLootEnablePrompt(contexts) else Feedback(window.notice,false,"You must be Raid Leader and Master Looter inside an enabled raid.") end
    end)
    C.Tooltip(window.tracking,"Loot tracking","Enable tracking as Raid Leader and Master Looter. Open raid loot to add an item by ID or link, run rolls or review session history.")
    window.solo=C.Button(content,"Solo test",140,248,-648,function() local ok,message=W.BeginLootSimulation();Feedback(window.notice,ok,message or "Solo test started.") end)
    C.Tooltip(window.solo,"Solo loot simulator","Try sample drops, editable +1 totals and test rolls without a raid. Simulated awards stay local and never change guild records.")
    window.syncRoster=C.Button(content,"Sync roster",128,398,-648,function()
        Feedback(window.notice,W.SyncLootRoster(teamID,raidID))
    end)
    C.Tooltip(window.syncRoster,"Sync roster","Share this group's saved roster and request updates from online guild members. No assignments or +1 totals are changed by sending.")
    window.notice=Text(content,"",536,-654,290)
    window.notice:SetWordWrap(true)
    window.personal=CreateFrame("Frame",nil,window);window.personal:SetAllPoints()
    local personal=window.personal
    Text(personal,"My raid teams",24,-72,802,true)
    personal.summary=Text(personal,"",24,-104,802)
    personal.list=ScrollList(personal,24,-154,334,468,74,function(row,entry)
        if not row.name then
            row.shade=row:CreateTexture(nil,"BACKGROUND");row.shade:SetAllPoints()
            row.name=Text(row,"",8,-6,240);row.name:SetTextColor(unpack(T.bone));W.TrackFont(row.name,nil,"control")
            row.raid=Text(row,"",8,-24,276);row.points=Text(row,"",250,-6,44,true)
            row.history=C.Button(row,"Loot history",134,8,-43,function()
                local r=row.record;W.ShowLootProfile(r.team,r.raid,W.player)
            end)
            C.Tooltip(row.history,"Loot history","View your allocations and adjustments for this raid, across all teams and numbered groups.")
        end
        row:EnableMouse(true);row:SetScript("OnMouseUp",function(self)
            window.selectedTeam,window.selectedGroup=self.record.team,self.record.raid;W.RefreshLootUI()
        end)
        C.DirectoryRow(row,entry.team==window.selectedTeam and entry.raid==window.selectedGroup)
        row.record=entry;row.name:SetText(entry.teamName);row.raid:SetText(W.LootRaidLabel(entry.raid));row.points:SetText("+"..entry.points)
        local index=0;for i,value in ipairs(personal.list.rows) do if value==row then index=i;break end end
        W.TrackThemeWidget(row.shade,"row",{index=personal.list.offset+index})
    end,32)
    personal.list.header.labels={Text(personal.list.header,"RAID TEAM / RAID",16,-8,216),Text(personal.list.header,"+1",258,-8,40)}
    personal.empty=Text(personal,"You have not been added to an active raid team.",40,-194,288)
end
function W.OpenLootWindow()
    if not W.CanViewLoot() or W.CombatUIBlocked() then return false end
    if not window then BuildWindow() end
    W.AttachModuleWindow("loot",window);window:Show();W.RefreshLootUI();W.RequestLootSync();return true
end
function W.RefreshLootUI()
    if refreshing then return end;refreshing=true
    if window then
        if not W.CanViewLoot() then window:Hide()
        else
            local choices,entry,leader
            if W.LootLeader() then choices,entry,leader=DirectoryTeams() end
            window.leaderPanel:SetShown(leader==true);window.personal:SetShown(not leader)
            if not leader then
                teamID,raidID=nil,nil
                window.selectedMember=false;window.list:Refresh({})
                local entries=W.LootPlayerRaids();local teams,count={},0
                for _,entry in ipairs(entries) do if not teams[entry.team] then teams[entry.team]=true;count=count+1 end end
                window.personal.summary:SetText(count.." team"..(count==1 and "" or "s").." | "..#entries.." raid group"..(#entries==1 and "" or "s"))
                local selected=entries[1]
                for _,entry in ipairs(entries) do
                    if entry.team==window.selectedTeam and entry.raid==window.selectedGroup then selected=entry end
                end
                window.selectedTeam,window.selectedGroup=selected and selected.team,selected and selected.raid
                local own=selected and W.LootRosterEntry(selected.team,selected.raid,W.player)
                window.directory:Display(window.selectedTeam,window.selectedGroup,selected and W.player,own and own.role)
                window.personal.list:Refresh(entries);window.personal.empty:SetShown(#entries==0)
                window.tracking:Hide();window.solo:Hide();window.syncRoster:Hide()
            else
                local team=entry and entry.team;teamID=team and team.key
                raidID=entry and (entry.selected or entry.firstLed or entry.groups[1] and entry.groups[1][1])
                local manages=W.CanManageLootGroup(teamID,raidID)
                if not manages and not W.LootAdmin() then
                    for _,profile in ipairs(profiles) do
                        if profile.member~=W.player then profile:Hide() end
                    end
                end
                window.teamChoices=choices
                window.selector:Refresh();window.selector:SetShown(W.LootAdmin() or #choices>1)
                window.view:SetText((manages and "Raid Leader" or "Raider")..(team and " | "..team.name or ""))
                RefreshRaidTabs(window.raidTabs,entry and entry.groups or {},raidID)
                window.search:SetShown(manages);window.personalLabel:SetShown(not manages and raidID~=nil)
                if not manages then window.search:ClearFocus() end
                local members=manages and W.LootMembers(teamID,raidID) or {W.LootRosterEntry(teamID,raidID,W.player)}
                local query=manages and window.search:GetText():lower() or ""
                local filtered,selected={}
                for _,member in ipairs(members) do
                    if query=="" or (W.DisplayName(member.member).." "..MemberClass(member.member).." "..(roleLabels[member.role] or "")):lower():find(query,1,true) then
                        filtered[#filtered+1]=member
                        if member.member==window.selectedMember then selected=member end
                    end
                end
                selected=selected or filtered[1]
                window.selectedMember=selected and selected.member or false
                window.directory:Display(teamID,raidID,selected and selected.member,selected and selected.role)
                window.list:Refresh(filtered)
                window.empty:SetText(not team and "You have not been assigned to a loot team." or not raidID and "No raids are enabled for this team." or #members==0 and "No players have been added to this raid team." or #filtered==0 and "No matching raiders." or "")
                window.summary:SetText(manages and (#members.." players   ·   Main spec +1   /   Off spec +0") or "")
                window.tracking:SetShown(manages)
                window.syncRoster:SetShown(manages and raidID~=nil)
                window.solo:SetShown(manages or W.LootAdmin())
                local session=W.LootTrackingState();window.tracking:SetText(session and "Open raid loot" or "Enable loot tracking")
            end
        end
    end
    U.RefreshProfile();refreshing=false
end
local rosterRowHeight,rosterHeaderHeight=44,32
local function MakeRoster(page,width,y,height)
    local mainX,offX,removeX=width-414,width-274,width-134
    page.rosterGuild=false
    local function SameGuild()
        if page.rosterGuild and page.rosterGuild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen the roster.");return false end
        return true
    end
    page.counts=Text(page,"",24,y,width-48)
    page.search=C.Input(page,width-274,24,y-30,100)
    C.GuildMemberInput(page.search,W.LootRosterMember)
    C.Tooltip(page.search,"Find a guild member","Type a guild member's name and choose a suggestion. Members of any guild rank can join a raid team.")
    page.add=C.Button(page,"Add",80,width-228,y-30,function()
        if not SameGuild() then return end
        local ok,message=W.SaveLootMember(page.team,page.raid,C.GuildMemberValue(page.search),"ranged","ranged",false)
        Feedback(page.notice,ok,message);if ok then page.search:SetText("");C.HideMenu() end
    end)
    page.import=C.Button(page,"Import",110,width-138,y-30,function() if SameGuild() then W.ShowLootImport(page.team,page.raid) end end)
    C.Tooltip(page.import,"Import players","Paste a player list into the selected numbered raid group. Review matches and skipped names before importing.")
    page.roster=ScrollList(page,24,y-68,width-48,height,rosterRowHeight,function(row,record)
        row.record=record
        if not row.name then
            row.shade=row:CreateTexture(nil,"BACKGROUND");row.shade:SetAllPoints()
            row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetHeight(1);row.rule:SetColorTexture(.18,.18,.20,.6)
            row.name=Text(row,"",6,0,mainX-16);W.TrackFont(row.name,nil,"control")
            row.name:ClearAllPoints();row.name:SetPoint("LEFT",row,"LEFT",6,0)
            local function RoleChoice(off,x)
                return Choice(row,134,x,-8,function() return W.LootRoles end,function() return off and row.record.offrole or row.record.role end,function(id)
                    if not SameGuild() then return end
                    local r=row.record;local ok,message=W.SaveLootMember(r.team,r.raid,r.member,off and r.role or id,off and id or r.offrole,false);Feedback(page.notice,ok,message)
                end)
            end
            row.role=RoleChoice(false,mainX);row.offrole=RoleChoice(true,offX)
            row.remove=C.Button(row,"X",48,removeX,-8,function()
                if not SameGuild() then return end
                local r,guild=row.record,W.guildKey;Confirm("Remove from raid team?",W.DisplayName(r.member).." will be removed from this raid roster. Their loot history is retained.",function()
                    if guild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen the roster.");return end
                    local ok,message=W.SaveLootMember(r.team,r.raid,r.member,r.role,r.offrole,true);Feedback(page.notice,ok,message)
                end)
            end)
            C.Tooltip(row.role,"Main role","Role counts use the main role.");C.Tooltip(row.offrole,"Off role","Alternate role for this player.")
        end
        SetMemberName(row.name,record.member)
        local index=0;for i,value in ipairs(page.roster.rows) do if value==row then index=i;break end end
        W.TrackThemeWidget(row.shade,"row",{index=page.roster.offset+index,rule=row.rule})
        row.name:SetWidth(mainX-16)
        for _,column in ipairs({{row.role,mainX},{row.offrole,offX},{row.remove,removeX}}) do
            column[1]:ClearAllPoints();column[1]:SetPoint("TOPLEFT",column[2],-8)
        end
        row.role:Refresh();row.offrole:Refresh()
    end,rosterHeaderHeight)
    local header=page.roster.header;header.labels={}
     
    local function PositionLabels()
        for i,column in ipairs({{13,mainX-16},{mainX+7,134},{offX+7,134},{removeX+7,48}}) do
            local label=header.labels[i];label:ClearAllPoints();label:SetPoint("TOPLEFT",column[1],-9);label:SetWidth(column[2])
        end
    end
    for i,title in ipairs({"PLAYER","MAIN ROLE","OFF ROLE","REMOVE"}) do
        header.labels[i]=Text(header,title,0,0,1)
    end
    header.labels[4]:SetJustifyH("CENTER")
    PositionLabels()
    function page:LayoutRoster(newWidth,newHeight)
        width=newWidth;mainX,offX,removeX=width-414,width-274,width-134
        self.counts:SetWidth(width-48);self.search:SetWidth(width-274)
        self.add:ClearAllPoints();self.add:SetPoint("TOPLEFT",width-228,y-30)
        self.import:ClearAllPoints();self.import:SetPoint("TOPLEFT",width-138,y-30)
        self.roster:SetViewportSize(width-48,newHeight)
        PositionLabels()
    end
end
local function RefreshRoster(page,team,raid)
    local editable=team~=nil and raid~=nil and W.CanEditLootRoster(team.key,raid)
    local members=editable and W.LootMembers(team.key,raid) or {};local counts={tank=0,healer=0,ranged=0,melee=0}
    for _,r in ipairs(members) do counts[r.role]=counts[r.role]+1 end
    page.counts:SetText("Tanks "..counts.tank.." | Healers "..counts.healer.." | Ranged DPS "..counts.ranged.." | Melee DPS "..counts.melee)
    page.add:SetEnabled(editable);page.import:SetEnabled(editable);page.roster:Refresh(members)
end
local function FitRoster(page)
    local viewport=page.rosterViewport;local box=page.roster
    if not viewport then return end
    local height,scale,viewScale=viewport:GetHeight(),page:GetEffectiveScale(),viewport:GetEffectiveScale()
    if type(height)~="number" or height<=0 or type(scale)~="number" or scale<=0 or type(viewScale)~="number" then return end
     
    local viewHeight=math.floor(height*viewScale/scale)
    local top,controls,footer=page.rosterTop,76,26
    local chrome=rosterHeaderHeight+12
    local capacity=math.floor((viewHeight-controls-footer-chrome)/rosterRowHeight)
    local rows=math.max(2,math.min(#box.items,capacity))
    local available=math.max(viewHeight-top-footer,chrome+rows*rosterRowHeight)
    local bodyHeight=top+available+footer
    if page:GetHeight()~=bodyHeight then page:SetHeight(bodyHeight) end
    box:SetViewportHeight(available)
    page.notice:ClearAllPoints();page.notice:SetPoint("BOTTOMLEFT",page,"BOTTOMLEFT",24,8)
end
local function LayoutRosterPopup()
    local f=rosterPopup;if not f or f.lootLayout==true then return end
    f.lootLayout=true
    local width,height=f:GetWidth(),f:GetHeight()
    width=math.max(650,math.min(1400,width));height=math.max(420,math.min(1100,height))
    if width~=f:GetWidth() or height~=f:GetHeight() then f:SetSize(width,height) end
    f.title:SetWidth(width-70);f.close:ClearAllPoints();f.close:SetPoint("TOPRIGHT",-18,-12)
    f.context:SetWidth(width-48);f:LayoutRoster(width,height-220)
    f.range:ClearAllPoints();f.range:SetPoint("BOTTOMLEFT",24,44);f.range:SetWidth(width-190)
    f.finish:ClearAllPoints();f.finish:SetPoint("BOTTOMRIGHT",-24,32)
    f.notice:ClearAllPoints();f.notice:SetPoint("BOTTOMLEFT",24,10);f.notice:SetWidth(width-80)
    f.lootLayout=false
end
local function RestoreRosterSize()
    local saved=WendigoGamingDB and WendigoGamingDB.lootRosterSize
    local width,height=850,660
    if type(saved)=="table" and PositionNumber(saved.width,1400) and saved.width>=650 and PositionNumber(saved.height,1100) and saved.height>=420 then
        width,height=saved.width,saved.height
    end
    rosterPopup:SetSize(width,height);LayoutRosterPopup()
end
function W.ResetLootRosterSize()
    if WendigoGamingDB then WendigoGamingDB.lootRosterSize=nil end
    if rosterPopup then
        if rosterPopup.lootPopupResizing then rosterPopup:StopMovingOrSizing();rosterPopup.lootPopupResizing=false end
        rosterPopup:SetSize(850,660);LayoutRosterPopup();W.ApplyWindowPreferences()
    end
end
function W.RefreshLootRoster()
    if not rosterPopup or not rosterPopup:IsShown() then return end
    local team=W.LootConfig(rosterPopup.team)
    if rosterPopup.rosterGuild~=W.guildKey or not W.CanEditLootRoster(rosterPopup.team,rosterPopup.raid) then rosterPopup:Hide();return end
    rosterPopup.context:SetText(team.name.." | "..W.LootRaidLabel(rosterPopup.raid))
    RefreshRoster(rosterPopup,team,rosterPopup.raid)
end
function W.ShowLootRoster(teamID,raid)
    if W.CombatUIBlocked() or not W.CanEditLootRoster(teamID,raid) then return false end
    if not rosterPopup then
        rosterPopup=Popup("WendigoGamingLootRoster","Raid roster",850,660)
        rosterPopup:HookScript("OnHide",C.HideMenu)
        rosterPopup.context=Text(rosterPopup,"",24,-48,802)
        MakeRoster(rosterPopup,850,-78,440)
        rosterPopup.range=Text(rosterPopup,"",24,-602,660)
        rosterPopup.roster.onRefresh=function(box)
            local total=#box.items
            rosterPopup.range:SetText(total==0 and "No players in this raid group." or string.format("Showing %d–%d of %d players",box.offset+1,math.min(total,box.offset+box.visibleCount),total))
        end
        rosterPopup.finish=C.Button(rosterPopup,"Close",110,716,-598,function() rosterPopup:Hide() end)
        FooterNotice(rosterPopup,24,-634,802)
        rosterPopup:SetResizable(true)
        if type(rosterPopup.SetResizeBounds)=="function" then rosterPopup:SetResizeBounds(650,420,1400,1100)
        else rosterPopup:SetMinResize(650,420);rosterPopup:SetMaxResize(1400,1100) end
        rosterPopup.resizeGrip=CreateFrame("Button",nil,rosterPopup);local grip=rosterPopup.resizeGrip
        grip:SetSize(20,20);grip:SetPoint("BOTTOMRIGHT",-2,2);grip:SetHitRectInsets(-4,-2,-2,-4)
        grip.icon=grip:CreateTexture(nil,"ARTWORK");grip.icon:SetAllPoints();grip.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        W.ThemeColor(grip.icon,"SetVertexColor","crimson")
        local function StopResize()
            if not rosterPopup.lootPopupResizing then return end
            rosterPopup:StopMovingOrSizing();rosterPopup.lootPopupResizing=false;LayoutRosterPopup()
            if WendigoGamingDB then WendigoGamingDB.lootRosterSize={width=rosterPopup:GetWidth(),height=rosterPopup:GetHeight()} end
            rosterPopup.lootPopupMoved=true;SavePopupPosition(rosterPopup);W.ApplyWindowPreferences()
        end
        grip:SetScript("OnMouseDown",function(_,button)
            if button~="LeftButton" or W.settings.windowLocked or W.CombatUIBlocked() then return end
            rosterPopup.lootPopupResizing=true;rosterPopup:StartSizing("BOTTOMRIGHT");C.HideMenu()
        end)
        grip:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" then StopResize() end end)
        grip:HookScript("OnHide",StopResize);rosterPopup:HookScript("OnHide",StopResize)
        rosterPopup:HookScript("OnSizeChanged",function() C.HideMenu();LayoutRosterPopup() end)
        C.Tooltip(grip,"Resize roster",function() return W.settings.windowLocked and "Unlock window positions in Options to resize." or "Drag this corner to resize. The size is saved for your client after you release the mouse." end)
    end
    rosterPopup.team,rosterPopup.raid,rosterPopup.rosterGuild=teamID,raid,W.guildKey
    rosterPopup.search:SetText("");rosterPopup.notice:SetText("");rosterPopup.roster.offset=0
    RestoreRosterSize()
    rosterPopup:Show();W.RefreshLootRoster();return true
end
function W.BuildLootOptions(root,pages,pageWidth)
    local page=pages["loot:Teams"].body;page.width=pageWidth;page.owner=root
    page.rosterTop=404
    optionPages[#optionPages+1]=page
    page.teamTabs={};page.tabOffset=0
    page.name=C.Input(page,210,24,0,60)
    page.create=C.Button(page,"Create team",130,244,0,function()
        local ok,id=W.SaveLootTeam(nil,page.name:GetText(),"",0,true);if ok then page.team=id;page.configTeam=id;page.name:SetText("") end;Feedback(page.notice,ok,ok and "Team created." or id);W.RefreshLootOptions()
    end)
    page.rename=C.Button(page,"Rename",104,384,0,function() W.ShowLootTeamRename(page.configTeam) end)
    C.Tooltip(page.rename,"Rename team","Rename the selected team. Rosters and loot records keep their current totals.")
    page.delete=C.Button(page,"Delete",104,498,0,function()
        local team=W.LootConfig(page.configTeam);if not team or not team.enabled then return end
        local key,guild=team.key,W.guildKey
        Confirm("Delete team?","Delete "..team.name.."? It will be removed for everyone. Loot history is retained for auditing.",function()
            if guild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen Team options.");return end
            local ok,message=W.DeleteLootTeam(key);Feedback(page.notice,ok,ok and "Team deleted." or message)
        end)
    end)
    C.Tooltip(page.delete,"Delete team","Remove the team selected in the tabs below for everyone. You will be asked to confirm. Existing loot records are retained.")
    if pageWidth<730 then
        page.name:SetWidth(pageWidth-504)
        for _,pair in ipairs({{page.create,454},{page.rename,314},{page.delete,200}}) do
            pair[1]:ClearAllPoints();pair[1]:SetPoint("TOPLEFT",pageWidth-pair[2],0)
        end
    end
    page.previous=C.Button(page,"<",24,pageWidth-80,0,function() page.tabOffset=math.max(0,page.tabOffset-1);W.RefreshLootOptions() end)
    page.next=C.Button(page,">",24,pageWidth-50,0,function() page.tabOffset=page.tabOffset+1;W.RefreshLootOptions() end)
    for i=1,3 do page.teamTabs[i]=C.NavigationTab(page,"","",24+(i-1)*math.floor((pageWidth-48)/3),-42,math.floor((pageWidth-48)/3)-4,function(self) page.configTeam=self.teamID;page.team=self.teamID;page.raid=nil;W.RefreshLootOptions() end) end
    page.leaderLabel=Text(page,"Default Raid Leaders",24,-88,160)
    page.leader=LeadersButton(page,pageWidth-220,196,-82,function() return page.configTeam end)
    page.checks={};page.groupCounts={};page.groupLabels={}
    for i,raid in ipairs(W.LootRaids) do
        local check=CreateFrame("CheckButton",nil,page,"UICheckButtonTemplate");check:SetPoint("TOPLEFT",24+(i-1)*math.floor((pageWidth-48)/3),-120);check:SetSize(24,24)
        check.label=Text(check,raid[2].." ("..raid[3].."man)",28,-6,math.floor((pageWidth-48)/3)-28)
        check:SetScript("OnClick",function(self)
            local t=W.LootConfig(page.configTeam);if not t then return end
            local was=W.LootRaidEnabled(t,raid[1]);local mask=t.mask+(self:GetChecked() and not was and raid[4] or not self:GetChecked() and was and -raid[4] or 0)
            local ok,message=W.SaveLootTeam(t.key,t.name,t.leader,mask,true)
            if not ok then self:SetChecked(was) end
            Feedback(page.notice,ok,ok and "Enabled raids updated." or message)
        end)
        page.checks[i]=check
        local x=24+(i-1)*math.floor((pageWidth-48)/3)
        page.groupLabels[i]=Text(page,"Groups",x,-156,62)
        local count=Choice(page,math.floor((pageWidth-48)/3)-78,x+66,-150,function()
            local choices={};local team=W.LootConfig(page.configTeam)
            for n=1,40/raid[3] do
                if W.CanChangeLootGroups(team,raid[1],W.LootRaidEnabled(team,raid[1]),n) then
                    choices[#choices+1]={n,n==1 and "1 group" or n.." groups"}
                end
            end
            return choices
        end,function() return W.LootGroupCount(W.LootConfig(page.configTeam),raid[1]) end,function(value)
            local ok,message=W.SetLootGroupCount(page.configTeam,raid[1],value);Feedback(page.notice,ok,ok and "Raid groups updated." or message)
        end)
        C.Tooltip(count,"Number of "..raid[2].." groups","Each numbered group has its own roster. +1 totals follow each player across all teams and groups for this raid. Reducing this number hides extra groups and retains their saved data. Maximum: "..40/raid[3]..".")
        page.groupCounts[i]=count
    end
    page.selector=Choice(page,pageWidth-48,24,-204,function() return TeamChoices(W.LootAdmin(),true) end,function() return page.team end,function(id) page.team=id;page.raid=nil;W.RefreshLootOptions() end)
    page.raids=RaidTabs(page,24,-248,pageWidth-48,function(id) page.raid=id;W.RefreshLootOptions() end)
    page.noRaids=Text(page,"",24,-248,pageWidth-48)
    page.groupLeaderLabel=Text(page,"Group Raid Leaders",24,-300,154)
    page.groupLeader=LeadersButton(page,pageWidth-204,180,-292,function() return page.team end,function() return page.raid end,true)
    MakeRoster(page,pageWidth,-336,206)
    page.counts:SetWidth(pageWidth-220)
    page.openRoster=C.Button(page,"Open roster",150,pageWidth-178,-328,function() W.ShowLootRoster(page.team,page.raid) end)
    C.Tooltip(page.openRoster,"Open raid roster","Manage this raid group's roster in a separate draggable window. Its position is saved across reloads.")
    page.rosterViewport=pages["loot:Teams"].scroll or false;page.roster.wheelParent=page.rosterViewport
    if page.rosterViewport then W.TrackThemeWidget(page.rosterViewport,"rosterClip",{roster=page.roster}) end
    if page.rosterViewport then page.rosterViewport:HookScript("OnSizeChanged",function() FitRoster(page) end) end
    page:HookScript("OnShow",function() FitRoster(page) end)
    page.notice=Text(page,"",24,-620,pageWidth-48)
    local leaders=pages["loot:Raid Leaders"].body;leaders.owner=root;leaders.kind="leaders";optionPages[#optionPages+1]=leaders
    Text(leaders,"Additional Raid Leaders",24,0,pageWidth-48,true)
    leaders.search=C.Input(leaders,pageWidth-184,24,-42,100)
    C.GuildMemberInput(leaders.search,W.LootEligibleMember)
    C.Button(leaders,"Add",110,pageWidth-138,-42,function()
        local ok,message=W.SetLootLeader(C.GuildMemberValue(leaders.search),true);Feedback(leaders.notice,ok,message)
        if ok then leaders.search:SetText("");C.HideMenu() end
    end)
    leaders.list=ScrollList(leaders,24,-90,pageWidth-48,270,36,function(row,name)
        if not row.label then row.label=Text(row,"",2,-7,pageWidth-180);row.remove=C.Button(row,"Remove",96,pageWidth-178,-2,function()
            local name=row.member;Confirm("Remove Raid Leader?",W.DisplayName(name).." will lose this additional Raid Leader grant. Team assignments are managed separately.",function() Feedback(leaders.notice,W.SetLootLeader(name,false)) end)
        end) end
        row.member=name;row.label:SetText(W.DisplayName(name))
    end)
    leaders.notice=Text(leaders,"",24,-384,pageWidth-48)
    C.Tooltip(leaders.search,"Raid Leader access","Assign leaders under Teams. Default Raid Leaders manage the team and its inherited groups. Group Raid Leaders manage only their assigned groups. Warchief and Chieftain always have access.")
    local audit=pages["loot:Audit"].body;audit.kind="audit";audit.owner=root;optionPages[#optionPages+1]=audit
    audit.selector=Choice(audit,pageWidth-48,24,0,function() return TeamChoices(W.LootAdmin(),true) end,function() return audit.team end,function(id) audit.team=id;W.RefreshLootOptions() end)
    audit.manualOnly=W.LootAdmin()
    audit.filter=CreateFrame("CheckButton",nil,audit,"UICheckButtonTemplate");audit.filter:SetSize(24,24);audit.filter:SetPoint("TOPLEFT",24,-38)
    Text(audit.filter,"Manual adjustments only",28,-6,pageWidth-96)
    audit.filter:SetScript("OnClick",function(self) audit.manualOnly=self:GetChecked()==true;W.RefreshLootOptions() end)
    audit.list=AuditList(audit,24,-80,pageWidth-48,414)
    local windows=pages["loot:Windows"].body
    Text(windows,"Popup positions",24,0,pageWidth-48,true)
    local notice=Text(windows,"",24,-100,pageWidth-48)
    C.Tooltip(C.Button(windows,"Reset popup positions",230,24,-48,function()
        W.ResetLootPopupPositions();Feedback(notice,true,"Loot popup positions reset.")
    end),"Reset Loot popup positions","Return every Loot popup to its default position. Saved positions are personal and are never shared with the guild.")
    C.Tooltip(C.Button(windows,"Reset roster size",230,274,-48,function()
        W.ResetLootRosterSize();Feedback(notice,true,"Roster size reset.")
    end),"Reset roster size","Restore the roster popup's default size. Its saved position is preserved.")
    W.RefreshLootOptions()
end
function W.RefreshLootOptions()
    if refreshingOptions then return end;refreshingOptions=true
    if renamePopup and renamePopup:IsShown() and (renamePopup.guild~=W.guildKey or not W.CanConfigureLootTeam(renamePopup.team)) then renamePopup:Hide() end
    local seen={}
    for _,page in ipairs(optionPages) do
        if not seen[page.owner] then seen[page.owner]=true;if type(page.owner.RefreshLootAccess)=="function" then page.owner.RefreshLootAccess() end end
        if page.kind=="leaders" then
            local list,seen={},{};for _,r in ipairs(W.LootConfigList()) do if r.kind=="leader" and not seen[r.key] then seen[r.key]=true;if W.LootExplicitLeader(r.key) then list[#list+1]=r.key end end end
            table.sort(list);page.list:Refresh(list)
        elseif page.kind=="audit" then
            local team=ResolveTeam(page.team,W.LootAdmin(),true);page.team=team and team.key;page.selector:Refresh();page.filter:SetChecked(page.manualOnly)
            local list={};for _,r in ipairs(team and W.LootAudit(team.key) or {}) do
                if W.CanManageLootGroup(team.key,r.raid) and (not page.manualOnly or r.action~="award" or r.reason:match("^Manual:")) then list[#list+1]=r end
            end;page.list:Refresh(list)
        else
            local admin=W.LootAdmin();local team=ResolveTeam(page.team,admin,true)
            local raidID=ResolveRosterRaid(team,page.raid)
            if page.team and (not team or page.team~=team.key or page.raid~=raidID) then
                if page:IsVisible() then C.HideMenu() end
                page.search:ClearFocus();page.search:SetText("");page.notice:SetText("")
            end
            page.team=team and team.key;page.raid=raidID
            local configured=team
            if admin then configured=ResolveTeam(page.configTeam,true) end
            page.configTeam=configured and configured.key
            local configure=admin or W.CanConfigureLootTeam(page.configTeam)
            local function Position(control,y,x) control:ClearAllPoints();control:SetPoint("TOPLEFT",x or 24,y) end
            local journal=W.IsBlizzlikeTheme()
            local tabY=admin and (journal and -232 or -248) or configure and -124 or -44
            local countsY=tabY-(admin and 88 or 44)
            page.rosterTop=68-countsY
            Position(page.selector,admin and tabY+44 or 0)
            page.selector:SetShown(admin or team~=nil)
            page.selector:SetWidth(page.width-(not admin and configure and 162 or 48))
            Position(page.counts,countsY);Position(page.search,countsY-30)
            local rightInset=journal and 24 or 28
            Position(page.openRoster,countsY+8,page.width-rightInset-150)
            page.openRoster:SetEnabled(raidID~=nil)
            Position(page.add,countsY-30,page.width-rightInset-200);Position(page.import,countsY-30,page.width-rightInset-110)
            page.search:SetWidth(page.width-(journal and 258 or 274))
            Position(page.roster,-page.rosterTop);Position(page.notice,-page.rosterTop-216)
            page.raids.y=tabY
            Position(page.noRaids,not admin and not team and -8 or tabY-8);page.noRaids:SetShown(not raidID)
            page.noRaids:SetText(not team and (admin and "No teams available." or "You have no team or raid group assignments.") or team.mask==0 and "Select a raid above to start building the roster." or "No raid groups assigned to you.")
            for _,control in ipairs({page.counts,page.openRoster,page.search,page.add,page.import,page.roster}) do control:SetShown(raidID~=nil) end
            for _,control in ipairs({page.name,page.create,page.delete,page.leaderLabel,page.leader,page.previous,page.next}) do control:SetShown(admin) end
            Position(page.rename,0,admin and (page.width<730 and page.width-314 or 384) or page.width-128)
            page.rename:SetShown(configure);page.rename:SetEnabled(configure and configured~=nil);page.delete:SetEnabled(admin and configured~=nil)
            page.groupLeaderLabel:SetShown(admin);page.groupLeader:SetShown(admin);page.groupLeader:SetEnabled(raidID~=nil);page.groupLeader:Refresh()
            Position(page.groupLeaderLabel,tabY-50)
            Position(page.groupLeader,tabY-44,journal and 196 or 180)
            page.groupLeader:SetWidth(page.width-(journal and 220 or 204))
            page.groupLeader.label:SetWidth(page.groupLeader:GetWidth()-34)
            if admin then
                Position(page.next,0,page.width-(journal and 48 or 50))
                Position(page.previous,0,page.width-(journal and 78 or 80))
            end
            for i,count in ipairs(page.groupCounts) do
                local raid,check,label=W.LootRaids[i],page.checks[i],page.groupLabels[i]
                local step=math.floor((page.width-48)/3)
                local x,y=24+(i-1)*step,admin and -120 or -42
                if journal then
                    x=24+math.floor((i-1)*(page.width-36)/3)
                    count:SetWidth(24+math.floor(i*(page.width-36)/3)-x-78)
                else count:SetWidth(step-78) end
                count.label:SetWidth(count:GetWidth()-34)
                Position(check,y,x);Position(label,y-36,x);Position(count,y-30,x+66)
                local enabled=W.LootRaidEnabled(configured,raid[1])
                check:SetShown(configure);check:SetChecked(enabled)
                check:SetEnabled(configure and W.CanChangeLootGroups(configured,raid[1],not enabled,W.LootGroupCount(configured,raid[1])))
                count:SetShown(configure);label:SetShown(configure);count:Refresh()
                count:SetEnabled(configure and W.LootRaidEnabled(configured,raid[1]) and raid[3]<40)
            end
            local teams=admin and W.LootTeams(nil,true) or {};page.tabOffset=math.min(page.tabOffset,math.max(0,#teams-3))
            for i,tab in ipairs(page.teamTabs) do local t=teams[page.tabOffset+i];tab:SetShown(admin and t~=nil);if t then tab.teamID=t.key;tab:SetText(t.name);C.SelectButton(tab,t.key==page.configTeam) end end
            local groups={}
            for _,raid in ipairs(W.LootRaidGroups(team)) do
                if W.CanEditLootRoster(team.key,raid[1]) then groups[#groups+1]=raid end
            end
            page.leader:Refresh();page.selector:Refresh();RefreshRaidTabs(page.raids,groups,raidID)
            RefreshRoster(page,team,raidID);FitRoster(page)
        end
    end
    refreshingOptions=false
    W.RefreshLootImport()
    W.RefreshLootRoster()
end
function W.ShowLootEnablePrompt(contexts)
    if W.CombatUIBlocked() then return end
    if not enablePopup then
        enablePopup=Popup("WendigoGamingLootEnable","Enable loot tracking?",380,184)
        enablePopup.choices={};enablePopup.selected=1
        Text(enablePopup,"Choose the team and raid to track.",16,-46,348):SetWordWrap(true)
        enablePopup.choice=Choice(enablePopup,348,16,-78,function() return enablePopup.choices end,function() return enablePopup.selected end,function(id) enablePopup.selected=id end)
        C.Button(enablePopup,"Not now",112,16,-122,function() enablePopup:Hide() end)
        C.Button(enablePopup,"Enable",112,252,-122,function()
            local context=enablePopup.contexts[enablePopup.selected]
            if context then local ok,message=W.EnableLootTracking(context.team.key,context.raid[1]);Feedback(enablePopup.notice,ok,message);if ok then enablePopup:Hide();W.CaptureLootDrops() end end
        end,true)
    end
    enablePopup.contexts=contexts;enablePopup.choices={};enablePopup.selected=1
    for i,c in ipairs(contexts) do enablePopup.choices[#enablePopup.choices+1]={i,c.team.name.." | "..c.raid[2]} end
    enablePopup.choice:Refresh();enablePopup:Show()
end
 
 
function W.ResumeLootWindows()
    local session,roll=W.LootTrackingState()
    if not session or W.CombatUIBlocked() or not W.LootTrackingValid() then return end
    local busy=roll and (roll.status=="rolling" or roll.status=="pending")
    local showDrops=session.firstNew~=nil
    if session.resumeDrops then
        session.resumeDrops=nil
        if busy then showDrops=true end
        for i=(session.finishedThrough or 0)+1,#session.order do
            if session.order[i].status=="ready" then showDrops=true;break end
        end
    end
    if showDrops then W.ShowLootDrops() end
    if busy and roll.resumeRoll then W.ShowLootRolls() end
end

local function LootItemMenu(button,drop)
    local function Allocate(name,spec)
        local function Give()
            local ok,message=W.AllocateLootItem(drop,name,spec)
            if drop.status=="pending" then dropsPopup.notice:SetText("")
            else Feedback(dropsPopup.notice,ok,message) end
        end
        local session=W.LootTrackingState()
        if not session then return end
        if session.simulation or drop.manual then Give();return end
        Confirm("Allocate item?",drop.link.." to "..W.DisplayName(name).." ("..
            (spec=="main" and "Main spec +1" or "Off spec +0")..")? This will use Master Loot.",Give)
    end
    C.Pick(button,{{"remove","Remove item"},{"disenchant","Disenchant"},{"allocate","Allocate to"}},nil,function(action)
        if action~="allocate" then
            Feedback(dropsPopup.notice,W.DismissLootItem(drop,action))
            return
        end
        local choices={}
        for _,name in ipairs(W.LootRecipients()) do choices[#choices+1]={name,W.DisplayName(name)} end
        if #choices==0 then Feedback(dropsPopup.notice,false,"No team members are in this raid.");return end
        C.Pick(button,choices,nil,function(name)
            C.Pick(button,{{"main","Main spec (+1)"},{"off","Off spec (+0)"}},nil,function(spec) Allocate(name,spec) end)
        end)
    end)
end
local function InLootHistory(drop)
    return drop.awardID~=nil or drop.status=="disenchanted"
end
function W.ShowLootDrops()
    local session=W.LootTrackingState()
    if not session or W.CombatUIBlocked() then return end
    if not dropsPopup then
        dropsPopup=Popup("WendigoGamingLootDrops","Raid loot",480,308)
        W.TrackCombatFrame(dropsPopup,false)
        dropsPopup:HookScript("OnHide",function()
            dropsPopup.item:ClearFocus();C.HideMenu()
            local active=W.LootTrackingState()
            if active and W.CombatUIBlocked() then active.resumeDrops=true end
        end)
        dropsPopup.item=C.Input(dropsPopup,328,16,-46,400)
        local hint=Text(dropsPopup.item,"Item ID or Shift-click an item",8,-6,304)
        dropsPopup.item:HookScript("OnTextChanged",function(self) hint:SetShown(self:GetText()=="") end)
        C.Tooltip(dropsPopup.item,"Add an item","Enter an item ID, paste a link or Shift-click an item. Manually added items require a trade.")
        local function Add()
            local ok,message=W.AddLootItem(dropsPopup.item:GetText())
            if ok then dropsPopup.item:SetText("");dropsPopup.item:ClearFocus() end
            Feedback(dropsPopup.notice,ok,message)
        end
        dropsPopup.item:SetScript("OnEnterPressed",Add)
        dropsPopup.add=C.Button(dropsPopup,"Add item",110,354,-44,Add)
        dropsPopup.history=C.Button(dropsPopup,"History",104,16,-262,function()
            dropsPopup.past=not dropsPopup.past
            dropsPopup.list.offset=0;dropsPopup.notice:SetText("");C.HideMenu();W.RefreshLootTrackingUI()
        end)
        C.Tooltip(dropsPopup.history,"Session history","Review awarded and disenchanted items or reroll a delivered item.")
        dropsPopup.list=ScrollList(dropsPopup,16,-84,448,166,50,function(row,drop)
            if not row.item then
                row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("TOPLEFT",2,-7);row.icon:SetSize(28,28)
                row.item=Text(row,"",36,-4,160);row.status=Text(row,"",36,-25,160)
                row.main=C.Button(row,"Main spec",86,202,-7,function() Feedback(dropsPopup.notice,W.StartLootRoll(row.drop.id,"main")) end)
                row.off=C.Button(row,"Off spec",78,294,-7,function() Feedback(dropsPopup.notice,W.StartLootRoll(row.drop.id,"off")) end)
                row.options=C.Button(row,"",30,378,-7,function(self) LootItemMenu(self,row.drop) end)
                C.ButtonIcon(row.options,"options");C.Tooltip(row.options,"Item options","Remove, mark as disenchanted or allocate directly to a raider.")
                row.reroll=C.Button(row,"Reroll",86,322,-2,function()
                    local id=row.drop.id;local active=W.LootTrackingState()
                    if active and active.simulation then Feedback(dropsPopup.notice,W.RerollLootDrop(id))
                    else Confirm("Reroll delivered item?","The old +1 stays until you confirm a trade to the new winner. The addon cannot retrieve an item already delivered.",function() Feedback(dropsPopup.notice,W.RerollLootDrop(id)) end) end
                end)
                row:EnableMouse(true);row:SetScript("OnEnter",function(self) if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink(self.drop.link);GameTooltip:Show() end end)
                row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            end
            if row.drop and row.drop~=drop then C.HideMenu() end
            local open=not InLootHistory(drop)
            row.drop=drop;row.icon:SetTexture(drop.icon);row.item:SetWidth(open and 160 or 278);row.item:SetText(drop.link)
            row.status:SetWidth(open and 160 or 278)
            row.status:SetText(drop.status=="ready" and (drop.manual and "Trade" or "Master Loot") or drop.status..(drop.winner and " | "..W.DisplayName(drop.winner) or ""))
            row.main:SetShown(open);row.off:SetShown(open);row.options:SetShown(open);row.reroll:SetShown(drop.awardID~=nil)
            local _,active=W.LootTrackingState();local busy=active and (active.status=="rolling" or active.status=="pending")
            row.options:SetEnabled(not busy or active.drop~=drop)
            row.main:SetEnabled(not busy);row.off:SetEnabled(not busy);row.reroll:SetEnabled(not busy)
        end)
        dropsPopup.empty=Text(dropsPopup.list,"",16,-74,414);dropsPopup.empty:SetJustifyH("CENTER")
        C.Button(dropsPopup,"Finish",110,354,-262,function()
            local active,r=W.LootTrackingState()
            if r and (r.status=="rolling" or r.status=="pending") then
                Feedback(dropsPopup.notice,false,"Finish or cancel the current roll first.")
                return
            end
            if active then active.finishedThrough=#active.order end
            if rollPopup then rollPopup:Hide() end
            dropsPopup:Hide()
        end,true)
        FooterNotice(dropsPopup,130,-264,216)
    end
    HookAllocationLinks()
    if dropsPopup.session~=session then
        dropsPopup.session=session;dropsPopup.past=false;dropsPopup.item:SetText("");dropsPopup.notice:SetText("");dropsPopup.list.offset=0
    end
    if session.firstNew then
        dropsPopup.past=false;dropsPopup.list.offset=0
        for i=1,session.firstNew-1 do
            local drop=session.order[i]
            if not InLootHistory(drop) and drop.status~="removed" then
                dropsPopup.list.offset=dropsPopup.list.offset+1
            end
        end
        dropsPopup.notice:SetText("")
    end
    session.firstNew,session.resumeDrops=nil,nil
    dropsPopup:Show();W.RefreshLootTrackingUI()
end
function W.ShowLootRolls()
    local _,roll=W.LootTrackingState()
    if not roll then return end
    if W.CombatUIBlocked() then roll.resumeRoll=true;return end
    roll.resumeRoll=nil
    if not rollPopup then
        rollPopup=Popup("WendigoGamingLootRolls","Loot rolls",420,340)
        W.TrackCombatFrame(rollPopup,false)
        rollPopup:HookScript("OnHide",function()
            local _,current=W.LootTrackingState()
            if current and W.CombatUIBlocked() then current.resumeRoll=true end
        end)
        rollPopup.item=Text(rollPopup,"",16,-44,388);rollPopup.status=Text(rollPopup,"",16,-68,388)
        rollPopup.list=ScrollList(rollPopup,16,-100,388,160,26,function(row,entry)
            if not row.label then row.label=Text(row,"",2,-3,336) end
            row.label:SetText(W.DisplayName(entry.name).." | +"..entry.points.." | "..entry.roll)
        end)
        rollPopup.award=C.Button(rollPopup,"Award item",136,16,-300,function() Feedback(rollPopup.notice,W.TryAwardLoot()) end)
        rollPopup.trade=C.Button(rollPopup,"Confirm trade",136,16,-300,function()
            local active,current=W.LootTrackingState()
            if not current or current.status~="pending" then return end
            if active and active.simulation then Feedback(rollPopup.notice,W.ConfirmLootTrade())
            else Confirm("Confirm completed trade?","Has "..W.DisplayName(current.winner).." received "..current.drop.link.." ("..
                (current.spec=="main" and "Main spec +1" or "Off spec +0")..")?",function()
                    local _,pending=W.LootTrackingState()
                    if pending==current then Feedback(rollPopup.notice,W.ConfirmLootTrade()) end
                end) end
        end)
        rollPopup.cancel=C.Button(rollPopup,"Cancel roll",110,294,-300,W.CancelLootRoll)
        FooterNotice(rollPopup,16,-268,388)
    end
    rollPopup:Show();W.RefreshLootTrackingUI()
end
function W.ShowLootTestControls()
    local session=W.LootTrackingState()
    if not session or not session.simulation or W.CombatUIBlocked() then return end
    if not testPopup then
        testPopup=Popup("WendigoGamingLootSimulator","LOOT SIMULATOR | LOCAL ONLY",480,500)
        W.TrackCombatFrame(testPopup,false)
        Text(testPopup,"Test only. Choose a sample item to start a 15-second roll.",16,-46,448):SetWordWrap(true)
        Text(testPopup,"PLAYER",16,-82,190);Text(testPopup,"+1",220,-82,56);Text(testPopup,"ROLL",292,-82,56)
        testPopup.rows={}
        for i=1,5 do
            local row=CreateFrame("Frame",nil,testPopup);row:SetPoint("TOPLEFT",16,-104-(i-1)*32);row:SetSize(448,30)
            row.name=Text(row,"",0,-6,190);row.points=C.Input(row,56,204,0,3);row.result=C.Input(row,56,276,0,3);row.result:SetText("50")
            local function SavePoints(self)
                local ok,message=W.SetLootTestPoints(row.member,tonumber(self:GetText()));Feedback(testPopup.notice,ok,message)
                local active=W.LootTrackingState();if active and active.simulation then self:SetText(tostring(active.points[row.member] or 0)) end
                return ok
            end
            row.points:SetScript("OnEnterPressed",function(self) if SavePoints(self) then self:ClearFocus() end end)
            row.points:SetScript("OnEditFocusLost",SavePoints)
            row.submit=C.Button(row,"Roll",100,346,0,function()
                Feedback(testPopup.notice,W.SubmitLootTestRoll(row.member,tonumber(row.result:GetText())))
            end)
            C.Tooltip(row.points,"Starting +1s","Edit between rounds. Press Enter or click away to apply. These totals exist only in this test.")
            C.Tooltip(row.submit,"Submit test roll","Submit this player's first 1-100 roll for the active round.")
            testPopup.rows[i]=row
        end
        local function Action(label,x,y,fn) return C.Button(testPopup,label,144,x,y,function() local ok,message=fn();Feedback(testPopup.notice,ok,message or "Test updated.") end) end
        testPopup.random=Action("Random rolls",16,-274,function() return W.GenerateLootTestRolls("random") end)
        testPopup.tie=Action("Force tie",168,-274,function() return W.GenerateLootTestRolls("tie") end)
        testPopup.priority=Action("Test +1 priority",320,-274,function() return W.GenerateLootTestRolls("priority") end)
        testPopup.clear=Action("Clear test rolls",16,-308,W.ClearLootTestRolls)
        testPopup.finish=Action("Finish round now",168,-308,W.FinishLootTestRoll)
        C.Tooltip(C.Button(testPopup,"Open sample loot",144,320,-308,W.ShowLootDrops),"Open sample loot","Choose Main spec or Off spec on a sample item to start. Wait 15 seconds or use Finish round now.")
        Text(testPopup,"SIMULATED RAID MESSAGES",16,-346,448)
        testPopup.log=ScrollList(testPopup,16,-366,448,52,20,function(row,message)
            if not row.label then row.label=Text(row,"",2,-2,396) end
            row.label:SetText(message.channel..": "..message.text);row:EnableMouse(true);C.Tooltip(row,"Simulated message",message.text)
        end)
        Action("Reset demo",16,-432,W.BeginLootSimulation)
        C.Button(testPopup,"End test",144,320,-432,W.EndLootSimulation)
        FooterNotice(testPopup,16,-466,448)
        testPopup:SetScript("OnHide",W.EndLootSimulation)
    end
    PlacePopup(testPopup,"test",-250)
    testPopup:Show();W.RefreshLootTrackingUI()
end
function W.RefreshLootTrackingUI()
    local session,roll=W.LootTrackingState()
    local testing=session and session.simulation==true
    if window and window.tracking then window.tracking:SetText(session and "Open raid loot" or "Enable loot tracking") end
    for _,entry in ipairs({{dropsPopup,"Raid loot"},{rollPopup,"Loot rolls"}}) do
        local popup=entry[1]
        if popup then
            popup.title:SetText(testing and "TEST | "..entry[2] or entry[2])
            PlacePopup(popup,testing and "test" or "live",testing and 250 or popup==dropsPopup and -230 or 230)
        end
    end
    if testPopup then
        if not testing then testPopup:Hide()
        else
            PlacePopup(testPopup,"test",-250)
            for i,row in ipairs(testPopup.rows) do
                local member=session.members[i];row:SetShown(member~=nil)
                if member then
                    row.member=member.member;row.name:SetText(W.DisplayName(member.member))
                    if not row.points:HasFocus() then row.points:SetText(tostring(session.points[member.member])) end
                    local busy=roll and (roll.status=="rolling" or roll.status=="pending")
                    row.points:SetEnabled(not busy)
                    row.submit:SetEnabled(roll~=nil and roll.status=="rolling" and roll.eligible[member.member]~=nil and not roll.rolls[member.member])
                    if roll and roll.rolls[member.member] and not row.result:HasFocus() then row.result:SetText(tostring(roll.rolls[member.member])) end
                end
            end
            local list={};for i=#session.messages,1,-1 do list[#list+1]=session.messages[i] end;testPopup.log:Refresh(list)
        end
    end
    if not session then if dropsPopup then dropsPopup:Hide() end;if rollPopup then rollPopup:Hide() end;return end
    if dropsPopup then
        local items={}
        for _,drop in ipairs(session.order) do
            if drop.status~="removed" and InLootHistory(drop)==dropsPopup.past then items[#items+1]=drop end
        end
        dropsPopup.history:SetText(dropsPopup.past and "Active" or "History")
        dropsPopup.empty:SetText(dropsPopup.past and "No completed items this session." or "No items waiting for allocation.")
        dropsPopup.empty:SetShown(#items==0)
        dropsPopup.list:Refresh(items)
    end
    if rollPopup and (not roll or roll.direct and roll.status~="pending") then rollPopup:Hide() end
    if rollPopup and roll then
        rollPopup.trade:SetText(testing and "Simulate trade" or "Confirm trade")
        rollPopup.item:SetText(roll.drop.link)
        rollPopup.status:SetText(roll.status=="rolling" and math.max(0,math.ceil(roll.ends-GetTime())).." seconds | First /roll 1-100 per player" or roll.winner and "Winner: "..W.DisplayName(roll.winner).." | "..roll.status or roll.status)
        local list={};for name,value in pairs(roll.rolls) do list[#list+1]={name=name,roll=value,points=roll.eligible[name]} end
        table.sort(list,function(a,b) if a.points~=b.points then return a.points<b.points end;if a.roll~=b.roll then return a.roll>b.roll end;return a.name<b.name end)
        local trade=roll.drop.awardID~=nil or roll.drop.manual==true
        rollPopup.list:Refresh(list);rollPopup.list:SetShown(not roll.direct)
        rollPopup.award:SetShown(roll.status=="pending" and not trade)
        rollPopup.award:SetEnabled(not roll.attempted)
        rollPopup.trade:SetShown(roll.status=="pending" and trade)
        rollPopup.cancel:SetShown(roll.status=="rolling" or roll.status=="pending")
        rollPopup.cancel:SetText(roll.direct and "Cancel" or "Cancel roll")
        if roll.direct then
            rollPopup.title:SetText("Direct allocation")
            rollPopup.status:SetText(W.DisplayName(roll.winner)..(roll.spec=="main" and "  |  Main spec +1" or "  |  Off spec +0"))
        end
        if rollPopup.compact~=roll.direct then
            rollPopup.compact=roll.direct
            rollPopup:SetHeight(roll.direct and 174 or 340)
            FooterNotice(rollPopup,16,roll.direct and -94 or -268,388)
            for button,x in pairs({[rollPopup.award]=16,[rollPopup.trade]=16,[rollPopup.cancel]=294}) do
                button:ClearAllPoints();button:SetPoint("TOPLEFT",x,roll.direct and -132 or -300)
            end
        end
        rollPopup.notice:SetText(roll.error or "")
    end
end
