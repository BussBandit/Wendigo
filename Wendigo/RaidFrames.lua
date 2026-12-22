local _,W=...
local C,U=W.UIComponents,W.LootUI

local function Place(widget,x,y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT",x,y)
end

local function HeaderChoice(parent,kind,maxWidth,click)
    local button=CreateFrame("Button",nil,parent)
    button:SetHeight(28)
    button.label=C.StoryText(button,"",0,0,maxWidth,kind)
    button.label:ClearAllPoints();button.label:SetPoint("LEFT")
    local arrow=button:CreateTexture(nil,"ARTWORK")
    arrow:SetTexture("Interface\\AddOns\\Wendigo\\Media\\SortArrow.tga","CLAMP","CLAMP","LINEAR")
    arrow:SetSize(11,8);arrow:SetPoint("RIGHT",-1,0);arrow:SetVertexColor(1,.8,.47)
    local line=button:CreateTexture(nil,"HIGHLIGHT")
    line:SetPoint("BOTTOMLEFT");line:SetPoint("BOTTOMRIGHT");line:SetHeight(1)
    line:SetColorTexture(1,.8,.47,.85)
    button:SetScript("OnClick",click)
    function button:Display(text)
        if self.titleText==text and self.revision==W.fontRevision then return end
        self.titleText,self.revision=text,W.fontRevision
        local label=self.label
        label:SetWidth(maxWidth);label:SetText(text)
        local length=label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth()
        local width=math.min(maxWidth,math.ceil(length and length>0 and length or #text*8)+3)
        label:SetWidth(width);self:SetWidth(width+19)
    end
    return button
end

local function AttendanceFilters(grid,win,footer)
    local y=U.gridTop-footer
    grid.attendance=C.DirectoryLabel(grid,"No raid scheduled. Set a date to collect replies.",0,y-6,650,"GameFontHighlightSmall")
    grid.replies={}
    grid.replyFilter=false
    local x=0
    local function Filter(status,title,width)
        local b=CreateFrame("Button",nil,grid)
        b:SetPoint("TOPLEFT",x,y);b:SetSize(width,25);b:Hide()
        grid.replies[status]=b
        x=x+width+5
        local access=status=="unavailable"
        local left=access and 10 or 23
        if access then
            C.Divider(b,0,-4,1,17)
        else
            b.icon=C.ModuleMark(b,"reply_pending",3,-5,15)
        end
        b.label=C.DirectoryLabel(b,"",left,-6,width-left-2,"GameFontHighlightSmall")
        b.label:SetWordWrap(false)
        b.active=b:CreateTexture(nil,"BACKGROUND")
        b.active:SetAllPoints();W.ThemeColor(b.active,"SetColorTexture","crimson",.20)
        local hover=b:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints()
        W.ThemeColor(hover,"SetColorTexture","muted",.14)
        C.Tooltip(b,function(owner) return owner.label:GetText() end,function()
            return (access and U.UnverifiedAccessTip.."\n" or "").."Highlight matching seats within your current search. Click again to clear."
        end,nil,win)
        b:SetScript("OnClick",function()
            if not b:IsVisible() or grid.moving or not W.CanEditLootRoster(grid.teamID,grid.raidID) then return end
            grid.replyFilter=grid.replyFilter~=status and status or false
            W.RefreshLootUI("schedules")
        end)
        function b:Display(counts)
            self:SetShown(counts and (not access or counts.unavailable>0) or false)
            if not self:IsShown() then return end
            self.active:SetShown(grid.replyFilter==status)
            if not access then W.UpdateReplyIcon(self.icon,status,false) end
            self.label:SetText(access and U.AccessSummary(counts.unavailable) or counts[status].." "..title)
        end
    end
    Filter("going","going",80)
    Filter("tentative","tentative",100)
    Filter("declined","declined",98)
    Filter("","awaiting reply",132)
    Filter("unavailable",nil,234)
    function grid:ShowReplies(event,counts)
        local show=self.mode=="attendance"
        if not show or not event or self.replyGroup~=event.id or self.replyStart~=event.start
            or self.replyFilter=="unavailable" and counts.unavailable==0 then self.replyFilter=false end
        self.replyGroup,self.replyStart=event and event.id,event and event.start
        self.attendance:SetShown(show and not event)
        for _,b in pairs(self.replies) do b:Display(show and counts) end
    end
end

function U.BuildRaidFrames(win,raidLabel,filterRole,canReview,footer)
    local grid,banner=win.grid,win.banner
    local header=win.leaderHeader
    header.ignoreThemeText=true
    C.ModuleMark(header,"calendar",242,-39,12)
    grid.full=false
    local function Available(anchor)
        if not header:IsVisible() or grid.moving or W.LootRaidActionState() or W.CombatUIBlocked() then return false end
        if anchor==grid.more then return grid:IsVisible() and W.CanEditLootRoster(grid.teamID,grid.raidID) end
        return W.LootLeader()
    end
     
    local function Pick(anchor,choices,selected,apply)
        if not Available(anchor) then return end
        local team,raid,guild,mode=grid.teamID,grid.raidID,W.guildKey,banner.activeTab
        C.Pick(anchor,choices,selected,function(choice)
            if guild==W.guildKey and team==grid.teamID and raid==grid.raidID and mode==banner.activeTab and Available(anchor) then
                apply(choice)
            end
        end)
    end
    grid.teamPicker=HeaderChoice(header,nil,145,function(self)
        Pick(self,win.teamChoices,grid.teamID,function(id)
            if grid.teamID==id then return end
            for _,choice in ipairs(win.teamChoices) do
                if choice[1]==id then win.selectGroup(id,nil);return end
            end
        end)
    end)
    Place(grid.teamPicker,242,-6)
    local divider=header:CreateTexture(nil,"ARTWORK")
    divider:SetSize(1,16);divider:SetPoint("LEFT",grid.teamPicker,"RIGHT",8,0)
    divider:SetColorTexture(1,.78,.46,.5)
    grid.raidPicker=HeaderChoice(header,nil,190,function(self)
        local choices={}
        for _,raid in ipairs(win.groups.entries) do choices[#choices+1]={raid[1],raidLabel(raid[1])} end
        Pick(self,choices,grid.raidID,function(id)
            for _,group in ipairs(win.groups.entries) do
                if group[1]==id then win.selectGroup(grid.teamID,id);return end
            end
        end)
    end)
    grid.raidPicker:SetPoint("LEFT",divider,"RIGHT",10,0)
    C.Tooltip(grid.teamPicker,"Raid team",function() return grid.teamPicker.label:GetText() end)
    C.Tooltip(grid.raidPicker,"Raid group",function() return grid.raidPicker.label:GetText() end)

    local toolbar=U.gridTop-C.bannerContentTop
    grid.more=C.Button(grid,"More",110,692,toolbar,function(self)
        local choices={}
        local function Add(button)
            if button:IsEnabled() then choices[#choices+1]={button,button:GetText()} end
        end
        Add(win.move)
        if grid.mode~="attendance" then Add(win.schedule) end
        if grid.mode~="loot" then
            Add(win.audit);Add(win.tracking)
            if canReview() then Add(win.review) end
        end
        Add(win.solo)
        Pick(self,choices,nil,function(button)
            if button:IsEnabled() then button:GetScript("OnClick")(button) end
        end)
    end)
    C.Tooltip(grid.more,"More raid actions","Move players and access scheduling and loot tools.")
    grid.clearRole=C.Button(grid,"Clear role",92,434,toolbar,function() filterRole(false) end)
    grid.status=C.DirectoryLabel(grid,"",226,toolbar-6,300,"GameFontHighlightSmall")
    grid.status:SetWordWrap(false)
    AttendanceFilters(grid,win,footer)
    grid.lootHint=C.DirectoryLabel(grid,"Main spec +1   /   Off spec +0",0,U.gridTop-footer-6,270,"GameFontHighlightSmall")
    function grid:SetStatus(text,warning)
        self.statusText,self.warning=text,warning or false
        self.status:SetText(text)
        self.status:SetWidth(win.roleFilter and 200 or 300)
        self.status:SetShown(not self.moving)
    end
    function grid:UpdateTabs(active)
        for _,tab in ipairs(banner.tabs) do
            local enabled=not active and not tab.selected and (tab==win.myRaids or self.canNavigate)
            if tab:IsEnabled()~=enabled then tab:SetEnabled(enabled) end
        end
    end
    function grid:Navigate(key,canLead,hasRoster,canNavigate)
        local count=canLead and (hasRoster and #banner.tabs or 2) or 0
        if banner.tabCount~=count then
            banner.tabCount=count
            for i,tab in ipairs(banner.tabs) do tab:SetShown(i<=count) end
            banner:LayoutTabs()
        end
        self.canNavigate=canNavigate
        banner:SelectTab(key)
        if not header:IsShown() then self:UpdateTabs(false) end
    end
    function grid:UpdateControls(active)
        local ready=not active and not self.moving
        self.more:SetEnabled(ready)
        self.teamPicker:SetEnabled(ready);self.raidPicker:SetEnabled(ready)
        self:UpdateTabs(active)
        self.clearRole:SetShown(win.roleFilter and not self.moving or false)
        self.status:SetShown(not self.moving)
        self.lootHint:SetShown(self.mode=="loot")
    end

    function grid:SetLayout(full,team,raid)
        if self.full~=full or self.teamID~=(team and team.key) or self.raidID~=raid then C.HideMenu() end
        self.teamID,self.raidID=team and team.key,raid
        self.teamPicker:SetShown(team~=nil)
        self.raidPicker:SetShown(raid~=nil)
        divider:SetShown(raid~=nil)
        if team then
            self.teamPicker:Display(team.name)
            if raid then self.raidPicker:Display(raidLabel(raid)) end
        end
        win.summary:SetShown(not full)
        if full==self.full then return end
        self.full=full
        if full then
            Place(win.schedule,696,-footer)
            Place(win.audit,470,-footer)
            Place(win.tracking,610,-footer)
            Place(win.review,316,-footer)
        else
            Place(win.schedule,538,-footer)
            Place(win.audit,398,-footer)
            Place(win.tracking,24,-footer)
            Place(win.review,678,-footer)
        end
    end
end
