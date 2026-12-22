local _,W=...
local C,T=W.UIComponents,W.Theme
local U={};W.LootUI=U
local groupTop=C.bannerContentTop
U.gridTop=groupTop+33
local toolsTop,rosterTop=groupTop+31,groupTop+62
local rosterHeight=416
local footerTop=rosterTop+rosterHeight+18
U.toolsTop,U.rosterTop,U.rosterHeight=toolsTop,rosterTop,rosterHeight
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
    W.PopupHeader(f,f.title,33)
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
        local target=self.isRosterDropdown==true and type(parent.record)=="table" and parent.record
        C.Pick(self,choices(),selected(),function(id)
             
            if target and (not self:IsVisible() or not self:IsEnabled() or parent.record~=target) then return end
            change(id);self:Refresh()
        end)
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
            row.slot=i;row.label=false;row.name=false;row.item=false
            box.rows[i]=row
        end
    end
    EnsureRows()
    function box:Refresh(items)
        self.items=items or self.items;self.offset=math.min(self.offset,math.max(0,#self.items-count))
        slider.updating=true;slider:SetMinMaxValues(0,math.max(0,#self.items-count));slider:SetValue(self.offset);slider.updating=false
        local scrollable=#self.items>count
        slider:SetShown(scrollable)
        if self.fillRows==true then
            local span=width-(scrollable and 32 or 9)
            if self.rowSpan~=span then
                for _,row in ipairs(self.rows) do row:SetWidth(span) end
                self.rowSpan=span
            end
        end
        for i,row in ipairs(self.rows) do local item=i<=count and self.items[self.offset+i];row:SetShown(item~=nil and item~=false);if item then render(row,item) end end
        if self.onRefresh then self.onRefresh(self) end
    end
    function box:SetViewportSize(newWidth,newHeight)
        newWidth=math.max(64,math.min(2000,newWidth));newHeight=math.max(headerHeight+12+rowHeight,math.min(2200,newHeight))
        local visible=math.max(1,math.floor((newHeight-12-headerHeight)/rowHeight))
        if visible==count and self:GetHeight()==newHeight and self:GetWidth()==newWidth then return end
        width=newWidth;count=visible;self.visibleCount=count;self.rowSpan=nil;self:SetSize(width,newHeight);EnsureRows()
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
U.Choice,U.ScrollList,U.Confirm,U.Text=Choice,ScrollList,Confirm,Text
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
            C.Destructive(row.remove)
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
        local prefix=inherited and "Team defaults: " or ""
        local labels={}
        for i,name in ipairs(leaders) do labels[i]=W.DisplayName(name) end
        if #labels==0 then self:SetText(prefix.."Unassigned");return end
        local available=self:GetWidth()-36
        for count=#labels,1,-1 do
            local value=prefix..table.concat(labels,", ",1,count)..(count<#labels and "  +"..(#labels-count) or "")
            self:SetText(value)
            local length=self.label.GetUnboundedStringWidth and self.label:GetUnboundedStringWidth()
            if (length or #value*7)<=available then return end
        end
        self:SetText(#labels==1 and labels[1] or #labels.." raid leaders")
    end
    C.Tooltip(button,group and "Raid Leaders for this group" or "Default Raid Leaders",function()
        local team=W.LootConfig(teamID());local names=group and W.LootGroupLeaders(team,raidID()) or W.LootDefaultLeaders(team)
        local labels={};for _,name in ipairs(names) do labels[#labels+1]=W.DisplayName(name) end
        return (#labels>0 and table.concat(labels,"\n").."\n\n" or "").."Click to add or remove Raid Leaders. "..
            (group and "These assignments apply to this numbered raid group." or "Groups without individual assignments use these team defaults.")
    end)
    button:Refresh();return button
end
 
local function GroupPicker(parent,pickerWidth,onselect,options)
    local bar=CreateFrame("Frame",nil,parent)
    bar:SetSize(pickerWidth+172,30)
    bar.choices={};bar.buttons={};bar.entries={}
    bar.picker=Choice(bar,pickerWidth,0,0,function() return bar.choices end,function() return bar.base end,onselect)
    for i=1,4 do
        bar.buttons[i]=C.Button(bar,"#"..i,38,pickerWidth+8+(i-1)*42,0,function(self)
            if self.tabID then onselect(self.tabID) end
        end)
    end
    function bar:DisplayGroups(groups,selected,team)
        self.entries=groups
        self.choices={};self.base=nil
        local current=W.LootRaid(selected)
        local seen,index={},0
        for _,group in ipairs(groups) do
            local id=group[1];local r=W.LootRaid(id)
            if not seen[r.base] then
                seen[r.base]=id
                self.choices[#self.choices+1]={id,r[2]}
            end
            if current and r.base==current.base then
                self.base=seen[r.base]
                index=index+1
                local b=self.buttons[index]
                b.tabID=id;b:SetText("#"..r.group);b:Show()
                C.SelectButton(b,id==selected)
                C.Tooltip(b,W.LootRaidLabel(id),options and "Manage this group's roster." or
                    W.CanManageLootGroup(team,id) and "Manage this group" or "Your loot only")
            end
        end
        for i=index+1,4 do self.buttons[i].tabID=nil;self.buttons[i]:Hide() end
        self.picker:Refresh()
        self:SetShown(self.base~=nil)
    end
    return bar
end
local function HideHistoryTooltip(hover)
    if GameTooltip:IsOwned(hover) then GameTooltip:Hide() end
end
local function ShowHistoryTooltip(hover)
    if not hover.itemLink then return end
    GameTooltip:SetOwner(hover,"ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,hover.itemLink)
    if not ok then
        ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..hover:GetParent().historyItemID)
    end
    if ok then GameTooltip:Show() else HideHistoryTooltip(hover) end
end
local function LinkHistoryItem(hover,button)
    if button~="LeftButton" or not IsShiftKeyDown() or not hover.itemLink then return end
    local link=W.LootItemLink(hover:GetParent().historyItemID,hover.storedItem)
    if not link then W.Print("Item details unavailable. Try Shift-clicking again in a moment.");return end
    local insert=(ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if insert then insert(link) end
end
local function HistoryIcon(row)
    local icon=row:CreateTexture(nil,"ARTWORK")
    icon:SetSize(26,26);icon:SetPoint("LEFT",row,"LEFT",2,0)
    icon:SetTexCoord(.06,.94,.06,.94)
    row.itemIcon=icon
    local hover=CreateFrame("Button",nil,row)
    hover:SetAllPoints(icon);hover:EnableMouse(true)
    hover:SetScript("OnClick",LinkHistoryItem)
    hover:SetScript("OnEnter",ShowHistoryTooltip)
    hover:SetScript("OnLeave",HideHistoryTooltip)
    hover:SetScript("OnHide",HideHistoryTooltip)
    row.itemHover=hover
end
local function HistoryItem(record)
    local item=record.item or ""
    local id=tonumber(record.itemID) or tonumber(item:match("item:(%d+)")) or tonumber(item)
    if not id or id<1 or id>2147483647 then return item end
    if item=="" or tonumber(item) or item:match("^item:") or item:find("[Item "..id.."]",1,true) then
        return W.LootItemLink(id) or ("Item #"..id),id
    end
    return item
end
local function HistoryReason(record)
    local reason=record.reason or ""
    return reason:match("^Manual:%s*$") and "Manual allocation" or reason
end
local function SetHistoryItem(row,record)
    local item=record.item or ""
    local link=item:match("|H(item:%d+[^|%c]*)|h") or item:match("^(item:%d+[^|%c]*)$")
    local linkID=tonumber((link or ""):match("^item:(%d+)"))
    local id=tonumber(record.itemID) or linkID or tonumber(item)
    local hover=row.itemHover
    if not id or id<1 or id>2147483647 then
        hover.itemLink=nil;hover.storedItem=nil;hover:Hide()
        row.historyItemID=false;row.itemIcon:Hide()
        return 0
    end
    local itemLink=linkID==id and link or "item:"..id
    local changed=hover.itemLink~=itemLink
    hover.itemLink=itemLink;hover.storedItem=item;hover:Show()
    if row.historyItemID~=id then
        row.historyItemID=id
        local texture=W.LootItemIcon(id)
        row.itemIcon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.itemIcon:Show()
        local display,lookup=HistoryItem(record)
        if not texture or (lookup and display=="Item #"..id) then
            W.WhenLootItemLoads(id,function()
                if row.historyItemID~=id then return end
                local loaded=W.LootItemIcon(id)
                if loaded then row.itemIcon:SetTexture(loaded) end
                if lookup and W.LootItemLink(id) and row:IsVisible() then
                    row:GetParent():Refresh()
                end
            end)
        end
    end
    if changed and GameTooltip:IsOwned(hover) then ShowHistoryTooltip(hover) end
    return 34
end
local function HistoryLabel(label,inset,x,y,width)
    label:ClearAllPoints();label:SetPoint("TOPLEFT",x+inset,y);label:SetWidth(width-inset)
end
local function AuditText(record,previous)
    local team=W.LootConfig(record.team)
    local player=W.DisplayName(record.member)
    local item,reason=HistoryItem(record),HistoryReason(record)
    if previous then player=W.DisplayName(previous).." to "..player end
    return W.DisplayDate("%d/%m/%y %H:%M",record.updatedAt).." | "..(team and team.name or "Former team").." | "..W.LootRaidLabel(record.raid).." | "..player.." | "..
        (record.action=="award" and (record.spec=="main" and "+1" or "Off spec (+0)") or record.action=="move" and "Transferred" or "Removed")..
        (item~="" and " | "..item or "").." | "..W.DisplayName(record.actor)..(reason~="" and " | "..reason or "")
end
local function ShortRaidLabel(id)
    local raid=W.LootRaid(id)
    return raid and raid[2].." #"..raid.group or "Raid"
end
local function TrackOwner(record,owners,transfers)
    if record.action=="award" then owners[record.id]=record.member
    elseif record.action=="move" then
        transfers[record.id]=owners[record.target]
        owners[record.target]=record.member
    end
end
local auditRowHeight=62
local function AuditList(parent,x,y,width,height,transfers,related)
    local first=math.floor((width-52)*.36)
    local right=width-52-124
    return ScrollList(parent,x,y,width,height,auditRowHeight,function(row,record)
        if not row.label then
            HistoryIcon(row)
            row:EnableMouse(true)
            row.label=C.DirectoryLabel(row,"",36,-6,first-44)
            row.raid=Text(row,"",36,-24,first-44)
            row.source=Text(row,"",36,-24,first-44)
            row.loot=C.DirectoryLabel(row,"",first,-6,right-first-8)
            row.note=Text(row,"",first,-24,right-first-8)
            row.note:SetWordWrap(true);row.note:SetHeight(34);row.note:SetJustifyV("TOP")
            row.result=C.DirectoryLabel(row,"",right,-6,124);row.result:SetJustifyH("RIGHT")
            row.stamp=Text(row,"",right,-24,124);row.stamp:SetJustifyH("RIGHT")
            if related then
                row.related=C.Button(row,"Related entries",124,right,-39,function() related(row.record) end)
                row.related:SetHeight(20)
                C.Tooltip(row.related,"Related entries","Follow this allocation through transfers and removals, including entries hidden by player and type filters.")
            end
            C.Divider(row,0,1-auditRowHeight,width-44,1)
        end
        if related then
            row.record=record
            local origin=record.action=="award" and record.id or record.target
            row.related:SetShown(not parent.related and (parent.relatedCounts[origin] or 0)>1)
        end
        local inset=SetHistoryItem(row,record)
        local previous=transfers[record.id]
        local member=W.DisplayName(record.member)
        local transfer=previous and W.DisplayName(previous).." to "..member
        HistoryLabel(row.label,inset,2,-6,first-10)
        row.label:SetText(transfer or member)
        local split=transfer and (#transfer>20 or row.label.IsTruncated and row.label:IsTruncated())
        if split then row.label:SetText(member) end
        HistoryLabel(row.source,inset,2,-24,first-10)
        row.source:SetText(split and "From "..W.DisplayName(previous) or "")
        HistoryLabel(row.raid,inset,2,split and -42 or -26,first-10)
        row.raid:SetText(ShortRaidLabel(record.raid))
        local item,reason=HistoryItem(record),HistoryReason(record)
        row.loot:SetText(item~="" and item or "Loot adjustment")
        row.note:SetText(W.DisplayName(record.actor)..(reason~="" and "  ·  "..reason or ""))
        row.result:SetText(record.action=="remove" and "Removed" or record.action=="move" and "Transferred"
            or record.spec=="main" and "Main spec +1" or "Off spec +0")
        row.stamp:SetText(W.DisplayDate("%d/%m/%y %H:%M",record.updatedAt))
        C.Tooltip(row,"Loot audit",AuditText(record,previous))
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
function W.RefreshLootDateFormat(previous)
    local function Update(form)
        if form and form:IsShown() then
            form.dateLabel:SetText("Date ("..W.RaidDateHint()..")")
            form.date:SetText(W.ConvertCalendarDate(form.date:GetText(),nil,nil,previous))
        end
    end
    Update(adjust)
    Update(inlineAdjustment)
end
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
                pane.content:Hide()
                pane.add:SetEnabled(false);pane.expand:SetEnabled(false)
            end)
            form:HookScript("OnHide",function()
                pane.content:Show()
                pane.add:SetEnabled(true);pane.expand:SetEnabled(true)
            end)
            inlineAdjustment=form
        else
            form=Popup("WendigoGamingLootAdjustment","Add a loot allocation",420,300)
            adjust=form
        end
        Text(form,"Item link or item ID",20,-48,380);form.item=C.Input(form,380,20,-66,400)
        C.Tooltip(form.item,"Item link or item ID","Focus this field, then Shift-click an item from your bags, equipment, loot or chat. Each item replaces the previous selection. You can also type an item ID or paste a link.")
        form.dateLabel=Text(form,"",20,-106,160);form.date=C.Input(form,160,20,-124,10)
        C.Tooltip(form.date,"Allocation date",function() return "Enter "..W.RaidDateHint().." or paste YYYY-MM-DD." end)
        Text(form,"Spec",200,-106,200);form.specValue="main"
        form.spec=Choice(form,200,200,-124,function() return {{"main","Main spec (+1)"},{"off","Off spec (+0)"}} end,function() return form.specValue end,function(id) form.specValue=id end)
        Text(form,"Reason / note",20,-164,380);form.reason=C.Input(form,380,20,-182,200)
        C.Button(form,"Add allocation",180,220,-232,function()
            if form.guild~=W.guildKey then return end
            local value=form.item:GetText();local id=tonumber(value) or tonumber(value:match("item:(%d+)"))
            local iso=W.CalendarDateISO(form.date:GetText())
            local stamp=iso and W.LootDate(iso)
            if not id then Feedback(form.notice,false,"Enter an item link or ID.");return end
            if not stamp then Feedback(form.notice,false,"Use "..W.RaidDateHint().." for today or an earlier date.");return end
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
    form.dateLabel:SetText("Date ("..W.RaidDateHint()..")");form.date:SetText(W.RaidInputDate(GetServerTime()))
    form.item:SetText("");form.reason:SetText("");form.specValue="main";form.spec:Refresh();form.notice:SetText("");if not pane then form:BringToFront() end;form:Show();form.item:SetFocus()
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
local function ProfileEmpty(list,message)
    local empty=Text(list,message,0,0,520)
    empty:ClearAllPoints();empty:SetPoint("CENTER");empty:SetJustifyH("CENTER")
    return empty
end
local function RefreshProfileWindow(profile)
    if profile.guild~=W.guildKey or not W.CanViewLootProfile(profile.team,profile.raid,profile.member) then profile:Hide();return end
    local team=W.LootConfig(profile.team)
    profile.title:SetText(W.DisplayName(profile.member).." | "..W.LootPointsLabel(W.LootPoints(profile.team,profile.raid,profile.member)))
    profile.context:SetText(team.name.." | "..W.LootRaidLabel(profile.raid))
    profile.add:SetShown(not profile.readOnly and W.CanManageLootGroup(profile.team,profile.raid))
    local awards=ProfileHistory(profile.raid,profile.member)
    local canAudit=not profile.readOnly and W.CanManageLootGroup(profile.team,profile.raid)
    local audit=canAudit and ProfileHistory(profile.raid,profile.member,true) or {}
    profile.auditTitle:SetShown(canAudit);profile.audit:SetShown(canAudit)
    local owners={}
    for id in pairs(profile.transfers) do profile.transfers[id]=nil end
    for i=#audit,1,-1 do TrackOwner(audit[i],owners,profile.transfers) end
    local awardHeight=12+38*math.max(1,math.min(canAudit and 3 or 8,#awards))
    local auditTop=109+awardHeight+40
    local auditHeight=12+auditRowHeight*math.max(1,math.min(2,#audit))
    profile:SetHeight(canAudit and auditTop+auditHeight+22 or 109+awardHeight+22)
    profile.auditTitle:ClearAllPoints();profile.auditTitle:SetPoint("TOPLEFT",20,25-auditTop)
    profile.audit:ClearAllPoints();profile.audit:SetPoint("TOPLEFT",20,-auditTop)
    profile.awardsEmpty:SetText(W.LootHistoryPending() and "Checking loot allocations..." or "No loot allocated for this raid.")
    profile.auditEmpty:SetText(W.LootHistoryPending() and "Checking loot history..." or "No loot history for this raid.")
    profile.awardsEmpty:SetShown(#awards==0);profile.auditEmpty:SetShown(canAudit and #audit==0)
    profile.awards:Refresh(awards);profile.awards:SetViewportHeight(awardHeight)
    profile.audit:Refresh(audit);profile.audit:SetViewportHeight(auditHeight)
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
function W.ShowLootProfile(team,raid,member,readOnly)
    if W.CombatUIBlocked() or not W.CanViewLootProfile(team,raid,member) then return false end
    local profile
    for _,candidate in ipairs(profiles) do
        if not candidate:IsShown() then
            profile=profile or candidate
        elseif candidate.guild==W.guildKey and candidate.team==team and candidate.raid==raid and candidate.member==member then
            candidate.readOnly=readOnly==true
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
        profile.add=C.Button(profile,"Add allocation",170,414,-48,function()
            if not profile.readOnly then OpenAdjustment(profile.team,profile.raid,profile.member) end
        end)
        profile.awardTitle=Text(profile,"ALLOCATIONS",20,-84,560,true)
        profile.awards=ScrollList(profile,20,-109,560,126,38,function(row,record)
            if not row.label then
                HistoryIcon(row)
                row.label=C.DirectoryLabel(row,"",2,-2,330)
                row.detail=Text(row,"",2,-20,330)
                row.remove=C.Button(row,"Remove",80,336,-2,function(self) Correction(self:GetParent().record,"remove") end)
                row.move=C.Button(row,"Move",80,420,-2,function(self)
                    local r=self:GetParent().record;local choices={}
                    for _,m in ipairs(W.LootMembers(r.record.team,r.record.raid)) do if m.member~=r.member then choices[#choices+1]={m.member,W.DisplayName(m.member)} end end
                    C.Pick(self,choices,nil,function(id) Correction(r,"move",id) end)
                end)
            end
            local source=record.record;local team=W.LootConfig(source.team)
            local editable=not profile.readOnly and W.CanManageLootGroup(profile.team,profile.raid) and W.CanManageLootGroup(source.team,source.raid)
            local inset=SetHistoryItem(row,record)
            HistoryLabel(row.label,inset,2,-2,editable and 326 or 510)
            HistoryLabel(row.detail,inset,2,-20,editable and 326 or 510)
            local item=HistoryItem(record)
            row.record=record;row.label:SetText(item~="" and item or "Loot allocation")
            row.detail:SetText(W.DisplayDate("%d %b %Y",record.date).."   ·   "..(record.spec=="main" and "Main spec +1" or "Off spec +0").."   ·   "..W.DisplayName(record.actor))
            row.remove:SetShown(editable);row.move:SetShown(editable)
            C.Tooltip(row,"Allocation",item.."\n"..(team and team.name or "Former team").." | "..W.LootRaidLabel(source.raid).."\nAllocated by "..W.DisplayName(record.actor));row:EnableMouse(true)
        end)
        profile.transfers={}
        profile.auditTitle=Text(profile,"AUDIT HISTORY",20,-250,560,true)
        profile.audit=AuditList(profile,20,-275,560,12+2*auditRowHeight,profile.transfers)
        profile.awardsEmpty=ProfileEmpty(profile.awards,"No loot allocated for this raid.")
        profile.auditEmpty=ProfileEmpty(profile.audit,"No loot history for this raid.")
        profile.notice:Hide()
    end
    profile.team,profile.raid,profile.member,profile.guild=team,raid,member,W.guildKey
    profile.readOnly=readOnly==true
    profile.awards.offset=0;profile.audit.offset=0;profile.notice:SetText("")
    profile:Show();PlaceProfiles();return true
end
local function MemberClass(name)
    local info=W.roster[name]
    return info and info.class or ""
end

 
 
local function RGB(r,g,b) return {r=r/255,g=g/255,b=b/255} end
local fallbackClassColors={
    DRUID=RGB(255,124,10), HUNTER=RGB(170,211,114), MAGE=RGB(63,199,235),
    PALADIN=RGB(244,140,186), PRIEST=RGB(255,255,255), ROGUE=RGB(255,244,104),
    SHAMAN=RGB(0,112,221), WARLOCK=RGB(135,136,238), WARRIOR=RGB(198,155,109),
    DEATHKNIGHT=RGB(196,30,58), MONK=RGB(0,255,152), DEMONHUNTER=RGB(163,48,201),
    EVOKER=RGB(51,147,127),
}
local unknownClassColor=RGB(214,216,221)
local function RosterColor(class)
    local token=class:upper():gsub("%s+","")
    if token=="PRIEST" then return fallbackClassColors.PRIEST end
    local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if type(color)=="table" and type(color.r)=="number" and type(color.g)=="number" and type(color.b)=="number" then
        return color
    end
    return fallbackClassColors[token] or unknownClassColor
end
local function RosterLabel(parent,x,y,width,template)
     
    template=template or "GameFontNormal"
    local label=parent:CreateFontString(nil,"OVERLAY",template)
    label.rosterName=true
    W.TrackFont(label,template,template~="GameFontNormalLarge" and "control" or nil)
    label:SetPoint("TOPLEFT",x,y);label:SetWidth(width)
    label:SetJustifyH("LEFT");label:SetWordWrap(false)
    return label
end
local function FitRosterName(label,width)
    if label.fitted==true then W.TrackFont(label);label.fitted=false end
    label:SetWidth(width)
    if not label.IsTruncated or not label:IsTruncated() then return end
    local font,size,flags=label:GetFont()
    if type(size)~="number" then return end
    for nextSize=size-1,math.max(11,size-3),-1 do
        label:SetFont(font,nextSize,flags)
        label.fitted=true
        if not label:IsTruncated() then break end
    end
end

local function SetMemberName(label,name,width)
    label:SetText(W.DisplayName(name))
    if width then FitRosterName(label,width) end
    local color=RosterColor(MemberClass(name))
    label:SetTextColor(color.r,color.g,color.b,1)
end

local roleLabels,roleOrder={},{}
local roleColors={{.22,.50,.73},{.26,.58,.29},{.59,.34,.68},{.76,.31,.16}}
for i,role in ipairs(W.LootRoles) do roleLabels[role[1]]=role[2];roleOrder[role[1]]=i end

local function OrderRoster(items,sort,group)
    if #items<2 or (sort=="name" and not group) then return end
    local keys={}
    for _,m in ipairs(items) do
        if sort=="low" or sort=="high" then
            keys[m]=W.LootPoints(teamID,raidID,m.member)*(sort=="high" and -1 or 1)
        elseif sort=="class" then
            local class=MemberClass(m.member)
            keys[m]=class~="" and class:upper() or "~"
        end
    end
    table.sort(items,function(a,b)
        if (group or sort=="role") and a.role~=b.role then
            local ar,br=roleOrder[a.role] or 5,roleOrder[b.role] or 5
            if ar~=br then return ar<br end
        end
        if keys[a]~=keys[b] then return keys[a]<keys[b] end
        return a.member<b.member
    end)
end

local function RoleStripe(view,role)
    local color=W.settings.lootGroupByRole and roleColors[roleOrder[role]]
    if color then view.roleStripe:SetColorTexture(unpack(color)) end
    view.roleStripe:SetShown(not not color)
end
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

local function SetRoleIcon(icon,role)
    local coords=roleCoords[role]
    if coords then icon:SetTexCoord(unpack(coords)) end
    icon:SetShown(coords~=nil)
end
local shortRoles={melee="Melee",ranged="Ranged"}
local roleMarks={}
for role,coords in pairs(roleCoords) do
    roleMarks[role]=string.format("|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:%d:%d:%d:%d|t ",
        coords[1]*64,coords[2]*64,coords[3]*64,coords[4]*64)
end
local function RoleCount(role,count)
    return count.." "..(shortRoles[role[1]] or role[2]..(count==1 and "" or "s"))
end
local function SetMainRole(view,role,short)
    SetRoleIcon(view.roleIcon,role)
    view.role:SetText(short and shortRoles[role] or roleLabels[role] or "")
end

U.RoleIcon,U.SetMainRole=RoleIcon,SetMainRole

local function DirectoryProfile(parent)
    local pane=CreateFrame("Frame",nil,parent)
    pane.origin=CreateFrame("Frame",nil,parent);pane.origin:SetSize(1,1)
    pane:SetPoint("TOPLEFT",pane.origin,"TOPLEFT",0,0);pane:SetSize(446,rosterHeight+38)
    pane.divider=C.Divider(pane,0,-38,1,rosterHeight)
    pane.title=RosterLabel(pane,45,-38,319,"GameFontNormalLarge")
    pane.roleIcon=RoleIcon(pane,pane.title,20)
    pane.points=C.DirectoryLabel(pane,"",366,-38,76,"GameFontNormalLarge");pane.points:SetJustifyH("RIGHT")
    pane.role=Text(pane,"",45,-62,391)
    pane.context=Text(pane,"",20,-81,416)
    local content=CreateFrame("Frame",nil,pane);content:SetAllPoints()
    pane.content=content
    pane.mode="awards"
    pane.history=C.Button(content,"Loot history",140,20,-106,function() pane.mode="awards";W.RefreshLootUI() end)
    pane.audit=C.Button(content,"Adjustments",140,168,-106,function() pane.mode="audit";W.RefreshLootUI() end)
    pane.totals=C.Button(content,"By raid",122,316,-106,function() pane.mode="totals";W.RefreshLootUI() end)
    pane.byRaid={}
    for i,def in ipairs(W.LootRaids) do
        local label=C.DirectoryLabel(content,def[2],24,-161-(i-1)*42,300)
        local value=C.DirectoryLabel(content,"",330,-161-(i-1)*42,96)
        value:SetJustifyH("RIGHT");pane.byRaid[i]={label,value}
    end
    pane.explain=Text(content,"Totals carry across teams and groups in the same raid.",24,-298,402)
    pane.entries=ScrollList(content,20,-146,426,260,48,function(row,r)
        if not row.name then
            HistoryIcon(row)
            row.name=C.DirectoryLabel(row,"",4,-6,332)
            row.meta=Text(row,"",4,-26,376)
            row.points=Text(row,"",340,-8,44)
            row:EnableMouse(true)
        end
        local source=r.record or r
        local inset=SetHistoryItem(row,source)
        HistoryLabel(row.name,inset,4,-6,332)
        HistoryLabel(row.meta,inset,4,-26,376)
        row.name:SetText((HistoryItem(r)))
        local reason=pane.personalMode and "" or HistoryReason(source)
        row.meta:SetText(W.DisplayDate("%d %b %Y",r.date or r.updatedAt).."  /  "..W.DisplayName(r.actor).."  /  "..(reason~="" and reason or W.LootRaidLabel(source.raid)))
        row.points:SetText(r.action=="remove" and "Void" or r.action=="move" and "Move" or r.spec=="main" and "+1" or "+0")
        C.Tooltip(row,pane.personalMode and "Allocation" or "Loot history",pane.personalMode and
            ((HistoryItem(r)).."\n"..W.LootRaidLabel(source.raid).."  ·  "..W.DisplayName(r.actor)) or AuditText(source))
    end)
    pane.empty=Text(content,"",30,-269,406);pane.empty:SetJustifyH("CENTER")
    pane.add=C.Button(pane,"Add allocation",156,20,-420,function()
        if pane.guild==W.guildKey and not pane.personalMode then OpenAdjustment(pane.team,pane.raid,pane.member,pane) end
    end,true)
    pane.expand=C.Button(pane,"Full profile",148,186,-420,function()
        if pane.guild==W.guildKey then W.ShowLootProfile(pane.team,pane.raid,pane.member,pane.personalMode) end
    end)
    U.BuildRaidBrief(pane)
    pane.banner.roleIcon=RoleIcon(pane.banner,pane.banner.role,21)
    pane:HookScript("OnHide",function() if inlineAdjustment then inlineAdjustment:Hide() end end)
    function pane:Display(team,raid,member,role,readOnly)
        if not W.CanViewLootProfile(team,raid,member) then member=nil end
        if inlineAdjustment and inlineAdjustment:IsShown() and (team~=self.team or raid~=self.raid or member~=self.member
            or readOnly or self.guild~=W.guildKey or not W.LootLeader() or not W.CanManageLootGroup(team,raid)) then
            inlineAdjustment:Hide()
        end
        self:SetShown(type(member)=="string")
        if type(member)~="string" then self.member=false;return end
        local manages=not readOnly and W.CanManageLootGroup(team,raid)
        local personal=member==W.player and not manages
        if self.member~=member or self.team~=team or self.raid~=raid or self.guild~=W.guildKey or self.personalMode~=personal then
            self.entries.offset=0;self.mode=personal and "brief" or "awards"
        end
        self.team,self.raid,self.member,self.guild=team,raid,member,W.guildKey
        SetMemberName(self.title,member)
        self.points:SetText(W.LootPointsLabel(W.LootPoints(team,raid,member)))
        SetMainRole(self,role)
        self.context:SetText(W.LootConfig(team).name.."  /  "..W.LootRaidLabel(raid))
        if personal then SetMainRole(self.banner,role) end
        U.DisplayRaidBrief(self,personal,personal and window.leaderPanel:IsShown(),role)
        local audit=manages and self.mode=="audit"
        local totals=self.mode=="totals"
        local showEntries=not totals and self.mode~="brief"
        C.SelectButton(self.history,self.mode=="awards");C.SelectButton(self.audit,audit)
        C.SelectButton(self.totals,totals);self.entries:SetShown(showEntries);self.empty:SetShown(showEntries)
        self.explain:SetShown(totals)
        local allowed={}
        if totals then
            for _,entry in ipairs(W.LootPlayerRaids(member)) do
                if member==W.player or W.CanManageLootGroup(entry.team,entry.raid) then
                    allowed[W.LootRaid(entry.raid).base]=entry.points
                end
            end
        end
        for i,parts in ipairs(self.byRaid) do
            local points=allowed[W.LootRaids[i][1]]
            parts[1]:SetShown(totals and points~=nil);parts[2]:SetShown(totals and points~=nil)
            parts[2]:SetText(points and "+"..points or "")
        end
        local entries={}
        if audit then
            for _,r in ipairs(ProfileHistory(raid,member,true)) do
                if r.action~="award" or r.reason:match("^Manual:") then entries[#entries+1]=r end
            end
        else entries=ProfileHistory(raid,member) end
        self.entries:Refresh(entries)
        self.empty:SetText(#entries>0 and "" or W.LootHistoryPending() and "Checking loot history..." or audit and "No manual adjustments." or "No loot allocated for this raid.")
        self.add:SetShown(manages)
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
     
    return choices,selected or firstLed or first,admin or firstLed~=nil,firstLed~=nil
end
local function SetRosterRole(role)
    window.roleFilter=role or false
    window.list.offset=0
    window.search:ClearFocus()
    W.RefreshLootUI()
end
local function RefreshNextRaid()
    local manages=window.leaderPanel:IsShown() and W.CanEditLootRoster(teamID,raidID)
    local event=manages and W.NextRaid(teamID,raidID)
    window.nextRaid=event or false
    local full=window.grid:IsShown()
    if full then
        local _,_,_,answers,counts=U.AttendanceDetails(event)
        window.grid:ShowReplies(event,counts)
        window.grid:UpdateAttendance(answers)
    end
    window.raidTime:SetText(event and W.RaidLocalDay(event.start)..W.DisplayDate("  ·  %H:%M",event.start).." local"
        or manages and "No raid scheduled" or raidID and "Your loot only" or "No raid group selected")
end
local function RosterTip(member)
    local status=U.RaidReplyLabel(window.nextRaid,member)
    return status and ("Next raid  ·  "..status.."\n") or ""
end
local function BuildGroups(content)
    local bar=CreateFrame("Frame",nil,content)
    bar:SetPoint("TOPLEFT",24,-groupTop);bar:SetSize(802,27)
    bar.segments={};bar.roleButtons={}
    bar.rule=C.Divider(bar,60,-4,1,17)
    local widths={78,92,134,126}
    for i=1,4 do
        bar.segments[i]=bar:CreateTexture(nil,"ARTWORK")
        bar.segments[i]:SetColorTexture(unpack(roleColors[i]))
        local role,label=unpack(W.LootRoles[i])
        local filter=CreateFrame("Button",nil,bar)
        bar.roleButtons[i]=filter
        filter:SetHeight(21)
        filter.label=C.DirectoryLabel(filter,"",0,-4,widths[i],"GameFontHighlightSmall")
        filter.roleIcon=RoleIcon(filter,filter.label,14)
        SetRoleIcon(filter.roleIcon,role)
        filter.selectedRole=filter:CreateTexture(nil,"BACKGROUND");filter.selectedRole:SetAllPoints()
        local color=roleColors[i]
        filter.selectedRole:SetColorTexture(color[1],color[2],color[3],.25)
        local hover=filter:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints()
        W.ThemeColor(hover,"SetColorTexture","muted",.14)
        filter:SetScript("OnClick",function()
            if not W.CanManageLootGroup(teamID,raidID) then return end
            SetRosterRole(window.roleFilter~=role and role)
        end)
        C.Tooltip(filter,label,"Filter by main role while keeping your search. Click again to clear the role filter.",nil,window)
    end
    bar.info=C.DirectoryLabel(bar,"",372,-4,430,"GameFontHighlightSmall")
    bar.track=bar:CreateTexture(nil,"BACKGROUND");bar.track:SetPoint("TOPLEFT",372,-22);bar.track:SetSize(430,5)
    W.ThemeColor(bar.track,"SetColorTexture","muted",.25)
    local function LayoutRoles(full)
        local left=full and 66 or 372
        local pad,gap,iconSpan=4,4,14+5
        local fixed=iconSpan+2*pad
        local scale=1
        if full then
            local total=0
            for _,filter in ipairs(bar.roleButtons) do
                local label=filter.label
                if label.fitted==true then W.TrackFont(label);label.fitted=false end
                label:SetWidth(bar:GetWidth())
                local w=label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth()
                filter.textWidth=math.ceil(w and w>0 and w or #label:GetText()*7)+1
                total=total+filter.textWidth
            end
            local available=bar:GetWidth()-left-#bar.roleButtons*(fixed+gap)+gap
            scale=math.min(1,available/total)
        end
        for i,filter in ipairs(bar.roleButtons) do
            local width=full and math.floor(filter.textWidth*scale) or widths[i]
            filter:ClearAllPoints();filter:SetPoint("TOPLEFT",left,full and -2 or 0)
            filter:SetWidth(width+(full and fixed or 0))
            filter.roleIcon:SetShown(full)
            filter.label:ClearAllPoints();filter.label:SetPoint("TOPLEFT",full and iconSpan+pad or 0,-4)
            filter.label:SetJustifyH(full and "LEFT" or "CENTER")
            FitRosterName(filter.label,width)
            left=left+filter:GetWidth()+(full and gap or 0)
        end
        bar.roleFont=W.fontRevision
    end
    function bar:Display(groups,manages,members,full)
        self.entries=groups
        self:SetShown(raidID~=nil and (not full or window.grid.mode=="groups"))
        local reflow=self.footerLayout~=full or self.roleFont~=W.fontRevision
        if self.footerLayout~=full then
            self.footerLayout=full
            self:ClearAllPoints();self:SetPoint("TOPLEFT",24,full and -footerTop or -groupTop)
            self:SetWidth(full and 504 or 802)
            self.info:ClearAllPoints();self.info:SetPoint("TOPLEFT",full and 0 or 372,full and -6 or -4)
            self.info:SetWidth(full and 56 or 430)
            self.rule:SetShown(full)
        end
        local current=W.LootRaid(raidID)
        if not current then return end
        local counts={};for _,m in ipairs(members) do counts[m.role]=(counts[m.role] or 0)+1 end
        local x=0
        self.track:SetShown(manages and not full)
        for i,role in ipairs(W.LootRoles) do
            local count=counts[role[1]] or 0
            local w=math.min(430-x,430*count/current[3])
            local segment=self.segments[i];segment:SetShown(manages and not full and w>0)
            if manages and not full and w>0 then
                segment:ClearAllPoints();segment:SetPoint("TOPLEFT",self.track,"TOPLEFT",x,0);segment:SetSize(w,5)
                x=x+w
            end
            local filter=self.roleButtons[i];filter:SetShown(manages)
            local text=full and RoleCount(role,count) or role[2].." "..count
            if filter.label:GetText()~=text then filter.label:SetText(text);reflow=true end
            filter.selectedRole:SetShown(manages and window.roleFilter==role[1])
        end
        if reflow then LayoutRoles(full) end
        self.info:SetShown(full or not manages);self.info:SetText(full and (#members.." / "..current[3]) or "Your loot only")
    end
    return bar
end
local function PlayerActions(row,member)
    local team,raid,guild=teamID,raidID,W.guildKey
    local name,role=member.member,member.role
    local function Valid()
        return guild==W.guildKey and teamID==team and raidID==raid and W.CanViewLootProfile(team,raid,name)
    end
    local function Select(mode)
        if not Valid() or W.LootRaidActionState() then return end
        if window.grid:IsShown() and not row.matches then
            window.roleFilter=false
            window.search:SetText("")
        end
        window.selectedMember=name
        window.detailsOpen=true
        W.RefreshLootUI()
        if window.directory.member==name then window.directory.mode=mode;W.RefreshLootUI() end
    end
    local actions={{function() Select("totals") end,"View +1s"},{function() Select("awards") end,"Loot history"},
        {function() if Valid() then W.ShowLootProfile(team,raid,name) end end,"Pop out profile"}}
    if W.CanManageLootGroup(team,raid) then
        if window.grid:IsShown() then
            actions[#actions+1]={function()
                if Valid() and row.record and row.record.member==name then window.grid:BeginMove(row) end
            end,"Move player"}
        end
        actions[#actions+1]={function()
            if Valid() and W.CanManageLootGroup(team,raid) then
                window.selectedMember=name;SetRosterRole(role)
            end
        end,"Show same role"}
    end
    W.OpenPlayerActions(row,actions)
end
 
local frameInk={
    SHAMAN=RGB(73,168,255), WARLOCK=RGB(181,161,255), DEATHKNIGHT=RGB(255,109,131),
    DEMONHUNTER=RGB(217,126,255), EVOKER=RGB(83,198,171),
}
local function FrameColor(class)
    return frameInk[class:upper():gsub("%s+","")] or RosterColor(class)
end
local function FrameLabel(parent,template,control)
    local label=parent:CreateFontString(nil,"OVERLAY",template)
    W.TrackFont(label,template,control and "control" or nil)
    label:SetWordWrap(false);label:SetJustifyV("MIDDLE")
    return label
end
local function Leather(texture,bronze)
    if texture.SetGradient and CreateColor then
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        if bronze then texture:SetGradient("VERTICAL",CreateColor(.24,.14,.08,1),CreateColor(.36,.22,.13,1))
        else texture:SetGradient("VERTICAL",CreateColor(.14,.095,.09,1),CreateColor(.19,.14,.12,1)) end
    elseif bronze then texture:SetColorTexture(.32,.19,.11)
    else texture:SetColorTexture(.19,.14,.12) end
end
local function RaidPanel(frame,headerHeight,extendsBelow)
    frame.ignoreThemeText=true
    frame.edge=frame:CreateTexture(nil,"BACKGROUND",nil,-3)
    if extendsBelow then
        frame.edge:SetPoint("TOPLEFT");frame.edge:SetPoint("TOPRIGHT")
    else frame.edge:SetAllPoints() end
    frame.edge:SetColorTexture(.52,.33,.16)
    frame.panel=frame:CreateTexture(nil,"BACKGROUND",nil,-2)
    frame.panel:SetPoint("TOPLEFT",1,-(headerHeight or 1));frame.panel:SetPoint("BOTTOMRIGHT",frame.edge,"BOTTOMRIGHT",-1,1)
    Leather(frame.panel)
    if headerHeight then
        frame.band=frame:CreateTexture(nil,"BACKGROUND")
        frame.band:SetPoint("TOPLEFT",1,-1);frame.band:SetPoint("TOPRIGHT",-1,-1)
        frame.band:SetHeight(headerHeight-2);Leather(frame.band,true)
    end
end
local function RosterDropdown(button)
    button.isRosterDropdown=true
    W.RefreshThemeFrame(button)
end
local badgeColors={{.91,.73,.42},{.96,.68,.31},{1,.57,.23}}
local function RosterPoints(cell,points,mode)
    local label=W.LootPointsLabel(points)
    cell.total:SetText(label)
    cell.total:SetShown(mode=="loot" and label~="+0")
    cell.badge:SetShown(mode=="loot" and points>0)
    if not cell.total:IsShown() then return end
    local measured=cell.total.GetUnboundedStringWidth and cell.total:GetUnboundedStringWidth()
    cell.total:SetWidth(math.max(24,math.ceil(measured or #label*8)+6))
    if points>0 then
        cell.badge:SetColorTexture(unpack(badgeColors[math.min(points,#badgeColors)]))
        cell.total:SetTextColor(.15,.075,.025)
    else
        cell.total:SetTextColor(.84,.75,.67)
    end
end
local function SeatContents(cell,foreground)
    cell.name=FrameLabel(foreground,"GameFontNormal",true)
    cell.name:SetPoint("LEFT",26,0);cell.name:SetJustifyH("LEFT");cell.name:SetWordWrap(true)
    if cell.name.SetMaxLines then cell.name:SetMaxLines(2) end
    cell.roleIcon=RoleIcon(foreground,cell.name,16)
    cell.total=FrameLabel(foreground,"GameFontHighlightSmall",true)
    cell.total:SetPoint("RIGHT",-5,0);cell.total:SetHeight(18);cell.total:SetJustifyH("CENTER")
    cell.badge=foreground:CreateTexture(nil,"BACKGROUND")
    cell.badge:SetAllPoints(cell.total)
    cell.replyIcon=C.ModuleMark(foreground,"reply_pending",0,0,16)
    cell.replyIcon:ClearAllPoints();cell.replyIcon:SetPoint("CENTER",cell,"RIGHT",-12,0);cell.replyIcon:Hide()
end
local function LayoutSeat(cell,mode,scheduled)
    local inset=cell.total:IsShown() and (9+cell.total:GetWidth()) or mode=="attendance" and scheduled and 24 or 6
    cell.name:SetHeight(cell:GetHeight()-3)
    FitRosterName(cell.name,cell:GetWidth()-26-inset)
end
local function DrawSeat(cell,row,points,class,grid)
    local ink=FrameColor(class)
    cell.name:SetText(W.DisplayName(row.member))
    cell.name:SetTextColor(ink.r,ink.g,ink.b,1)
    SetRoleIcon(cell.roleIcon,row.role)
    RosterPoints(cell,points,grid.mode)
    LayoutSeat(cell,grid.mode,grid.scheduled)
end
local function ClearSeat(cell)
    cell.pointCount,cell.renderClass,cell.reply=nil,nil,false
    cell.name:SetText("");cell.total:SetText("");cell.total:Hide();cell.badge:Hide();cell.roleIcon:Hide()
    W.UpdateReplyIcon(cell.replyIcon,nil,true)
end
local function DragTile(grid)
    local tile=CreateFrame("Frame",nil,grid)
    tile.ignoreThemeText=true
    tile:Hide();tile:EnableMouse(false);tile:SetFrameStrata("TOOLTIP");tile:SetClampedToScreen(true)
    local shadow=tile:CreateTexture(nil,"BACKGROUND",nil,-4)
    shadow:SetPoint("TOPLEFT",2,-3);shadow:SetPoint("BOTTOMRIGHT",2,-3)
    shadow:SetColorTexture(0,0,0,.32)
    local edge=tile:CreateTexture(nil,"BACKGROUND",nil,-3)
    edge:SetAllPoints();edge:SetColorTexture(.94,.66,.33)
    local fill=tile:CreateTexture(nil,"BACKGROUND",nil,-2)
    fill:SetPoint("TOPLEFT",4,-1);fill:SetPoint("BOTTOMRIGHT",-1,1)
    Leather(fill)
    SeatContents(tile,tile)
    return tile
end
local function FollowCursor(grid)
    local tile=grid.dragTile
    local x,y=GetCursorPosition()
    local scale=tile:GetEffectiveScale()
    if not PositionNumber(x,100000) or not PositionNumber(y,100000) or not PositionNumber(scale,100) or scale<=0 then
        tile:Hide();return
    end
    if tile:IsShown() and tile.cursorX==x and tile.cursorY==y and tile.cursorScale==scale then return end
    tile.cursorX,tile.cursorY,tile.cursorScale=x,y,scale
     
    local height=UIParent.GetHeight and UIParent:GetHeight()
    local lift=math.ceil(tile:GetHeight()/2)+3
    local below=type(height)=="number" and y+(tile:GetHeight()+lift)*scale>height*UIParent:GetEffectiveScale()
    tile:ClearAllPoints()
    tile:SetPoint(below and "TOP" or "BOTTOM",UIParent,"BOTTOMLEFT",x/scale,y/scale+(below and -lift or lift))
    tile:Show()
end
local function RosterGrid(parent)
    local partyHeader,seatHeight,partyGap=25,38,12
    local grid=CreateFrame("Frame",nil,parent)
    grid:SetPoint("TOPLEFT",24,-U.gridTop);grid:SetSize(802,2*(partyHeader+5*seatHeight)+partyGap);grid:Hide()
    grid.mode="groups"
    grid.cells={};grid.parties={};grid.moving=false;grid.dragging=false;grid.dragTile=false;grid.scheduled=false
    local function Status(text) C.Feedback(window.notice,text,"info") end
    local function ResetMove()
        if not grid.moving then return end
        if grid.dragging then
            grid:SetScript("OnUpdate",nil)
            grid.dragTile:Hide()
            grid.dragging.foreground:SetAlpha(1)
        end
        grid.moving=false;grid.dragging=false
        for _,cell in ipairs(grid.cells) do cell.origin:Hide();cell.destination:Hide() end
        window.move:SetText("Move player");window.move:Hide()
        grid:UpdateTools()
        Status("")
    end
    function grid:BeginMove(cell,drag)
        if not self.hasPlayers or not self:IsVisible() or W.LootRaidActionState() or not W.CanEditLootRoster(teamID,raidID) then return end
        if cell and not cell.record then return end
        ResetMove()
        self.moving={team=teamID,raid=raidID,guild=W.guildKey,targets={}}
        self.dragging=drag and cell or false
        window.move:SetText("Cancel move");self:UpdateTools()
        if cell then
            local move=self.moving
            move.from,move.name=cell.index,cell.record.member
            for i,target in ipairs(self.cells) do
                if target:IsShown() and target.record then move.targets[i]=target.record.member end
            end
            cell.origin:Show()
            if drag then
                local tile=self.dragTile or DragTile(self)
                self.dragTile=tile
                tile:SetSize(cell:GetWidth(),cell:GetHeight())
                DrawSeat(tile,cell.record,cell.pointCount,cell.renderClass,self)
                W.UpdateReplyIcon(tile.replyIcon,self.mode=="attendance" and cell.reply or nil,true)
                cell.foreground:SetAlpha(.4)
                FollowCursor(self)
                self:SetScript("OnUpdate",FollowCursor)
            end
            Status(W.DisplayName(move.name).." · Choose an open seat to move or another player to swap.")
        else Status("Choose the player you want to move.") end
    end
    local function Drop(target)
        local move=grid.moving
        ResetMove()
        if not move or not move.from or not target or target.index==move.from then return end
        if move.guild~=W.guildKey or move.team~=teamID or move.raid~=raidID or not grid:IsVisible() then return end
        local ok,message=W.MoveLootSeat(teamID,raidID,move.from,target.index,move.name,move.targets[target.index])
        Feedback(window.notice,ok,message)
    end
    local function Click(cell,button)
        if grid.moving then
            if button=="RightButton" then ResetMove()
            elseif grid.moving.from then Drop(cell)
            else grid:BeginMove(cell) end
            return
        end
        local m=cell.record
        if not m or not W.CanEditLootRoster(teamID,raidID) or not W.CanViewLootProfile(teamID,raidID,m.member) then return end
        if button=="RightButton" then PlayerActions(cell,m);return end
        window.selectedMember=m.member
        W.ShowLootProfile(teamID,raidID,m.member)
        W.RefreshLootUI()
    end
    local function StopDrag(cell)
        if grid.dragging~=cell then return end
        for _,target in ipairs(grid.cells) do
            if target:IsVisible() and target:IsMouseOver() then Drop(target);return end
        end
        ResetMove()
    end
    local function Cell(i)
        local cell=CreateFrame("Button",nil,grid)
        cell.index=i;cell.lootSelection=true;cell.ignoreThemeText=true
        cell:RegisterForClicks("LeftButtonUp","RightButtonUp")
        cell:RegisterForDrag("LeftButton")
        cell:SetScript("OnClick",Click)
        cell:SetScript("OnDragStart",function(self) grid:BeginMove(self,true) end)
        cell:SetScript("OnDragStop",StopDrag)
        cell:SetScript("OnReceiveDrag",function(self) if grid.dragging then Drop(self) end end)
        cell.selection=cell:CreateTexture(nil,"ARTWORK")
        cell.selection:SetPoint("TOPLEFT",1,0);cell.selection:SetPoint("BOTTOMRIGHT",-1,1)
        cell.selection:SetColorTexture(.44,.20,.08,.44)
        cell.stripe=cell:CreateTexture(nil,"ARTWORK",nil,1)
        cell.stripe:SetPoint("TOPLEFT",cell.selection);cell.stripe:SetPoint("BOTTOMLEFT",cell.selection)
        cell.stripe:SetWidth(3);cell.stripe:SetColorTexture(1,.77,.39)
        local hover=cell:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints(cell.selection)
        hover:SetColorTexture(1,.72,.38,.09)
        cell.origin=cell:CreateTexture(nil,"ARTWORK");cell.origin:SetAllPoints(cell.selection)
        cell.origin:SetColorTexture(.07,.035,.01,.55);cell.origin:Hide()
        cell.destination=cell:CreateTexture(nil,"HIGHLIGHT");cell.destination:SetAllPoints()
        cell.destination:SetColorTexture(1,.64,.20,.22);cell.destination:Hide()
        cell:HookScript("OnEnter",function()
            if grid.moving and grid.moving.from and grid.moving.from~=i then cell.destination:Show() end
        end)
        cell:HookScript("OnLeave",function() cell.destination:Hide() end)
        local foreground=CreateFrame("Frame",nil,cell)
        foreground:SetAllPoints();foreground:EnableMouse(false)
        cell.foreground=foreground
        SeatContents(cell,foreground)
        cell.empty=FrameLabel(cell,"GameFontHighlightSmall")
        cell.empty:SetPoint("LEFT",26,0);cell.empty:SetTextColor(.85,.70,.55)
        local plus=FrameLabel(cell,"GameFontHighlightSmall",true)
        plus:SetPoint("LEFT",9,0);plus:SetText("+");plus:SetTextColor(.72,.56,.39)
        cell.openMark=plus
        C.Tooltip(cell,function()
            return "Party "..math.ceil(i/5).." · "..(cell.record and W.DisplayName(cell.record.member) or "Open seat")
        end,function()
            if grid.moving and grid.moving.from then
                if grid.moving.from==i then return "Select again to cancel." end
                return cell.record and "Swap with this player." or "Move to this seat."
            end
            if not cell.record then return "Drag a player here or choose Move player." end
            local role=roleLabels[cell.record.role]
            return (role and role.."  ·  " or "")..W.LootPointsLabel(cell.pointCount).."\n"..RosterTip(cell.record.member).."Drag to move or swap. Click for a profile. Right-click for shortcuts."
        end,nil,window)
        grid.cells[i]=cell
        return cell
    end
    local function Header(party)
        local header=CreateFrame("Frame",nil,grid)
        RaidPanel(header,partyHeader,true)
        header.title=FrameLabel(header,"GameFontHighlightSmall",true)
        header.title:SetPoint("LEFT",10,0);header.title:SetText("Party "..party)
        header.title:SetTextColor(1,.87,.62)
        grid.parties[party]=header
        return header
    end
    function grid:UpdateAttendance(answers)
        local relayout=self.scheduled~=(answers~=nil)
        self.scheduled=answers~=nil
        local attendance=self.mode=="attendance"
        local matches=0
        for _,cell in ipairs(self.cells) do
            local name=cell:IsShown() and cell.record and cell.record.member
            local status=answers and name and (answers[name] or "") or nil
            cell.reply=status or false
             
            cell.matches=name and (not self.matching or self.matching[name]==true) and (not self.replyFilter or status==self.replyFilter) or false
            if cell.matches then matches=matches+1 end
            local selected=cell.matches and (self.matching~=false or self.replyFilter~=false or window.selectedMember==name)
            cell.selection:SetShown(selected);cell.stripe:SetShown(selected)
            if relayout and attendance and name then LayoutSeat(cell,self.mode,self.scheduled) end
            W.UpdateReplyIcon(cell.replyIcon,attendance and status or nil,true)
            if self.dragging==cell then
                if relayout and attendance then LayoutSeat(self.dragTile,self.mode,self.scheduled) end
                W.UpdateReplyIcon(self.dragTile.replyIcon,attendance and status or nil,true)
            end
        end
        if not self.warning then
            self.status:SetText(self.replyFilter and (matches.." highlighted   ·   "..U.ReplyNames[self.replyFilter]) or self.statusText)
        end
    end
    function grid:Display(seats,matching)
        self:SetShown(seats~=nil)
        self.matching=matching or false
        self.hasPlayers=seats~=nil and seats.count>0 and seats.count<=seats.size and not next(seats.reserved)
        self:UpdateTools()
        local size=seats and seats.size or 0
        local columns=size==40 and 4 or 2
        local width=math.floor((802-8*(columns-1))/columns)
        local height=size==10 and 60 or seatHeight
        local stride=partyHeader+height*5+partyGap
        local layout=self.layoutSize~=size
        local pending=W.LootHistoryPending()
        local restyle=layout or self.renderMode~=self.mode or self.renderTheme~=W.settings.globalTheme or self.renderFont~=W.fontRevision or self.renderPending~=pending
        self.renderMode=self.mode
        self.layoutSize,self.renderTheme,self.renderFont,self.renderPending=size,W.settings.globalTheme,W.fontRevision,pending
        local move=self.moving
        if move and (not self.hasPlayers or move.team~=teamID or move.raid~=raidID or move.guild~=W.guildKey or
            move.from and (not seats[move.from] or seats[move.from].member~=move.name)) then ResetMove() end
        for party=1,math.max(#self.parties,size/5) do
            local header=self.parties[party] or Header(party)
            header:SetShown(party<=size/5)
            if party<=size/5 then
                local x=((party-1)%columns)*(width+8)
                local y=-math.floor((party-1)/columns)*stride
                if layout then
                    header:ClearAllPoints();header:SetPoint("TOPLEFT",x,y);header:SetSize(width,partyHeader)
                    header.edge:SetHeight(partyHeader+5*height)
                end
                for slot=1,5 do
                    local index=(party-1)*5+slot
                    local cell=self.cells[index] or Cell(index)
                    local row=seats[index]
                    local changed=restyle or cell.record~=(row or false)
                    cell.record=row or false
                    if layout then
                        cell:ClearAllPoints();cell:SetPoint("TOPLEFT",x,y-partyHeader-(slot-1)*height);cell:SetSize(width,height)
                        cell:Show()
                    end
                    if changed then cell.foreground:SetShown(row~=nil);cell.empty:SetShown(not row) end
                    cell.openMark:SetShown(not row and not seats.reserved[index])
                    if not row then
                        cell.empty:SetText(seats.reserved[index] and "Awaiting sync" or "Open seat")
                    end
                    if row then
                        local points=W.LootPoints(teamID,raidID,row.member)
                        local class=MemberClass(row.member)
                        if changed or cell.pointCount~=points or cell.renderClass~=class then
                            cell.pointCount,cell.renderClass=points,class
                            DrawSeat(cell,row,points,class,self)
                            if self.dragging==cell then DrawSeat(self.dragTile,row,points,class,self) end
                        elseif cell.name.IsTruncated and cell.name:IsTruncated() then
                             
                            FitRosterName(cell.name,cell.name:GetWidth())
                        end
                    elseif changed then ClearSeat(cell) end
                end
            end
        end
        if layout then
            for i=size+1,#self.cells do
                local cell=self.cells[i]
                cell.record=nil;cell.matches=false;cell:Hide()
                ClearSeat(cell)
            end
        end
    end
    function grid:UpdateTools()
        local enabled=self:IsShown()
        local active=W.LootRaidActionState()
        local actions=enabled and self.mode=="groups"
        window.edit:SetShown(enabled and not self.moving)
        window.move:SetShown(enabled and self.moving and not self.dragging or false)
        window.invite:SetShown(actions);window.assign:SetShown(actions)
        self:UpdateControls(active)
        window.edit:SetEnabled(not active)
        window.move:SetEnabled(not active and self.hasPlayers)
        window.invite:SetText(active=="invite" and "Stop invites" or "Invite All")
        window.assign:SetText(active=="assign" and "Stop moves" or "Assign Groups")
        window.invite:SetEnabled(self.hasPlayers and active~="assign")
        window.assign:SetEnabled(self.hasPlayers and active~="invite")
    end
    local function Action(action)
        if W.LootRaidActionState()==action then W.CancelLootRaidAction();return end
        if not grid:IsVisible() then return end
        ResetMove()
        local plan,reason,done=W.PrepareLootRaidAction(action,teamID,raidID)
        if not plan then Feedback(window.notice,done,reason);return end
        local function Report(ok,message)
            if ok==nil then Status(message) else Feedback(window.notice,ok,message) end
            grid:UpdateTools()
        end
        Confirm(action=="assign" and "Assign Groups" or "Invite All",plan.message,function()
            if not grid:IsVisible() or grid.mode~="groups" or teamID~=plan.team or raidID~=plan.raid then return end
            ResetMove()
            local started,message=W.StartLootRaidAction(plan,Report)
            if not started then Report(false,message) end
        end)
        grid.confirmAction=confirm.action
    end
    window.edit=C.Button(parent,"Edit roster",150,558,-groupTop,function()
        if not grid:IsVisible() or W.LootRaidActionState() or not W.CanEditLootRoster(teamID,raidID) then return end
        ResetMove();W.ShowLootRoster(teamID,raidID)
    end)
    window.move=C.Button(parent,"Move player",150,558,-groupTop,function()
        if grid.moving then ResetMove() else grid:BeginMove() end
    end)
    window.invite=C.Button(parent,"Invite All",126,540,-footerTop,function() Action("invite") end)
    window.assign=C.Button(parent,"Assign Groups",150,676,-footerTop,function() Action("assign") end,true)
    C.Tooltip(window.edit,"Edit roster","Add or import players, change roles and manage replacements.",nil,window)
    C.Tooltip(window.move,"Move player","Choose a player and then a seat. Occupied seats swap. You can also drag players directly.",nil,window)
    C.Tooltip(window.invite,"Invite All","Invite the whole listed roster, even when searching. Skips yourself, grouped players, known offline players and recent invites.",nil,window)
    C.Tooltip(window.assign,"Assign Groups","Move listed players in your live raid into their saved parties. Unlisted players stay put. Requires raid leader or assistant and no combat.",nil,window)
    function grid:Reset()
        ResetMove()
        self.replyFilter=false
        W.CancelLootRaidAction()
        if confirm and confirm.action==self.confirmAction then confirm:Hide();confirm.action=nil end
        self.confirmAction=false
    end
    grid:HookScript("OnHide",function() grid:Reset() end)
    return grid
end
local function CanReviewRoll()
    local session,roll=W.LootTrackingState()
    return session and roll and not roll.direct and (session.simulation or session.team==teamID and session.raid==raidID)
        and W.CanManageLootGroup(teamID,raidID) and W.LootTrackingValid()
end
local function RecentAwards()
    local results={}
    for _,raid in ipairs(W.LootRaids) do
        local list=W.LootRaidAwards(raid[1],W.player)
        for i=1,math.min(#list,12) do results[#results+1]=list[i] end
    end
    table.sort(results,function(a,b)
        if a.date~=b.date then return a.date>b.date end
        return a.id>b.id
    end)
    for i=#results,13,-1 do results[i]=nil end
    return results
end
local function ChooseLootView(mode)
    if not W.LootLeader() or W.CombatUIBlocked() then return end
    if W.LootRaidActionState() then
        Feedback(window.notice,false,"Wait for the roster action to finish before switching views.")
        return
    end
    C.HideMenu()
    window.grid:Reset()
    window.search:ClearFocus()
    window.notice:SetText("")
    if mode=="mine" then
        if adjust then adjust:Hide() end
        if U.reasonPopup then U.reasonPopup:Hide() end
        for _,profile in ipairs(profiles) do
            if profile:IsShown() and not profile.readOnly then profile:Hide() end
        end
    else
        window.detailsOpen=mode=="details"
        if not window.detailsOpen then window.grid.mode=mode end
    end
    window.lootView=mode=="mine" and "mine" or "manage"
    W.RefreshLootUI()
end
local function BuildWindow()
    window=CreateFrame("Frame","WendigoGamingLootWindow",UIParent,"BackdropTemplate");window:Hide();window:SetSize(850,700)
    C.Backdrop(window,0,0,0,1);W.CreateWindowArtwork(window,616,.2);window.shellChrome={}
    local banner=C.ModuleBanner(window,"onyxia","RAID")
    window.banner=banner
    banner.title:SetWidth(168)
    local header=CreateFrame("Frame",nil,banner)
    header:SetAllPoints();header:EnableMouse(false);window.leaderHeader=header
    window.leaderPanel=CreateFrame("Frame",nil,window);window.leaderPanel:SetAllPoints()
    local content=window.leaderPanel
    local function SelectGroup(team,raid)
        local returning=window.lootView=="mine" or window.unassigned:IsShown()
        if W.LootLeader() then window.lootView="manage" end
        if teamID==team and raidID==raid then
            if returning then W.RefreshLootUI() end
            return
        end
        window.grid:Reset();window.notice:SetText("")
        if adjust then adjust:Hide() end
        if U.reasonPopup then U.reasonPopup:Hide() end
        teamID,raidID=team,raid
        window.list.offset=0;window.rosterOffset=0;window.selectedMember=false;window.roleFilter=false
        if window.search:GetText()~="" then window.search:SetText("") end
        W.RefreshLootUI()
    end
    window.teamChoices={}
    window.detailsOpen=false
    window.grid=RosterGrid(content)
    local function Tab(key,label,icon,tip)
        local tab=banner:AddTab(key,label,icon,function() ChooseLootView(key) end)
        C.Tooltip(tab,label,tip)
        return tab
    end
    window.myRaids=Tab("mine","My raids","INV_Misc_Map_01","Check your next raid, reply to invitations and review your loot.")
    local modes={}
    window.grid.modes=modes
    modes.groups=Tab("groups","Groups","INV_Banner_03","Plan parties, invite the roster and assign groups.")
    modes.attendance=Tab("attendance","Attendance","INV_Misc_PocketWatch_01","See replies and schedule the next raid.")
    modes.loot=Tab("loot","Loot","INV_Misc_Bag_10","Compare +1s, track loot and review the audit log.")
    window.switchView=Tab("details","Player details","INV_Misc_Book_09","Browse players, loot history and adjustments.")
    window.selectGroup=SelectGroup
    window.roleFilter=false
    window.groups=BuildGroups(content)
    window.sortLabel=Text(content,"Sort by",380,-toolsTop-7,54)
    window.sort=Choice(content,210,436,-toolsTop,function() return W.optionChoices.lootRosterSort end,
        function() return W.settings.lootRosterSort end,function(id) W.SetOption("lootRosterSort",id) end)
    window.groupByRole=C.Toggle(content,"Group by role","lootGroupByRole",664,-toolsTop)
    C.Tooltip(window.groupByRole,"Group by main role","Sort within each role, starting with tanks, then healers, ranged DPS and melee DPS.",nil,window)
    window.directory=DirectoryProfile(window)
    window.search=C.Input(content,216,24,-groupTop,100)
    window.personalLabel=Text(content,"My loot",24,-toolsTop-5,334,true)
    C.Search(window.search,"Name, class or role...","Enter a class to see every party. Click a role count to narrow the results.")
    window.nextRaid=false
    window.summary=C.DirectoryLabel(content,"",24,-toolsTop-6,346,"GameFontHighlightSmall")
    window.raidTime=C.StoryText(header,"",260,-39,375,"meta")
    window.list=ScrollList(content,24,-rosterTop,334,rosterHeight,32,function(row,member)
        if not row.name then
             
            local foreground=CreateFrame("Frame",nil,row)
            foreground:SetAllPoints();foreground:EnableMouse(false)
            row.selection=row:CreateTexture(nil,"BACKGROUND")
            row.selection:SetAllPoints();row.selection:SetColorTexture(.44,.20,.08,.44)
            row.stripe=row:CreateTexture(nil,"ARTWORK")
            row.stripe:SetPoint("TOPLEFT");row.stripe:SetPoint("BOTTOMLEFT")
            row.stripe:SetWidth(3);row.stripe:SetColorTexture(1,.77,.39)
            local hover=row:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints()
            hover:SetColorTexture(1,.72,.38,.09)
            row.name=FrameLabel(foreground,"GameFontNormal",true)
            row.name:SetPoint("LEFT",29,0);row.name:SetJustifyH("LEFT")
            row.role=FrameLabel(foreground,"GameFontHighlightSmall")
            row.role:SetPoint("LEFT",177,0);row.role:SetWidth(56);row.role:SetJustifyH("LEFT")
            row.role:SetTextColor(.88,.78,.65)
            row.roleIcon=RoleIcon(foreground,row.name,16)
            row.roleStripe=foreground:CreateTexture(nil,"ARTWORK")
            row.roleStripe:SetPoint("TOPRIGHT",5,-3);row.roleStripe:SetPoint("BOTTOMRIGHT",5,3);row.roleStripe:SetWidth(3)
            row.total=FrameLabel(foreground,"GameFontHighlightSmall",true)
            row.total:SetPoint("LEFT",235,0);row.total:SetWidth(28);row.total:SetJustifyH("RIGHT")
            row.details=C.Button(row,"",26,270,-3,function(self)
                local r=self:GetParent().record;W.ShowLootProfile(teamID,raidID,r.member)
            end)
            row.details:SetSize(26,26)
            C.ButtonIcon(row.details,"popout");C.Tooltip(row.details,"Pop out loot profile","Open a separate window to compare allocations and history with other players.","ANCHOR_LEFT")
            row:EnableMouse(true)
            row:SetScript("OnMouseUp",function(self,button)
                if button=="RightButton" then PlayerActions(row,self.record);return end
                window.selectedMember=self.record.member;W.RefreshLootUI()
            end)
            C.Tooltip(row,function() return W.DisplayName(row.record.member) end,function()
                return RosterTip(row.record.member)..(roleLabels[row.record.role] or "").." · Right-click for actions"
            end,nil,window)
        end
        row.record=member
        local ink=FrameColor(MemberClass(member.member))
        row.name:SetText(W.DisplayName(member.member));FitRosterName(row.name,143)
        row.name:SetTextColor(ink.r,ink.g,ink.b,1)
        SetMainRole(row,member.role,true);RoleStripe(row,member.role)
        local points=W.LootPoints(teamID,raidID,member.member)
        row.total:SetText(W.LootPointsLabel(points))
        if points>0 then row.total:SetTextColor(1,.76,.33) else row.total:SetTextColor(.78,.68,.56) end
        row.details:SetShown(W.CanManageLootGroup(teamID,raidID))
        row.selection:SetShown(window.selectedMember==member.member)
        row.stripe:SetShown(window.selectedMember==member.member)
    end)
    window.list.flatSurface=true
    W.RefreshThemeFrame(window.list)
    RaidPanel(window.list)
    window.selectedMember=false
    window.search:HookScript("OnTextChanged",function(self)
         
        if window.roleFilter and fallbackClassColors[self:GetText():upper():gsub("%s+","")] then
            window.roleFilter=false
        end
        window.list.offset=0;W.RefreshLootUI()
    end)
    window:SetScript("OnHide",function() window.search:ClearFocus();window.grid:Reset() end)
    window.emptyMark=C.EmptyMark(content,"raids");window.emptyMark:SetPoint("TOP",0,-324)
    window.empty=Text(content,"",125,-372,600,true);window.empty:SetJustifyH("CENTER")
    window.emptyAction=C.Button(content,"Clear filters",172,339,-412,function()
        if window.search:GetText()~="" then
            window.roleFilter=false;window.search:ClearFocus();window.search:SetText("")
        elseif window.roleFilter then SetRosterRole(false)
        elseif W.CanEditLootRoster(teamID,raidID) then
            W.ShowLootRoster(teamID,raidID)
        elseif W.LootAdmin() then W.OpenOptions("raids","Teams") end
    end)
    window.tracking=C.Button(content,"Enable loot tracking",216,24,-footerTop,function()
        local session,roll=W.LootTrackingState()
        if session then
            W.ShowLootDrops()
            if roll and (roll.status=="rolling" or roll.status=="pending") then W.ShowLootRolls() end
            return
        end
        local contexts=W.LootTrackingContext()
        if not contexts then Feedback(window.notice,false,"You must be Raid Leader and Master Looter inside an enabled raid.")
        elseif not W.ShowLootEnablePrompt(contexts,teamID,raidID) then
            Feedback(window.notice,false,"Select a group you lead for "..W.LootRaid(contexts[1].raid[1])[2]..".")
        end
    end)
    C.Tooltip(window.tracking,"Loot tracking","Enable tracking as Raid Leader and Master Looter. Open raid loot to add an item by ID or link, run rolls or review session history.")
    window.solo=C.Button(content,"Solo test",140,248,-footerTop,function() local ok,message=W.BeginLootSimulation();Feedback(window.notice,ok,message or "Solo test started.") end)
    C.Tooltip(window.solo,"Solo loot simulator","Try sample drops, editable +1 totals and test rolls without a raid. Simulated awards stay local and never change guild records.")
    window.audit=C.Button(content,"Audit",132,398,-footerTop,function() W.OpenLootAudit(teamID,raidID) end)
    window.schedule=C.Button(content,"Schedule",130,538,-footerTop,function() W.OpenRaidSchedule(teamID,raidID) end)
    C.Tooltip(window.schedule,"Raid schedule",function() return U.RaidScheduleTip(window.nextRaid) end)
    window.review=C.Button(content,"Review roll",146,678,-footerTop,function()
        if CanReviewRoll() then W.ShowLootRolls() end
    end)
    window.notice=Text(content,"",24,-rosterTop-rosterHeight-2,802)
    window.personal=CreateFrame("Frame",nil,window);window.personal:SetAllPoints()
    local personal=window.personal
    local brief=CreateFrame("Frame",nil,banner)
    brief:SetAllPoints();brief:EnableMouse(false);window.personalHeader=brief
    personal.title=C.StoryText(brief,"",242,-12,384)
    personal.summary=C.StoryText(brief,"",242,-36,384,"meta")
    personal.list=ScrollList(personal,24,-C.bannerContentTop,334,260,72,function(row,entry)
        if not row.name then
            row.shade=C.TableShade(row,row.slot,7)
            row.art=row:CreateTexture(nil,"ARTWORK");row.art:SetSize(46,46);row.art:SetPoint("TOPLEFT",8,-13)
            row.name=C.DirectoryLabel(row,"",64,-17,158)
            row.raid=Text(row,"",64,-39,158)
            row.points=Text(row,"",223,-26,40,true);row.points:SetJustifyH("CENTER")
            row.history=C.Button(row,"",26,270,-23,function()
                local r=row.record;W.ShowLootProfile(r.team,r.raid,W.player,true)
            end)
            row.history:SetSize(26,26);C.ButtonIcon(row.history,"popout")
            row.history:ClearAllPoints();row.history:SetPoint("RIGHT",-7,0)
            C.Tooltip(row.history,"Allocations","View your allocations for this raid across teams and numbered groups.")
            C.Tooltip(row,function() return W.LootRaidLabel(row.record.raid) end,function() return row.record.teamName end)
            row:EnableMouse(true);row:SetScript("OnMouseUp",function(self)
                window.selectedTeam,window.selectedGroup=self.record.team,self.record.raid;W.RefreshLootUI()
            end)
        end
        row.record=entry
        C.DirectoryRow(row,entry.team==window.selectedTeam and entry.raid==window.selectedGroup)
        local info=W.LootRaid(entry.raid)
        U.RaidArt(row.art,info)
        row.name:SetText(ShortRaidLabel(entry.raid));row.raid:SetText(entry.teamName.."  ·  "..info[3].."-man")
        row.points:SetText(W.LootPointsLabel(entry.points))
    end,32)
    personal.list.fillRows=true
    personal.list.header.labels={Text(personal.list.header,"RAID GROUPS",16,-9,216),Text(personal.list.header,"+1",243,-9,40)}
    personal.empty=Text(personal,"You have not been added to an active raid team.",44,-C.bannerContentTop-119,294)
    personal.empty:SetWordWrap(true);personal.empty:SetJustifyH("CENTER")
    personal.recent=ScrollList(personal,24,-C.bannerContentTop-271,334,245,50,function(row,r)
        if not row.name then
            row.shade=C.TableShade(row,row.slot,7)
            HistoryIcon(row)
            row.name=C.DirectoryLabel(row,"",4,-8,256)
            row.meta=Text(row,"",4,-29,278)
            row.points=C.DirectoryLabel(row,"",258,-8,36);row.points:SetJustifyH("RIGHT")
            row:EnableMouse(true)
            C.Tooltip(row,"Loot allocation",function()
                return (HistoryItem(row.record)).."\n"..W.LootRaidLabel(row.record.raid).."  ·  "..W.DisplayName(row.record.actor)
            end)
        end
        row.record=r.record
        local inset=SetHistoryItem(row,r)
        HistoryLabel(row.name,inset,4,-8,251);HistoryLabel(row.meta,inset,4,-29,290)
        row.name:SetText((HistoryItem(r)))
        row.meta:SetText(ShortRaidLabel(r.record.raid).."  ·  "..W.DisplayDate("%d %b %Y",r.date))
        row.points:SetText(r.spec=="main" and "+1" or "+0")
    end,32)
    personal.recent.fillRows=true
    Text(personal.recent.header,"RECENT LOOT",16,-9,180)
    Text(personal.recent.header,"All raids",201,-9,116):SetJustifyH("RIGHT")
    personal.noLoot=Text(personal.recent,"",16,-133,302);personal.noLoot:SetJustifyH("CENTER")
    window.lootView=false;window.hadAssignment=false;window.rosterOffset=0
    local unassigned=CreateFrame("Frame",nil,window)
    window.unassigned=unassigned;unassigned:SetAllPoints();unassigned:Hide()
    Text(unassigned,"No raid groups assigned",125,-323,600,true):SetJustifyH("CENTER")
    Text(unassigned,"Ask a Warchief or Chieftain to assign you to a team or numbered raid group.",85,-354,680):SetJustifyH("CENTER")
    U.BuildRaidFrames(window,ShortRaidLabel,SetRosterRole,CanReviewRoll,footerTop)
end
function W.LootResumeLabel()
    if not window or not window.leaderPanel:IsShown() or window.contextGuild~=W.guildKey or window.contextPlayer~=W.player then return end
    local team=W.LootConfig(teamID)
    if not team or not W.LootRaidEnabled(team,raidID) or not W.CanManageLootGroup(teamID,raidID) then return end
    local selected=window.selectedMember
    local focus=selected and W.LootRosterEntry(teamID,raidID,selected) and W.DisplayName(selected)
    return ShortRaidLabel(raidID),team.name.." · "..(focus or "Raid roster")
end
function W.OpenRaidDirectory(team,raid,member,brief)
    if W.LootRaidActionState() or not W.CanViewLootProfile(team,raid,member) or not W.OpenLootWindow() then return end
    if member==W.player then
        window.selectedTeam,window.selectedGroup=team,raid
        if W.LootLeader() then ChooseLootView("mine") else W.RefreshLootUI() end
        local mode=brief and "brief" or "awards"
        if window.directory.mode~=mode then window.directory.mode=mode;W.RefreshLootUI() end
    else
        window.selectGroup(team,raid)
        window.detailsOpen=W.CanEditLootRoster(team,raid)
        window.roleFilter=false;window.search:SetText("");window.selectedMember=member
        W.RefreshLootUI()
    end
    if window.grid:IsVisible() then return end
    local list=window.personal:IsVisible() and window.personal.list or window.list
    for i,r in ipairs(list.items) do
        if r.member==member and r.team==team and r.raid==raid then list.offset=i-1;list:Refresh();break end
    end
end
function W.OpenLootWindow()
    if not W.CanViewLoot() or W.CombatUIBlocked() then return false end
    if not window then BuildWindow() end
    W.AttachModuleWindow("loot",window);window:Show();W.RefreshLootUI();W.RequestLootSync();return true
end
local function OpenPartyRoster(team,raid)
    if not W.CanEditLootRoster(team,raid) or not W.OpenLootWindow() then return end
    if rosterPopup then rosterPopup:Hide() end
    window.selectGroup(team,raid)
    window.grid.mode="groups";window.detailsOpen=false;window.roleFilter=false;window.search:SetText("")
    W.RefreshLootUI()
end
function W.RefreshLootUI(area)
    if refreshing then return end;refreshing=true
    if area=="schedules" then
        if rosterPopup and rosterPopup:IsVisible() then W.RefreshLootRoster() end
        if window and window:IsVisible() then
            RefreshNextRaid()
            U.RefreshRaidBrief(window.directory)
            C.RefreshHelp()
        end
        refreshing=false;return
    end
    W.RetryLootPrompt()
    if window and window:IsVisible() then
        if (window.contextGuild~=W.guildKey or window.contextPlayer~=W.player) then
            window.grid:Reset();window.detailsOpen=false
            window.contextGuild,window.contextPlayer=W.guildKey,W.player
            window.lootView=false;window.hadAssignment=false;window.rosterOffset=0;window.grid.mode="groups"
            teamID,raidID=nil,nil;window.selectedMember=false;window.selectedTeam=false;window.selectedGroup=false
            window.list.offset=0;window.personal.list.offset=0;window.personal.recent.offset=0;window.roleFilter=false;window.search:SetText("")
        end
        if not W.CanViewLoot() then window:Hide()
        else
            local canLead=W.LootLeader()
            local choices,entry,assigned,hasRoster
            if canLead then choices,entry,assigned,hasRoster=DirectoryTeams() end
            if not canLead or window.hadAssignment and not assigned then window.lootView=false end
            window.hadAssignment=assigned==true
            local manage=canLead and window.lootView~="mine" and (assigned or window.lootView=="manage")
            local leader=manage and assigned
            window.leaderHeader:SetShown(leader==true);window.personalHeader:SetShown(not manage)
            window.leaderPanel:SetShown(leader==true);window.personal:SetShown(not manage)
            window.unassigned:SetShown(manage and not assigned or false)
            if not leader then
                window.grid:Navigate(manage and "groups" or "mine",canLead,hasRoster,true)
                window.nextRaid=false
                window.grid:SetLayout(false)
                if window.grid:IsShown() then window.grid:Display(nil) end
                if #window.list.items>0 then
                    window.rosterOffset=window.list.offset
                    window.list:Refresh({})
                end
                if not assigned or not W.CanManageLootGroup(teamID,raidID) then
                    teamID,raidID=nil,nil
                    window.selectedMember=false;window.roleFilter=false;window.detailsOpen=false;window.rosterOffset=0
                    if window.search:GetText()~="" then window.search:SetText("") end
                end
            end
            if manage and not assigned then
                window.banner:SetScene("onyxia")
                window.directory:Hide()
            elseif not leader then
                local entries=W.LootPlayerRaids();local teams,count={},0
                for _,entry in ipairs(entries) do if not teams[entry.team] then teams[entry.team]=true;count=count+1 end end
                window.personal.summary:SetText(W.LootHistoryPending() and "Checking loot history. Totals may change." or count.." team"..(count==1 and "" or "s").." | "..#entries.." raid group"..(#entries==1 and "" or "s"))
                local selected
                for _,entry in ipairs(entries) do
                    if entry.team==window.selectedTeam and entry.raid==window.selectedGroup then selected=entry;break end
                end
                if not selected then
                    local soonest,index
                    for i,entry in ipairs(entries) do
                        local event=W.NextRaid(entry.team,entry.raid)
                        if event and (not soonest or event.start<soonest) then soonest,index=event.start,i end
                    end
                    selected=entries[index or 1]
                    window.personal.list.offset=math.max(0,(index or 1)-window.personal.list.visibleCount)
                end
                window.selectedTeam,window.selectedGroup=selected and selected.team,selected and selected.raid
                local raid=selected and W.LootRaid(selected.raid)
                window.banner:SetScene(raid and raid.base or "onyxia")
                window.personal.title:SetText(raid and selected.teamName.."  ·  "..raid[3].."-man" or "No raid groups assigned")
                local own=selected and W.LootRosterEntry(selected.team,selected.raid,W.player)
                window.directory:Display(window.selectedTeam,window.selectedGroup,selected and W.player,own and own.role,true)
                window.personal.list:Refresh(entries);window.personal.empty:SetShown(#entries==0)
                local recent=RecentAwards()
                window.personal.recent:Refresh(recent)
                window.personal.noLoot:SetText(#recent>0 and "" or W.LootHistoryPending() and "Checking loot history..." or "No loot allocated yet.")
                window.tracking:Hide();window.solo:Hide();window.schedule:Hide()
            else
                local team=entry and entry.team;teamID=team and team.key
                raidID=entry and (entry.selected or entry.firstLed or entry.groups[1] and entry.groups[1][1])
                if window.rosterOffset>0 then window.list.offset=window.rosterOffset;window.rosterOffset=0 end
                local manages=W.CanManageLootGroup(teamID,raidID)
                local running,actionTeam,actionRaid=W.LootRaidActionState()
                if running and (not manages or actionTeam~=teamID or actionRaid~=raidID) then window.grid:Reset() end
                if not manages and not W.LootAdmin() then
                    for _,profile in ipairs(profiles) do
                        if profile.member~=W.player then profile:Hide() end
                    end
                end
                window.teamChoices=choices
                window.search:SetShown(manages);window.personalLabel:SetShown(not manages and raidID~=nil)
                if not manages then
                    window.roleFilter=false;window.search:ClearFocus()
                    if window.search:GetText()~="" then window.search:SetText("") end
                end
                local members=manages and W.LootMembers(teamID,raidID) or {W.LootRosterEntry(teamID,raidID,W.player)}
                local info=W.LootRaid(raidID)
                window.banner:SetScene(info and info.base or "onyxia")
                local raid=manages and info
                local full=raid and not window.detailsOpen or false
                local tab=full and window.grid.mode or info and "details" or "groups"
                window.grid:Navigate(tab,canLead,hasRoster,manages and info~=nil)
                window.groups:Display(entry and entry.groups or {},manages,members,full)
                window.grid:SetLayout(full,team,raidID)
                window.sortLabel:SetShown(manages and not full);window.sort:SetShown(manages and not full);window.groupByRole:SetShown(manages and not full)
                if manages and not full then window.sort:Refresh();window.groupByRole:SetChecked(W.settings.lootGroupByRole) end
                local reordered=window.sortMode~=W.settings.lootRosterSort or window.grouped~=W.settings.lootGroupByRole
                window.sortMode,window.grouped=W.settings.lootRosterSort,W.settings.lootGroupByRole
                local searchWidth=full and 216 or 334
                if window.search:GetWidth()~=searchWidth then
                    window.search:SetWidth(searchWidth)
                    window.search.placeholder:SetWidth(searchWidth-36)
                end
                local query=manages and window.search:GetText():lower():match("^%s*(.-)%s*$") or ""
                local token=query:upper():gsub("%s+","")
                local class=fallbackClassColors[token] and token
                local filterChanged=window.lastQuery~=query or window.lastRole~=window.roleFilter
                window.lastQuery,window.lastRole=query,window.roleFilter
                local filtered,selected={}
                for _,member in ipairs(members) do
                    if (not window.roleFilter or window.roleFilter==member.role) and (query=="" or
                        class and MemberClass(member.member):upper():gsub("%s+","")==class or
                        not class and (W.DisplayName(member.member).." "..MemberClass(member.member).." "..(roleLabels[member.role] or "")):lower():find(query,1,true)) then
                        filtered[#filtered+1]=member
                        if member.member==window.selectedMember then selected=member end
                    end
                end
                if manages and not full then OrderRoster(filtered,window.sortMode,window.grouped) end
                selected=selected or filtered[1]
                window.selectedMember=selected and selected.member or false
                local leavingGrid=window.grid:IsShown() and not full
                local filtering=manages and (window.roleFilter or query~="")
                local matching
                if full and filtering then
                    matching={}
                    for _,member in ipairs(filtered) do matching[member.member]=true end
                end
                local seats=full and W.LootPartySeats(teamID,raidID,members) or nil
                window.grid:Display(seats,matching)
                window.list:SetShown(not full and #filtered>0)
                if full then
                    window.directory:Hide()
                    if #window.list.items>0 then window.list:Refresh({}) end
                else
                    local box=window.list
                    if selected and (leavingGrid or reordered or filterChanged) then
                        for i,m in ipairs(filtered) do
                            if m==selected then
                                if i<=box.offset or i>box.offset+box.visibleCount then
                                    box.offset=math.max(0,i-1-math.floor(box.visibleCount/2))
                                end
                                break
                            end
                        end
                    end
                    window.directory:Display(teamID,raidID,selected and selected.member,selected and selected.role)
                    box:Refresh(filtered)
                end
                local empty=not full and #filtered==0
                window.emptyMark:SetShown(empty);window.empty:SetShown(empty)
                window.emptyAction:SetShown(empty and (manages or W.LootAdmin()))
                if empty then
                    window.empty:SetText(not team and "No raid teams yet" or not raidID and "No raids enabled for this team"
                        or filtering and "No matching raiders" or "No players in this group")
                    window.emptyAction:SetText(filtering and "Clear filters" or manages and "Open roster" or "Manage teams")
                end
                local total=raid and (#members.."/"..raid[3].." players") or ""
                if filtering then total=#filtered.." of "..#members.." players"..(window.roleFilter and "   ·   "..roleLabels[window.roleFilter] or "") end
                local warning
                if seats and next(seats.reserved) then warning="Incomplete roster · Checking for missing players";W.RequestLootSync()
                elseif seats and #members>seats.size then warning="Over capacity · Edit roster to remove extra players"
                elseif W.LootHistoryPending() then warning="Checking loot history. Totals may change." end
                window.summary:SetText(warning or (manages and not filtering and total.."   ·   Main spec +1   /   Off spec +0" or total))
                if full then window.grid:SetStatus(warning or filtering and total or "",warning) end
                local loot=not full or window.grid.mode=="loot"
                window.tracking:SetShown(manages and loot)
                window.audit:SetShown(manages and raidID~=nil and loot)
                window.schedule:SetShown(manages and (not full or window.grid.mode=="attendance") and W.CanEditLootRoster(teamID,raidID))
                RefreshNextRaid()
                window.review:SetShown(loot and CanReviewRoll() or false)
                window.solo:SetShown(not full and (manages or W.LootAdmin()))
                local session=W.LootTrackingState();window.tracking:SetText(session and "Open raid loot" or "Enable loot tracking")
            end
        end
    end
    U.RefreshProfile();refreshing=false
    if window and window:IsVisible() then C.RefreshHelp() end
end
local rosterRowHeight,rosterHeaderHeight=44,32
local swapPopup
local function OpenSwap(slot)
    if W.CombatUIBlocked() or not W.CanEditLootRoster(slot.team,slot.raid) then return end
    if not swapPopup then
        local f=Popup("WendigoGamingLootSwap","Swap player",444,300)
        swapPopup=f
        f.context=Text(f,"",18,-46,408)
        Text(f,"Replacement (guild member or guest)",18,-82,408)
        f.search=C.Input(f,282,18,-104,100)
        f.targetName=false
        f.search:HookScript("OnTextChanged",function() f.targetName=false end)
        C.GuildMemberInput(f.search,function(name) return name~=f.slot.member end)
        C.Tooltip(f.search,"Replacement","Choose a guild member or enter a guest's full character name. They take this spot and its roles in this raid group only.")
        f.target=C.Button(f,"Use target",116,310,-104,function()
            local player=UnitIsPlayer("target")
            local name=W.IsPublic(player) and player and W.UnitName("target")
            if not name then Feedback(f.notice,false,"Target a player first.");return end
            f.search:SetText(W.DisplayName(name));f.targetName=name;f.search:ClearFocus();f.notice:SetText("")
        end)
        f.seconds=W.LootSwapDurations[1][1]
        Text(f,"Duration",18,-151,408)
        f.duration=Choice(f,408,18,-173,function() return W.LootSwapDurations end,
            function() return f.seconds end,function(seconds)
                f.seconds=seconds
                f.start:SetText(seconds=="permanent" and "Replace player" or "Start swap")
                f.notice:SetText(seconds=="permanent" and "The original player will not return automatically." or "")
            end)
        FooterNotice(f,18,-210,408)
        C.Button(f,"Cancel",108,18,-250,function() f:Hide() end)
        f.start=C.Button(f,"Start swap",144,282,-250,function()
            local original,duration=f.slot,f.seconds
            local name=W.Normalize(f.targetName or C.GuildMemberValue(f.search) or f.search:GetText())
            if not name or name==original.member then Feedback(f.notice,false,"Enter a different player's name.");return end
            local function Apply()
                if not f:IsShown() or f.slot~=original or f.seconds~=duration then return end
                if f.guild~=W.guildKey or W.LootRosterEntry(original.team,original.raid,original.member)~=original then
                    Feedback(f.notice,false,"The roster has changed. Reopen this swap.");return
                end
                local ok,message=W.StartLootSwap(original.team,original.raid,original.member,name,duration)
                if ok then f:Hide() else Feedback(f.notice,false,message) end
            end
            if duration=="permanent" then
                Confirm("Permanent swap?","Replace "..W.DisplayName(original.member).." with "..W.DisplayName(name).." in "..W.LootRaidLabel(original.raid).."? Both players keep their loot history and +1s.",Apply)
            else Apply() end
        end,true)
        f:HookScript("OnHide",function() f.search:ClearFocus();C.HideMenu() end)
    end
    local f=swapPopup
    f.slot=slot;f.guild=W.guildKey;f.seconds=W.LootSwapDurations[1][1]
    f.title:SetText("Swap out "..W.DisplayName(slot.member))
    f.context:SetText(W.LootConfig(slot.team).name.." | "..W.LootRaidLabel(slot.raid))
    f.search:SetText("");f.duration:Refresh();f.start:SetText("Start swap");f.notice:SetText("")
    f:Show();f:BringToFront();f.search:SetFocus()
end
local function EnableEditorSort(page)
    local header=page.roster.header
    local order={going=1,tentative=2,declined=3,[""]=4,unavailable=5}
    local keys={
        member=function(r) return r.member end,
        party=function(r) return page.partyNumbers[r.member] or 9 end,
        reply=function(r) return order[page.replies and page.replies[r.member] or ""] or 6 end,
        role=function(r) return roleOrder[r.role] or 5 end,
        offrole=function(r) return roleOrder[r.offrole] or 5 end,
    }
    header.sorters={}
    page.sortKey,page.reverse="member",false
    local function Sorter(key,label,description)
        local b=CreateFrame("Button",nil,header)
        header.sorters[key]=b
        b:SetPoint("LEFT",label,"LEFT",0,0);b:SetHeight(rosterHeaderHeight-2)
        b.arrow=b:CreateTexture(nil,"ARTWORK")
        b.arrow:SetTexture("Interface\\AddOns\\Wendigo\\Media\\SortArrow.tga","CLAMP","CLAMP","LINEAR")
        b.arrow:SetSize(11,8);b.arrow:SetVertexColor(1,.8,.47)
        local hover=b:CreateTexture(nil,"HIGHLIGHT")
        hover:SetAllPoints();hover:SetColorTexture(1,.82,.45,.12)
        local tip="Click again to reverse the order. Sorting leaves party assignments unchanged."
        C.Tooltip(b,"Sort by "..description,key=="reply" and (tip.."\nAccess unverified · "..U.UnverifiedAccessTip) or tip)
        b:SetScript("OnClick",function()
            if not b:IsVisible() or not b:IsEnabled() then return end
            page.reverse=page.sortKey==key and not page.reverse
            page.sortKey=key
            page.roster.offset=0
            C.HideMenu();W.RefreshLootRoster()
        end)
        function b:Display()
            self:SetShown(label:IsShown())
            if not self:IsShown() then return end
            self:SetWidth(label:GetWidth())
            self:SetEnabled(key~="reply" or page.replies~=false)
            local active=page.sortKey==key
            self.arrow:SetShown(active)
            if active then
                local length=label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth() or #label:GetText()*7
                self.arrow:ClearAllPoints()
                self.arrow:SetPoint("LEFT",math.min(math.ceil(length)+6,label:GetWidth()-12),0)
                self.arrow:SetTexCoord(0,1,page.reverse and 0 or 1,page.reverse and 1 or 0)
            end
        end
    end
    Sorter("member",header.labels[1],"player")
    Sorter("role",header.labels[2],"main role")
    Sorter("offrole",header.labels[3],"off role")
    Sorter("party",header.party,"party")
    Sorter("reply",header.reply,"next raid response")
    function page:SortEditor(members)
        local key=keys[self.sortKey]
        local reverse=self.reverse
         
        if #members>1 and (self.sortKey~="member" or reverse) then
            table.sort(members,function(a,b)
                local x,y=key(a),key(b)
                if x==y then return a.member<b.member end
                if reverse then return x>y end
                return x<y
            end)
        end
        for _,b in pairs(header.sorters) do b:Display() end
    end
end

local function MakeRoster(page,width,y,height)
    local mainX,offX,removeX=width-414,width-274,width-134
    local standalone=page==rosterPopup
    local nameWidth,partyX,replyX
    local function Columns()
        local space=mainX-80
        partyX=standalone and width>=790 and math.floor(space*(width>=940 and .45 or .70)) or nil
        replyX=standalone and width>=940 and math.floor(space*.66) or nil
        nameWidth=(partyX or space)-12
    end
    Columns()
    page.rosterGuild=false
    local function SameGuild()
        if page.rosterGuild and page.rosterGuild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen the roster.");return false end
        return true
    end
    if standalone then
        page.banner=C.StoryBand(page,"onyxia",24,-40,width-48,58,.12)
        page.context=C.StoryText(page.banner,"",14,-8,width-230,"title")
        page.counts=C.StoryText(page.banner,"",14,-34,width-230,"meta")
        page.nextDate=C.DirectoryLabel(page,"",0,0,1,"GameFontHighlightSmall")
        page.nextDate:SetJustifyH("RIGHT");page.nextDate:SetWordWrap(false)
    else
        page.counts=Text(page,"",24,y,width-48)
    end
    page.search=C.Input(page,width-274,24,y-30,100)
    C.GuildMemberInput(page.search,W.LootRosterMember)
    C.Search(page.search,"Find a guild member to add...")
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
            row.name=FrameLabel(row,"GameFontNormal",true)
            row.name:SetJustifyH("LEFT")
            row.cover=FrameLabel(row,"GameFontHighlightSmall")
            row.cover:SetPoint("TOPLEFT",6,-24);row.cover:SetJustifyH("LEFT")
            row.cover:SetTextColor(.95,.77,.52)
            row.rule:SetColorTexture(.72,.49,.24,.2)
            if standalone then
                row.party=FrameLabel(row,"GameFontHighlightSmall",true)
                row.party:SetWidth(74);row.party:SetJustifyH("LEFT");row.party:SetTextColor(1,.86,.63)
                row.attendance=FrameLabel(row,"GameFontHighlightSmall",true)
                row.attendance:SetJustifyH("LEFT")
                row.replyIcon=C.ModuleMark(row,"reply_pending",0,0,14)
                row.replyIcon:Hide()
            end
            row.swap=C.Button(row,"Swap",74,mainX-80,-8,function()
                if not SameGuild() then return end
                local r,guild=row.record,W.guildKey
                if not r.swap then OpenSwap(r);return end
                Confirm("End temporary swap?","Restore "..W.DisplayName(r.swap.member).." in place of "..W.DisplayName(r.member).." now?",function()
                    if guild==W.guildKey then Feedback(page.notice,W.EndLootSwap(r.swap)) end
                end)
            end)
            local function RoleChoice(off,x)
                return Choice(row,134,x,-8,function() return W.LootRoles end,function() return off and row.record.offrole or row.record.role end,function(id)
                    if not SameGuild() then return end
                    local r=row.record;local ok,message=W.SaveLootMember(r.team,r.raid,r.member,off and r.role or id,off and id or r.offrole,false);Feedback(page.notice,ok,message)
                end)
            end
            row.role=RoleChoice(false,mainX);row.offrole=RoleChoice(true,offX)
            RosterDropdown(row.role);RosterDropdown(row.offrole)
            row.remove=C.Button(row,"X",48,removeX,-8,function()
                if not SameGuild() then return end
                local r,guild=row.record,W.guildKey;Confirm("Remove from raid team?",W.DisplayName(r.member).." will be removed from this raid roster. Their loot history is retained.",function()
                    if guild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen the roster.");return end
                    local ok,message=W.SaveLootMember(r.team,r.raid,r.member,r.role,r.offrole,true);Feedback(page.notice,ok,message)
                end)
            end)
            C.Destructive(row.remove)
            C.Tooltip(row.remove,"Remove player","Remove this player from the raid roster. Their loot history is retained.")
            C.Tooltip(row.role,"Main role","Role counts use the main role.");C.Tooltip(row.offrole,"Off role","Alternate role for this player.")
            if standalone then
                row.hover=row:CreateTexture(nil,"BACKGROUND",nil,2)
                row.hover:SetAllPoints();row.hover:SetColorTexture(1,.73,.33,.12);row.hover:Hide()
                row:EnableMouse(true)
                local function Enter() row.hover:Show() end
                local function Leave() row.hover:Hide() end
                for _,widget in ipairs({row,row.swap,row.role,row.offrole,row.remove}) do
                    widget:HookScript("OnEnter",Enter);widget:HookScript("OnLeave",Leave)
                end
                row:HookScript("OnHide",Leave)
            end
        end
        local index=page.roster.offset+row.slot
        row.shade:SetColorTexture(1,.77,.42,index%2==0 and .046 or 0)
        local swap=record.swap
        row.name:ClearAllPoints();row.name:SetPoint("LEFT",row,"LEFT",6,swap and 8 or 0)
        row.cover:SetWidth(nameWidth);row.cover:SetShown(swap~=nil)
        local color=FrameColor(MemberClass(record.member))
        row.name:SetText(W.DisplayName(record.member))
        FitRosterName(row.name,nameWidth)
        row.name:SetTextColor(color.r,color.g,color.b,1)
        if standalone then
            row.party:SetShown(partyX~=nil);row.attendance:SetShown(replyX~=nil)
            if partyX then
                row.party:ClearAllPoints();row.party:SetPoint("LEFT",partyX,0)
                local party=page.partyNumbers[record.member]
                row.party:SetText(party and "Party "..party or "Unseated")
            end
            local status=replyX and page.replies and (page.replies[record.member] or "") or nil
            W.UpdateReplyIcon(row.replyIcon,status,true)
            if replyX then
                local inset=status and 20 or 0
                row.replyIcon:ClearAllPoints();row.replyIcon:SetPoint("CENTER",row,"LEFT",replyX+7,0)
                row.attendance:ClearAllPoints();row.attendance:SetPoint("LEFT",replyX+inset,0)
                row.attendance:SetText(U.ReplyNames[status] or "No date")
                FitRosterName(row.attendance,mainX-86-replyX-inset)
                if status=="going" then row.attendance:SetTextColor(.57,.94,.64)
                elseif status=="declined" then row.attendance:SetTextColor(1,.57,.51)
                elseif status=="tentative" then row.attendance:SetTextColor(1,.8,.41)
                else row.attendance:SetTextColor(.83,.76,.68) end
            end
        end
        row.swap:SetText(swap and "End swap" or "Swap")
        if swap then
            local untilText=W.DisplayDate("%d %b %H:%M",swap.expires)
            row.cover:SetText("For "..W.DisplayName(swap.member).." until "..untilText)
            C.Tooltip(row.swap,"Temporary swap",W.DisplayName(swap.member).." returns on "..untilText.." (local time). Click to end early.")
        else
            C.Tooltip(row.swap,"Swap player","Replace this player with a guild member or guest for one night, week, month or permanently.")
        end
        row.role:SetEnabled(not swap);row.offrole:SetEnabled(not swap);row.remove:SetEnabled(not swap)
        for _,column in ipairs({{row.swap,mainX-80},{row.role,mainX},{row.offrole,offX},{row.remove,removeX}}) do
            column[1]:ClearAllPoints();column[1]:SetPoint("TOPLEFT",column[2],-8)
        end
        row.role:Refresh();row.offrole:Refresh()
    end,rosterHeaderHeight)
    local header=page.roster.header;header.labels={}
    page.roster.flatSurface=true;header.flatSurface=true
    W.RefreshThemeFrame(page.roster);W.RefreshThemeFrame(header)
    RaidPanel(page.roster)
    header.band=header:CreateTexture(nil,"BACKGROUND")
    header.band:SetAllPoints();Leather(header.band,true)
    page.roster.slider.isRosterScroll=true
    W.RefreshThemeFrame(page.roster.slider)
    W.TrackThemeWidget(page.roster.slider,"scroll",{thumb=page.roster.thumb,width=10,height=30})
     
    local function PositionLabels()
        for i,column in ipairs({{13,nameWidth},{mainX+7,134},{offX+7,134},{removeX+7,48},{mainX-73,74}}) do
            local label=header.labels[i];label:ClearAllPoints();label:SetPoint("TOPLEFT",column[1],-9);label:SetWidth(column[2])
        end
        if standalone then
            header.party:SetShown(partyX~=nil);header.reply:SetShown(replyX~=nil)
            if partyX then header.party:ClearAllPoints();header.party:SetPoint("TOPLEFT",partyX+7,-9) end
            if replyX then header.reply:ClearAllPoints();header.reply:SetPoint("TOPLEFT",replyX+7,-9) end
        end
    end
    local function ColumnTitle(title)
        local label=FrameLabel(header,"GameFontHighlightSmall",true)
        label:SetText(title);label:SetJustifyH("LEFT");label:SetTextColor(1,.87,.62)
        return label
    end
    for i,title in ipairs({"PLAYER","MAIN ROLE","OFF ROLE","REMOVE","SWAP"}) do
        header.labels[i]=ColumnTitle(title)
    end
    if standalone then
        header.party=ColumnTitle("PARTY");header.party:SetWidth(70)
        header.reply=ColumnTitle("NEXT RAID");header.reply:SetWidth(104)
        page.partyNumbers={}
        page.replies=false
        EnableEditorSort(page)
    end
    header.labels[5]:SetJustifyH("CENTER")
    header.labels[4]:SetJustifyH("CENTER")
    PositionLabels()
    function page:LayoutRoster(newWidth,newHeight)
        width=newWidth;mainX,offX,removeX=width-414,width-274,width-134
        Columns()
        self.banner:SetWidth(width-48)
        self.context:SetWidth(width-230);self.counts:SetWidth(width-230)
        local showDate=width>=940
        local field=showDate and 410 or width-258
        self.search:SetWidth(field);self.search.placeholder:SetWidth(field-36)
        self.add:ClearAllPoints();self.add:SetPoint("TOPLEFT",field+34,y-30)
        self.import:ClearAllPoints();self.import:SetPoint("TOPLEFT",field+124,y-30)
        self.nextDate:SetShown(showDate)
        self.nextDate:ClearAllPoints();self.nextDate:SetPoint("TOPRIGHT",-24,y-36)
        self.nextDate:SetWidth(math.max(1,width-field-270))
        PositionLabels()
        if self.sortKey=="party" and not partyX or self.sortKey=="reply" and not replyX then
            self.sortKey,self.reverse="member",false
            table.sort(self.roster.items,function(a,b) return a.member<b.member end)
        end
        for _,b in pairs(header.sorters) do b:Display() end
        self.roster:SetViewportSize(width-48,newHeight)
    end
end
local function RefreshRoster(page,team,raid)
    local editable=team~=nil and raid~=nil and W.CanEditLootRoster(team.key,raid)
    local members=editable and W.LootMembers(team.key,raid) or {};local counts={tank=0,healer=0,ranged=0,melee=0}
    if page==rosterPopup then
        local seats=editable and W.LootPartySeats(team.key,raid,members)
        page.partyNumbers={}
        for i=1,seats and seats.size or 0 do
            if seats[i] then page.partyNumbers[seats[i].member]=math.ceil(i/5) end
        end
        local event=editable and W.NextRaid(team.key,raid)
        page.replies=select(4,U.AttendanceDetails(event)) or false
        if not event and page.sortKey=="reply" then page.sortKey,page.reverse="member",false end
        page:SortEditor(members)
        page.nextDate:SetText(event and "Next raid   ·   "..W.RaidLocalDay(event.start)..W.DisplayDate("  ·  %H:%M",event.start).." local" or "No raid scheduled")
    end
    for _,r in ipairs(members) do counts[r.role]=counts[r.role]+1 end
    local raidInfo=W.LootRaid(raid)
    local capacity=raidInfo and (#members.."/"..raidInfo[3].."   ·   ") or ""
    local labels={}
    for i,role in ipairs(W.LootRoles) do labels[i]=roleMarks[role[1]]..RoleCount(role,counts[role[1]]) end
    page.counts:SetText(capacity..table.concat(labels,"    "))
    if page==rosterPopup then page.banner:SetScene(raidInfo.base)
    else FitRosterName(page.counts,page.width-280) end
    page.add:SetEnabled(editable);page.import:SetEnabled(editable);page.roster:Refresh(members)
end
local function FitRoster(page)
    local viewport=page.rosterViewport;local box=page.roster
    if not viewport then return end
    local height,scale,viewScale=viewport:GetHeight(),page:GetEffectiveScale(),viewport:GetEffectiveScale()
    if type(height)~="number" or height<=0 or type(scale)~="number" or scale<=0 or type(viewScale)~="number" then return end
    local viewHeight=math.floor(height*viewScale/scale)
    local top,controls,footer=page.rosterTop,78,26
    local chrome=rosterHeaderHeight+12
     
    if page.rosterOnly==true then controls=top end
    local capacity=math.floor((viewHeight-controls-footer-chrome)/rosterRowHeight)
    local rows=math.max(2,math.min(#box.items,capacity))
     
    local remaining=viewHeight-footer-chrome-rows*rosterRowHeight
    local keep=controls
     
    local breaks=top==344 and {118,160,234,274,312,top}
        or top==230 and {118,198,top} or {118,top}
    for _,boundary in ipairs(breaks) do
        if boundary>=controls and boundary<=remaining and boundary<=top then keep=boundary end
    end
    local available=math.max(chrome+rows*rosterRowHeight,viewHeight-keep-footer)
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
    f:LayoutRoster(width,height-220)
    f.range:ClearAllPoints();f.range:SetPoint("BOTTOMLEFT",24,44);f.range:SetWidth(width-450)
    f.fit:ClearAllPoints();f.fit:SetPoint("BOTTOMRIGHT",-290,32)
    f.parties:ClearAllPoints();f.parties:SetPoint("BOTTOMRIGHT",-144,32)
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
    rosterPopup.beforeFit=false;rosterPopup.fit:SetText("Fit to roster")
    rosterPopup:SetSize(width,height);LayoutRosterPopup()
end
function W.ResetLootRosterSize()
    if WendigoGamingDB then WendigoGamingDB.lootRosterSize=nil end
    if rosterPopup then
        if rosterPopup.lootPopupResizing then rosterPopup:StopMovingOrSizing();rosterPopup.lootPopupResizing=false end
        RestoreRosterSize();W.ApplyWindowPreferences()
    end
end
function W.RefreshLootRoster()
    if swapPopup and swapPopup:IsShown() then
        local slot=swapPopup.slot
        if swapPopup.guild~=W.guildKey or not W.CanEditLootRoster(slot.team,slot.raid)
            or W.LootRosterEntry(slot.team,slot.raid,slot.member)~=slot then swapPopup:Hide() end
    end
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
        MakeRoster(rosterPopup,850,-78,440)
        rosterPopup.range=Text(rosterPopup,"",24,-602,660)
        rosterPopup.roster.onRefresh=function(box)
            local total=#box.items
            rosterPopup.range:SetText(total==0 and "No players in this raid group." or string.format("Showing %d–%d of %d players",box.offset+1,math.min(total,box.offset+box.visibleCount),total))
        end
        rosterPopup.fit=C.Button(rosterPopup,"Fit to roster",126,434,-598,function()
            local f=rosterPopup
            if f.lootPopupResizing or W.CombatUIBlocked() then return end
            C.HideMenu()
            if f.beforeFit then
                f:SetHeight(f.beforeFit);f.beforeFit=false
            else
                f.beforeFit=f:GetHeight()
                local height=220+rosterHeaderHeight+12+#f.roster.items*rosterRowHeight
                local screen=UIParent.GetHeight and UIParent:GetHeight()
                if type(screen)=="number" and screen>0 then
                    height=math.min(height,math.floor(screen*UIParent:GetEffectiveScale()/f:GetEffectiveScale())-18)
                end
                f:SetHeight(math.max(420,math.min(1100,height)))
            end
            f.fit:SetText(f.beforeFit and "Restore size" or "Fit to roster")
            LayoutRosterPopup()
        end)
        C.Tooltip(rosterPopup.fit,"Fit to roster","Adjust the height to this roster. Reopening restores your saved size. Drag the resize grip to save a new size.")
        rosterPopup.parties=C.Button(rosterPopup,"Party roster",136,570,-598,function()
            OpenPartyRoster(rosterPopup.team,rosterPopup.raid)
        end)
        C.Tooltip(rosterPopup.parties,"Party roster","View the whole raid, arrange groups and invite players in Raid.")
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
            rosterPopup.beforeFit=false;rosterPopup.fit:SetText("Fit to roster")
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
    rosterPopup.sortKey,rosterPopup.reverse="member",false
    rosterPopup.search:SetText("");rosterPopup.notice:SetText("");rosterPopup.roster.offset=0
    RestoreRosterSize()
    rosterPopup:Show();W.RefreshLootRoster();return true
end
local auditTypes={
    {"all","All entries"},{"award","All allocations"},{"main","Main spec (+1)"},{"off","Off spec (+0)"},
    {"roll","Raid rolls"},{"direct","Direct allocations"},{"manual","Manual allocations"},
    {"move","Transfers"},{"remove","Removals"},{"adjustments","Manual adjustments"},
}
local function MatchesAuditType(r,kind)
    if kind=="all" or kind==r.action then return true end
    if kind=="adjustments" then return r.action~="award" or r.reason:match("^Manual:") end
    if r.action~="award" then return false end
    if kind=="main" or kind=="off" then return r.spec==kind end
    if kind=="manual" then return r.reason:match("^Manual:") end
    if kind=="direct" then return r.reason:match("^Direct allocation") end
    if kind=="roll" then return r.reason:match("^Raid roll:") end
end
local function RefreshAudit(page)
    local team=ResolveTeam(page.team,W.LootAdmin(),true)
    local key=team and team.key
    if page.loadedTeam~=key or page.guild~=W.guildKey then
        page.raid="all";page.player="all";page.list.offset=0;page.related=false
        page.loadedTeam=key;page.guild=W.guildKey
    end
    page.team=key
    local records=team and W.LootAudit(key) or {}
    local recorded,allowed={},{}
    for _,r in ipairs(records) do recorded[r.raid]=true end
    page.raids={{"all","All raids"}}
    if team then
        for _,raid in ipairs(W.LootRaidGroups(team,true)) do
            local id=raid[1]
            if (W.LootRaidEnabled(team,id) or recorded[id]) and W.CanManageLootGroup(key,id) then
                allowed[id]=true
                page.raids[#page.raids+1]={id,raid[2]}
            end
        end
    end
    if page.raid~="all" and not allowed[page.raid] then page.raid="all";page.list.offset=0 end
    local names,owners,visible,chain={},{},{},{}
    page.relatedCounts={}
    for id in pairs(page.transfers) do page.transfers[id]=nil end
     
     
    for i=#records,1,-1 do
        local r=records[i]
        if allowed[r.raid] and (page.raid=="all" or r.raid==page.raid) then
            names[r.member]=true
            TrackOwner(r,owners,page.transfers)
            local origin=r.action=="award" and r.id or r.target
            page.relatedCounts[origin]=(page.relatedCounts[origin] or 0)+1
            if page.related==origin then chain[#chain+1]=r end
            if MatchesAuditType(r,page.entryType) then visible[#visible+1]=r end
        end
    end
    if page.player~="all" and not names[page.player] then page.player="all";page.list.offset=0 end
    page.players={}
    for name in pairs(names) do page.players[#page.players+1]={name,W.DisplayName(name)} end
    table.sort(page.players,function(a,b) return a[2]<b[2] end)
    table.insert(page.players,1,{"all","All players"})
    local list={}
    if #chain==0 then page.related=false end
    if page.related then
         
        list=chain
    else
        for i=#visible,1,-1 do
            local r=visible[i]
            if page.player=="all" or r.member==page.player or page.transfers[r.id]==page.player then list[#list+1]=r end
        end
    end
    page.selector:Refresh();page.raidFilter:Refresh();page.typeFilter:Refresh();page.playerFilter:Refresh()
    page.raidFilter:SetEnabled(not page.related and #page.raids>1)
    page.playerFilter:SetEnabled(not page.related and #page.players>1)
    page.typeFilter:SetEnabled(not page.related);page.selector:SetEnabled(not page.related)
    page.back:SetShown(not not page.related);page.reset:SetShown(not page.related)
    page.reset:SetEnabled(page.raid~="all" or page.entryType~="all" or page.player~="all")
    page.count:SetText(page.related and #list.." related entries  ·  Oldest first" or #list==1 and "1 entry" or #list.." entries")
    page.list:Refresh(list)
    page.empty:SetText(team and "No entries match these filters." or "No raid teams available.")
    page.empty:SetShown(#list==0)
end
function W.OpenLootAudit(team,raid)
    if W.CombatUIBlocked() or not W.CanManageLootGroup(team,raid) then return end
    W.OpenOptions("loot","Audit")
    local page=WendigoGamingOptionsPanel.optionPages["loot:Audit"].body
    page.team, page.loadedTeam, page.guild=team,team,W.guildKey
    page.raid,page.player,page.entryType,page.list.offset,page.related=raid,"all","all",0,false
    RefreshAudit(page)
end
local function BuildAudit(page,width)
    local col=math.floor((width-16)/2)
    local right=24+col+16
    page.raid="all";page.entryType="all";page.player="all"
    page.raids={};page.players={};page.transfers={}
    local function Filter(label,x,y,key,choices)
        Text(page,label,x,y,col)
        return Choice(page,col,x,y-19,choices,function() return page[key] end,function(id)
            page[key]=id;page.list.offset=0;RefreshAudit(page)
        end)
    end
    page.selector=Filter("Team",24,0,"team",function() return TeamChoices(W.LootAdmin(),true) end)
    page.raidFilter=Filter("Raid group",right,0,"raid",function() return page.raids end)
    page.typeFilter=Filter("Entry type",24,-58,"entryType",function() return auditTypes end)
    page.playerFilter=Filter("Player",right,-58,"player",function() return page.players end)
    C.Tooltip(page.playerFilter,"Player","Players with loot records in the selected raids, including past members and guests. Transfers appear for both players.")
    page.count=Text(page,"",24,-124,width-152)
    page.reset=C.Button(page,"Clear filters",132,24+width-132,-116,function()
        page.raid="all";page.entryType="all";page.player="all";page.list.offset=0
        C.HideMenu();RefreshAudit(page)
    end)
    page.back=C.Button(page,"Back to results",132,24+width-132,-116,function()
        page.related=false;page.list.offset=page.previousOffset or 0
        RefreshAudit(page)
    end)
    page.back:Hide()
    page.related=false
    page.list=AuditList(page,24,-152,width,408,page.transfers,function(record)
        if not record or page.related or not W.CanManageLootGroup(record.team,record.raid) then return end
        C.HideMenu()
        page.related=record.action=="award" and record.id or record.target
        page.previousOffset=page.list.offset;page.list.offset=0
        RefreshAudit(page)
    end)
    page.empty=Text(page.list,"",12,-26,width-24);page.empty:SetJustifyH("CENTER")
end
local function LeaderAssignments()
    local list,assignments={},{}
    local shortNames={onyxia="Onyxia",hyjal="Hyjal",barrow="Barrow"}
    if not W.LootAdmin() then return list,assignments end
    for _,r in ipairs(W.LootConfigList()) do
        if r.kind=="leader" and not assignments[r.key] and W.LootExplicitLeader(r.key) then
            list[#list+1]=r.key
            assignments[r.key]={lines={},choices={},details={}}
        end
    end
    table.sort(list)
    if #list==0 then return list,assignments end
    for index,team in ipairs(W.LootTeams(nil,true)) do
        local byLeader={}
        for _,name in ipairs(W.LootDefaultLeaders(team)) do
            if assignments[name] then byLeader[name]={} end
        end
        for _,group in ipairs(W.LootRaidGroups(team)) do
            for _,name in ipairs(W.LootGroupLeaders(team,group[1])) do
                if assignments[name] then
                    local groups=byLeader[name] or {}
                    if groups.base==group.base then
                        groups[#groups]=groups[#groups]..", #"..group.group
                    else
                        groups[#groups+1]=shortNames[group.base].." #"..group.group;groups.base=group.base
                    end
                    byLeader[name]=groups
                    local choices=assignments[name].choices
                    choices[#choices+1]={#choices+1,team.name.."  /  "..ShortRaidLabel(group[1]),team=team.key,raid=group[1],index=index}
                    local details=assignments[name].details
                    details[#details+1]=team.name.."  ·  "..W.LootRaidLabel(group[1])
                end
            end
        end
        for name,groups in pairs(byLeader) do
            local a=assignments[name]
            a.lines[#a.lines+1]=team.name.."  ·  "..(#groups>0 and table.concat(groups,"  /  ") or "Team settings only")
            if #groups==0 then
                a.details[#a.details+1]=team.name.."  ·  Team settings only"
                a.choices[#a.choices+1]={#a.choices+1,team.name.."  /  Team settings",team=team.key,index=index}
            end
        end
    end
    return list,assignments
end
local function BuildLeaderList(leaders,teams,width)
    local function OpenAssignment(row,button)
        if button~="LeftButton" or not W.LootAdmin() then return end
        local choices,member,guild=row.assignments.choices,row.member,W.guildKey
        local function Open(id)
            if guild~=W.guildKey or not W.LootAdmin() or member~=row.member then return end
            local selection=choices[id]
            if selection then
                teams.configTeam,teams.team,teams.raid=selection.team,selection.team,selection.raid
                teams.setupCollapsed=false
                teams.tabOffset=selection.index-1
                teams.roster.offset=0
            end
            leaders.owner.ShowCategory("raids","Teams")
            if teams.rosterViewport then teams.rosterViewport:SetVerticalScroll(0) end
        end
        if #choices>1 then C.Pick(row,choices,nil,Open) else Open(1) end
    end
    leaders.list=ScrollList(leaders,24,-90,width,444,56,function(row,name)
        if not row.label then
            row.label=C.DirectoryLabel(row,"",6,-20,145)
            row.groups=Text(row,"",158,-4,width-304)
            row.groups:SetHeight(48);row.groups:SetWordWrap(true);row.groups:SetJustifyV("MIDDLE")
            row.remove=C.Button(row,"Remove",96,width-138,-15,function()
                local member=row.member
                Confirm("Remove Raid Leader?",W.DisplayName(member).." will lose this additional Raid Leader grant. Team assignments are managed separately.",function() Feedback(leaders.notice,W.SetLootLeader(member,false)) end)
            end)
            C.Destructive(row.remove)
            row:EnableMouse(true);row:SetScript("OnMouseUp",OpenAssignment)
            C.DirectoryRow(row);C.Divider(row,0,-55,width-40,1)
        end
        local assignment=leaders.assignments[name]
        row.member=name;row.assignments=assignment;row.label:SetText(W.DisplayName(name))
        local names=#assignment.lines>0 and table.concat(assignment.lines,"\n") or "No assigned groups"
        row.groups:SetText(names)
        local details=#assignment.details>0 and table.concat(assignment.details,"\n") or names
        C.Tooltip(row,W.DisplayName(name),details.."\n\n"..(#assignment.choices>1 and "Click to choose a raid group." or "Click to open Teams."),nil,leaders.owner)
    end,32)
    local header=leaders.list.header
    header.labels={Text(header,"PLAYER",14,-9,145),Text(header,"TEAM AND RAID GROUPS",166,-9,width-304)}
    leaders.empty=Text(leaders.list,"No additional Raid Leaders.",16,-64,width-32);leaders.empty:SetJustifyH("CENTER")
    leaders.notice=Text(leaders,"",24,-546,width)
end
function W.BuildLootOptions(root,pages,pageWidth)
    local page=pages["raids:Teams"].body;page.width=pageWidth;page.owner=root
    page.rosterTop=344
    optionPages[#optionPages+1]=page
    page.teamTabs={};page.tabOffset=0
    local function SelectTeam(id)
        if page.team==id then return end
        page.team=id;page.raid=nil
        W.RefreshLootOptions()
    end
    local function SelectRaid(id)
        page.raid=id
        W.RefreshLootOptions()
    end
    local function StepTeam(delta)
        local list=W.LootTeams(nil,true)
        local target=list[delta<0 and page.tabOffset or page.tabOffset+4]
        if target then SelectTeam(target.key) end
    end
    page.name=C.Input(page,pageWidth-416,24,0,60)
    C.Search(page.name,"New team name...")
    C.Tooltip(page.name,"New team name","Enter a name and select Create team.")
    page.create=C.Button(page,"Create team",130,pageWidth-382,0,function()
        local ok,id=W.SaveLootTeam(nil,page.name:GetText(),"",0,true);if ok then page.team=id;page.configTeam=id;page.name:SetText("") end;Feedback(page.notice,ok,ok and "Team created." or id);W.RefreshLootOptions()
    end)
    page.rename=C.Button(page,"Rename",104,pageWidth-242,0,function() W.ShowLootTeamRename(page.configTeam) end)
    C.Tooltip(page.rename,"Rename team","Rename the selected team. Rosters and loot records keep their current totals.")
    page.delete=C.Button(page,"Delete",104,pageWidth-128,0,function()
        local team=W.LootConfig(page.configTeam);if not team or not team.enabled then return end
        local key,guild=team.key,W.guildKey
        Confirm("Delete team?","Delete "..team.name.."? It will be removed for everyone. Loot history is retained for auditing.",function()
            if guild~=W.guildKey then Feedback(page.notice,false,"Your guild changed. Reopen Team options.");return end
            local ok,message=W.DeleteLootTeam(key);Feedback(page.notice,ok,ok and "Team deleted." or message)
        end)
    end)
    C.Destructive(page.delete)
    C.Tooltip(page.delete,"Delete team","Remove the team selected in the tabs below for everyone. You will be asked to confirm. Existing loot records are retained.")
    local strip=CreateFrame("Frame",nil,page)
    strip:SetPoint("TOPLEFT",24,-35);strip:SetSize(pageWidth-48,71)
    RaidPanel(strip,33);page.teamStrip=strip
    C.ModuleMark(strip,"raids",10,-8,16)
    page.previous=C.Button(strip,"<",24,pageWidth-108,-4,function() StepTeam(-1) end)
    page.next=C.Button(strip,">",24,pageWidth-78,-4,function() StepTeam(1) end)
    C.Tooltip(page.previous,"Previous teams","Select the previous team.")
    C.Tooltip(page.next,"Next teams","Select the next team.")
    for i=1,3 do
        local tab=C.Button(strip,"",90,34,-4,function(self) SelectTeam(self.teamID) end)
        tab.isRaidLink=true
        page.teamTabs[i]=tab
    end
    page.leaderLabel=C.StoryText(strip,"Default Raid Leaders",10,-46,158,"meta")
    page.leader=LeadersButton(strip,pageWidth-228,172,-39,function() return page.configTeam end)
    RosterDropdown(page.leader)
    page.checks={};page.groupCounts={};page.groupLabels={};page.groupCards={}
    for i,raid in ipairs(W.LootRaids) do
        local step=(pageWidth-48+8)/3
        local x=24+math.floor((i-1)*step)
        local width=math.floor(i*step)-math.floor((i-1)*step)-8
        local card=CreateFrame("Frame",nil,page)
        card:SetSize(width,66);RaidPanel(card,28)
        card.left=x;page.groupCards[i]=card
        local check=CreateFrame("CheckButton",nil,card,"UICheckButtonTemplate")
        check:SetPoint("TOPLEFT",5,-2);check:SetSize(24,24)
        check:SetHitRectInsets(0,30-width,0,0)
        check.label=C.StoryText(check,raid[2].." ("..raid[3].."man)",27,-5,width-38,"meta")
        check.label:SetTextColor(1,.87,.62)
        check:SetScript("OnClick",function(self)
            local t=W.LootConfig(page.configTeam);if not t then return end
            local was=W.LootRaidEnabled(t,raid[1]);local mask=t.mask+(self:GetChecked() and not was and raid[4] or not self:GetChecked() and was and -raid[4] or 0)
            local ok,message=W.SaveLootTeam(t.key,t.name,t.leader,mask,true)
            if not ok then self:SetChecked(was) end
            Feedback(page.notice,ok,ok and "Enabled raids updated." or message)
        end)
        page.checks[i]=check
        page.groupLabels[i]=C.StoryText(card,"Groups",10,-41,54,"meta")
        local count=Choice(card,width-74,66,-34,function()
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
        RosterDropdown(count)
        page.groupCounts[i]=count
    end
    page.selector=Choice(page,pageWidth-48,24,0,function() return TeamChoices(false,true) end,function() return page.team end,SelectTeam)
    page.raids=GroupPicker(page,190,SelectRaid,true)
    page.setupCollapsed=false
    page.toggleSetup=C.Button(page,"Hide setup",126,pageWidth-150,-188,function()
        C.HideMenu();page.name:ClearFocus()
        page.setupCollapsed=not page.setupCollapsed
        if page.rosterViewport then page.rosterViewport:SetVerticalScroll(0) end
        W.RefreshLootOptions()
    end)
    C.Tooltip(page.toggleSetup,"Team setup","Hide setup to give the roster more space. Show setup again to change the team's raid groups.")
    page.noRaids=Text(page,"",24,-248,pageWidth-48)
    page.groupLeaderLabel=Text(page,"Group Raid Leaders",24,-300,154)
    page.groupLeader=LeadersButton(page,pageWidth-204,180,-292,function() return page.team end,function() return page.raid end,true)
    MakeRoster(page,pageWidth,-336,206)
    page.counts:SetWidth(pageWidth-280)
    page.parties=C.Button(page,"Parties",96,pageWidth-246,-328,function() OpenPartyRoster(page.team,page.raid) end)
    C.Tooltip(page.parties,"Party roster","Open this group in Raid to arrange parties, invite members and apply the plan.")
    page.openRoster=C.Button(page,"Open roster",114,pageWidth-142,-328,function() W.ShowLootRoster(page.team,page.raid) end)
    C.Tooltip(page.openRoster,"Open raid roster","Manage this raid group's roster in a separate draggable window. Its position is saved across reloads.")
    local tab=pages["raids:Teams"]
    if root.directory then
        page.raidContext=C.StoryText(root.banner,"",184,-11,pageWidth-374,"meta")
        page.raidContext:Hide()
        function page:ShowRaidScene()
            local raid=W.LootRaid(self.raid)
            root.banner:SetScene(raid and raid.base or "options")
        end
        tab:HookScript("OnShow",function() page.raidContext:Show();page:ShowRaidScene() end)
        tab:HookScript("OnHide",function() page.raidContext:Hide();root.banner:SetScene("options") end)
    else
        page.raidContext=Text(tab,"",112,30,pageWidth-140)
    end
    page.raidContext:SetJustifyH("RIGHT")
    page.rosterViewport=pages["raids:Teams"].scroll or false;page.roster.wheelParent=page.rosterViewport
    if page.rosterViewport then page.rosterViewport:HookScript("OnSizeChanged",function() FitRoster(page) end) end
    page:HookScript("OnShow",function() FitRoster(page) end)
    page.notice=Text(page,"",24,-620,pageWidth-48)
    local leaders=pages["raids:Raid Leaders"].body;leaders.owner=root;leaders.kind="leaders";optionPages[#optionPages+1]=leaders
    local leaderWidth=pageWidth-(root.directory and 48 or 72)
    Text(leaders,"Additional Raid Leaders",24,0,leaderWidth,true)
    leaders.search=C.Input(leaders,leaderWidth-126,24,-42,100)
    C.GuildMemberInput(leaders.search,W.LootEligibleMember)
    C.Search(leaders.search,"Find a raid leader...","Search eligible guild members by name.")
    C.Button(leaders,"Add",110,leaderWidth-86,-42,function()
        local ok,message=W.SetLootLeader(C.GuildMemberValue(leaders.search),true);Feedback(leaders.notice,ok,message)
        if ok then leaders.search:SetText("");C.HideMenu() end
    end)
    BuildLeaderList(leaders,page,leaderWidth)
    leaders.list.wheelParent=pages["raids:Raid Leaders"].scroll or false
    C.Tooltip(leaders.search,"Raid Leader access","Assign leaders under Teams. Default Raid Leaders manage the team and its inherited groups. Group Raid Leaders manage only their assigned groups. Warchief and Chieftain always have access.")
    local audit=pages["loot:Audit"].body;audit.kind="audit";audit.owner=root;optionPages[#optionPages+1]=audit
    BuildAudit(audit,pageWidth-(root.directory and 48 or 72))
    W.BuildRaidSchedules(root,pages["raids:Schedules"].body,pageWidth)
    W.RefreshLootOptions(true)
end
function W.RefreshLootOptions(visibleOnly)
    if refreshingOptions then return end;refreshingOptions=true
    if leaderEditor and leaderEditor:IsShown() then
        local team=W.LootConfig(leaderEditor.team)
        if leaderEditor.guild~=W.guildKey or not W.LootAdmin() or not team or not team.enabled
            or leaderEditor.raid and not W.LootRaidEnabled(team,leaderEditor.raid) then
            C.HideMenu();leaderEditor:Hide()
        end
    end
    if renamePopup and renamePopup:IsShown() and (renamePopup.guild~=W.guildKey or not W.CanConfigureLootTeam(renamePopup.team)) then renamePopup:Hide() end
    local seen={}
    local leaderList,leaderAssignments
    for _,page in ipairs(optionPages) do
        if not seen[page.owner] then seen[page.owner]=true;if type(page.owner.RefreshLootAccess)=="function" then page.owner.RefreshLootAccess() end end
        if visibleOnly==true and not page:IsVisible() then
             
        elseif page.kind=="leaders" then
            if not leaderList then leaderList,leaderAssignments=LeaderAssignments() end
            page.assignments=leaderAssignments
            page.list:Refresh(leaderList);page.empty:SetShown(#leaderList==0)
        elseif page.kind=="audit" then
            RefreshAudit(page)
        else
            local admin=W.LootAdmin();local team=ResolveTeam(page.team,admin,true)
            local raidID=ResolveRosterRaid(team,page.raid)
            local key=team and team.key
            if page.renderedTeam~=key or page.renderedRaid~=raidID then
                if page:IsVisible() then C.HideMenu() end
                page.roster.offset=0
                page.search:ClearFocus();page.search:SetText("");page.notice:SetText("")
                page.renderedTeam,page.renderedRaid=key,raidID
            end
            page.team,page.configTeam,page.raid=key,key,raidID
            page.raidContext:SetText(raidID and (team.name.."  /  "..ShortRaidLabel(raidID)) or "")
            if page.owner.directory and page:IsVisible() then page:ShowRaidScene() end
            local configured=team
            local configure=admin or W.CanConfigureLootTeam(key)
            local function Position(control,y,x) control:ClearAllPoints();control:SetPoint("TOPLEFT",x or 24,y) end
            if not raidID or not configure then page.setupCollapsed=false end
            local showSetup=configure and not page.setupCollapsed
            local adminSetup=admin and showSetup
            page.rosterOnly=not showSetup
            local tabY=adminSetup and -188 or showSetup and -118 or -40
            local countsY=tabY-(adminSetup and 88 or 44)
            page.rosterTop=68-countsY
            page.selector:SetShown(not admin and team~=nil)
            page.selector:SetWidth(page.width-(showSetup and 162 or 48))
            page.selector.label:SetWidth(page.selector:GetWidth()-34)
            Position(page.counts,countsY);Position(page.search,countsY-30)
            local rightInset=24
            Position(page.parties,countsY+8,page.width-rightInset-218)
            Position(page.openRoster,countsY+8,page.width-rightInset-114)
            page.parties:SetEnabled(raidID~=nil)
            page.openRoster:SetEnabled(raidID~=nil)
            Position(page.add,countsY-30,page.width-rightInset-200);Position(page.import,countsY-30,page.width-rightInset-110)
            page.search:SetWidth(page.width-258)
            Position(page.roster,-page.rosterTop);Position(page.notice,-page.rosterTop-216)
            Position(page.raids,tabY)
            Position(page.toggleSetup,tabY,page.width-150)
            page.toggleSetup:SetShown(configure and raidID~=nil)
            page.toggleSetup:SetText(page.setupCollapsed and "Show setup" or "Hide setup")
            Position(page.noRaids,not admin and not team and -8 or tabY-8);page.noRaids:SetShown(not raidID)
            page.noRaids:SetText(not team and (admin and "No teams available." or "You have no team or raid group assignments.") or team.mask==0 and "Select a raid above to start building the roster." or "No raid groups assigned to you.")
            for _,control in ipairs({page.counts,page.parties,page.openRoster,page.search,page.add,page.import,page.roster}) do control:SetShown(raidID~=nil) end
            for _,control in ipairs({page.name,page.create,page.delete,page.leaderLabel,page.leader}) do control:SetShown(adminSetup) end
            page.teamStrip:SetShown(admin)
            page.teamStrip:SetHeight(adminSetup and 71 or 35)
            Position(page.teamStrip,adminSetup and -35 or 0)
            Position(page.rename,0,admin and page.width-242 or page.width-128)
            page.rename:SetShown(showSetup);page.rename:SetEnabled(configure and configured~=nil);page.delete:SetEnabled(admin and configured~=nil)
            page.groupLeaderLabel:SetShown(adminSetup);page.groupLeader:SetShown(adminSetup);page.groupLeader:SetEnabled(raidID~=nil)
            Position(page.groupLeaderLabel,tabY-50)
            Position(page.groupLeader,tabY-44,196)
            page.groupLeader:SetWidth(page.width-220)
            page.groupLeader.label:SetWidth(page.groupLeader:GetWidth()-34)
            if adminSetup then page.groupLeader:Refresh() end
            for i,count in ipairs(page.groupCounts) do
                local raid,check,label=W.LootRaids[i],page.checks[i],page.groupLabels[i]
                local card=page.groupCards[i]
                local y=admin and -114 or -36
                card:SetShown(showSetup)
                Position(card,y,card.left)
                local enabled=W.LootRaidEnabled(configured,raid[1])
                check:SetShown(showSetup);check:SetChecked(enabled)
                check:SetEnabled(configure and W.CanChangeLootGroups(configured,raid[1],not enabled,W.LootGroupCount(configured,raid[1])))
                count:SetShown(showSetup);label:SetShown(showSetup);count:Refresh()
                count:SetEnabled(configure and W.LootRaidEnabled(configured,raid[1]) and raid[3]<40)
            end
            local teams=admin and W.LootTeams(nil,true) or {}
            local selected=1
            for i,t in ipairs(teams) do if t.key==key then selected=i;break end end
            page.tabOffset=math.max(0,math.min(#teams-3,math.max(selected-3,math.min(page.tabOffset,selected-1))))
            page.previous:SetShown(#teams>3);page.next:SetShown(#teams>3)
            page.previous:SetEnabled(page.tabOffset>0);page.next:SetEnabled(page.tabOffset+3<#teams)
            local tabX=34
            local tabLimit=math.floor((page.width-48-tabX-(#teams>3 and 68 or 8))/math.max(1,math.min(#teams,3)))
            for i,tab in ipairs(page.teamTabs) do
                local t=teams[page.tabOffset+i]
                tab:SetShown(t~=nil)
                if t then
                    tab.teamID=t.key;tab:SetText(t.name)
                    local length=tab.label.GetUnboundedStringWidth and tab.label:GetUnboundedStringWidth() or tab.label:GetStringWidth()
                    local width=math.min(tabLimit,math.max(84,math.ceil(length and length>0 and length or #t.name*8)+26))
                    tab:SetWidth(width);tab.label:SetWidth(width-14)
                    Position(tab,-4,tabX);tabX=tabX+width
                    C.SelectButton(tab,t.key==key)
                    C.Tooltip(tab,t.name,"Manage this team's raids and rosters.")
                end
            end
            local groups={}
            for _,raid in ipairs(W.LootRaidGroups(team)) do
                if W.CanEditLootRoster(team.key,raid[1]) then groups[#groups+1]=raid end
            end
            if admin then page.leader:Refresh() else page.selector:Refresh() end
            page.raids:DisplayGroups(groups,raidID,key)
            RefreshRoster(page,team,raidID);FitRoster(page)
        end
    end
    W.RefreshRaidSchedules()
    refreshingOptions=false
    W.RefreshLootImport()
    W.RefreshLootRoster()
end
function W.LootEnablePromptShown()
    return enablePopup and enablePopup:IsShown()
end
function W.HideLootEnablePrompt()
    if enablePopup then enablePopup:Hide() end
end
local function TrackingGroup(contexts,team,raid)
    for _,c in ipairs(contexts or {}) do
        if c.team.key==team and c.raid[1]==raid then return c end
    end
end
local function ConfirmTracking()
    if W.CombatUIBlocked() or W.LootTrackingState() or not W.LootEnablePromptShown() then return end
    local p=enablePopup
    local contexts=W.LootTrackingContext()
    if not contexts or p.guild~=W.guildKey or p.player~=W.player then p:Hide();return end
    local current
    if p.manual then current=TrackingGroup(contexts,p.team,p.raid)
    else current=W.MatchLootTrackingGroup(contexts) end
    if not current or current.team.key~=p.team or current.raid[1]~=p.raid or current.team.name~=p.teamName then
        W.ShowLootEnablePrompt(contexts)
        Feedback(p.notice,false,"Raid changed. Check the group before enabling.")
        return
    end
    local ok,message=W.EnableLootTracking(p.team,p.raid)
    if ok then p:Hide();W.CaptureLootDrops() else Feedback(p.notice,false,message) end
end
function W.ShowLootEnablePrompt(contexts,team,raid,refresh)
    if W.CombatUIBlocked() or W.LootTrackingState() or not contexts or #contexts==0 then return false end
    if refresh and W.LootEnablePromptShown() then
        local p=enablePopup
        if p.manual and TrackingGroup(contexts,p.team,p.raid) then return true end
         
         
        if p.enable:IsMouseOver() or p.open:IsMouseOver() then return true end
    end
    local context,reason
    if team then
        context=TrackingGroup(contexts,team,raid)
        if not context then return false end
        reason="Selected in Raid"
    else context,reason=W.MatchLootTrackingGroup(contexts) end
    if not enablePopup then
        enablePopup=Popup("WendigoGamingLootEnable","Enable loot tracking?",396,184)
        local p=enablePopup
        p.group=C.DirectoryLabel(p,"",16,-46,364,"GameFontNormalLarge")
        p.instance=C.DirectoryLabel(p,"",16,-70,364)
        p.reason=Text(p,"",16,-93,364)
        p.cancel=C.Button(p,"Not now",102,16,-122,W.HideLootEnablePrompt)
        p.open=C.Button(p,"Open Raid",116,129,-122,function()
            p:Hide()
            local choices=W.LootTrackingContext()
            if not choices or not W.OpenLootWindow() then return end
            local selected=TrackingGroup(choices,p.team,p.raid) or TrackingGroup(choices,teamID,raidID) or choices[1]
            window.selectGroup(selected.team.key,selected.raid[1])
            Feedback(window.notice,true,"Select the correct group, then click Enable loot tracking.")
        end)
        C.Tooltip(p.open,"Choose a different group","Open your rosters and click Enable loot tracking on the group you want.")
        p.enable=C.Button(p,"Enable",124,256,-122,ConfirmTracking,true)
    end
    local p=enablePopup
    local changed=refresh and p.team and (not context or context.team.key~=p.team or context.raid[1]~=p.raid)
    p.player,p.guild,p.manual=W.player,W.guildKey,team~=nil
    p.team,p.raid=context and context.team.key or false,context and context.raid[1] or false
    p.teamName=context and context.team.name or false
    p.group:SetText(p.teamName or "Choose a raid group")
    p.instance:SetText(context and W.LootRaidLabel(p.raid) or W.LootRaid(contexts[1].raid[1])[2])
    p.reason:SetText(reason)
    if changed then Feedback(p.notice,false,"Raid changed. Check the group before enabling.")
    elseif not refresh then p.notice:SetText("") end
    p.enable:SetShown(context~=nil);p.open:SetShown(not p.manual and #contexts>1)
    p.open:ClearAllPoints();p.open:SetPoint("TOPLEFT",context and 129 or 264,-122)
    W.MarkLootPromptShown(contexts)
    if not p:IsShown() then p:Show() end
    return true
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
        rollPopup.explanation=Text(rollPopup,"",16,-88,388)
        rollPopup.explanation:SetWordWrap(true);rollPopup.explanation:SetHeight(36)
        rollPopup.list=ScrollList(rollPopup,16,-128,388,132,24,function(row,entry)
            if not row.label then row.label=Text(row,"",2,-3,336) end
            if row.hasColumns~=true then
                row.hasColumns=true;row.label:SetWidth(180)
                row.prior=Text(row,"",184,-3,76);row.value=Text(row,"",264,-3,76)
                row.value:SetJustifyH("RIGHT")
            end
            row.label:SetText(W.DisplayName(entry.name))
            row.prior:SetText("Prior +"..entry.points);row.value:SetText("Roll "..entry.roll)
            C.DirectoryRow(row,entry.winner==true)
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
    if session then W.HideLootEnablePrompt() end
    local testing=session and session.simulation==true
    if window then window.review:SetShown((not window.grid.full or window.grid.mode=="loot") and CanReviewRoll() or false) end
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
        rollPopup.explanation:SetShown(not roll.direct)
        local winner=roll.winner
        local text=roll.tied and "Tie-break · Only tied players may reroll." or "Lowest +1 total first, then highest roll."
        if not roll.direct and winner and roll.rolls[winner] and (roll.status=="pending" or roll.status=="done") then
            local low=roll.eligible[winner]
            local higher
            for _,entry in ipairs(list) do
                entry.winner=entry.name==winner
                if entry.points>low and entry.roll>roll.rolls[winner] and (not higher or entry.roll>higher.roll) then higher=entry end
            end
            text="Best roll at +"..low..": "..roll.rolls[winner]..". "..(roll.spec=="main" and "Main spec +1" or "Off spec +0")
            if higher then text=text.."\n"..W.DisplayName(higher.name).." rolled "..higher.roll.." at +"..higher.points.."." end
        end
        rollPopup.explanation:SetText(text)
        rollPopup.award:SetText(roll.review and "Confirm award" or "Award item")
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
