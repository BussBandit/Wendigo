local _,W=...
local C,P,U=W.UIComponents,W.PvP,W.LootUI
local home,wake
local replyNames={going="Going",tentative="Tentative",declined="Declined",bench="Bench"}
local function WakeAt(stamp)
    if wake and wake.stamp==stamp then return end
    if wake and wake.timer then wake.timer:Cancel() end
    wake=nil
    if not stamp then return end
    local ticket={stamp=stamp}
    wake=ticket
    local function Tick()
        if ticket~=wake then return end
        wake=nil
        W.RefreshHomeAgenda(nil,"pvp")
    end
    local delay=math.max(1,stamp-GetServerTime()+.5)
    if C_Timer.NewTimer then ticket.timer=C_Timer.NewTimer(delay,Tick) else C_Timer.After(delay,Tick) end
end

local function Open(card)
    if not card:IsVisible() or card.guild~=W.guildKey or card.player~=W.player or W.CombatUIBlocked() then return end
    local event=card.event
    if not card.raid then
        if not event or P.Event(event.id) then W.OpenPvPEvent(event and event.id or nil)
        else W.RefreshHomeAgenda() end
        return
    end
    if not event or not W.CanRaidRespond(event.id,event.start) then W.RefreshHomeAgenda();return end
    W.OpenRaidDirectory(event.team,event.raid,W.player,true)
end
local function Anchor(frame,target,point,x,y)
    frame:ClearAllPoints();frame:SetPoint(point,target,point,x,y)
end
local function BuildReplies(card)
    card.buttons={}
    local function Valid() return card.guild==W.guildKey and card.player==W.player end
    local function Failed(message)
        W.RefreshHomeAgenda(nil,"raids")
        C.Feedback(card.info,message,"error")
    end
    for i,choice in ipairs(U.ReplyChoices) do
        local status=choice[1]
        local button=C.Button(card.body,"",30,0,0)
        U.BindRaidReply(button,card,status,Valid,Failed)
        Anchor(button,card.body,"RIGHT",-79+(i-1)*34,0)
        button.icon=C.ModuleMark(button,"reply_"..status,0,0,16)
        Anchor(button.icon,button,"CENTER",0,0)
        W.UpdateReplyIcon(button.icon,status,true)
        button.indicator=button:CreateTexture(nil,"OVERLAY")
        button.indicator:SetPoint("BOTTOM",0,2);button.indicator:SetSize(18,2)
        button.indicator:SetColorTexture(1,.87,.55,1);button.indicator:Hide()
        C.Tooltip(button,status=="declined" and "Can't Make It" or choice[2],function()
            if card.compact==true and card.event then return card.fullTitle.."\n"..card.info:GetText() end
            return button.selected and "Selected. Click again to clear your reply." or "Reply for this raid date."
        end,nil,card.compact==true and home or nil)
        card.buttons[status]=button
    end
end
local function NewPendingRaid(index,width)
    local row=CreateFrame("Button",nil,home)
    row.raid,row.compact,row.body=true,true,row
    row:SetSize(width,40)
    C.TableShade(row,index);C.DirectoryRow(row)
    row.title=C.DirectoryLabel(row,"",6,-5,width-120)
    row.info=C.DirectoryLabel(row,"",6,-22,width-120,"GameFontHighlightSmall")
    row:SetScript("OnClick",function() Open(row) end)
    C.Tooltip(row,function() return row.fullTitle end,function()
        return row.info:GetText().."\nClick for your raid brief."
    end,nil,home)
    BuildReplies(row)
    return row
end
local function ShowPendingRaids(self,top,x,width)
     
     
    local card,rows=self.raidCard,self.pendingRows
    local shown=0
    if top then
        Anchor(self.pendingTitle,self,"TOPLEFT",x,-top)
        top=top+18
        for _,event in ipairs(card.events) do
            if top+40>636 then break end
            if event~=card.event and event.reply=="" then
                shown=shown+1
                local row=rows[shown] or NewPendingRaid(shown,width)
                rows[shown]=row
                row.guild,row.player,row.event=card.guild,card.player,event
                local raid=W.LootRaid(event.raid)
                row.fullTitle=raid[2].." #"..raid.group.."  ·  "..event.teamName
                row.title:SetText(row.fullTitle)
                row.info:SetText(W.RaidLocalDay(event.start)..W.DisplayDate("  ·  %H:%M",event.start).." local")
                W.ThemeColor(row.info,"SetTextColor","muted")
                Anchor(row,self,"TOPLEFT",x,-top);row:Show()
                top=top+40
            end
        end
    end
    self.pendingTitle:SetShown(shown>0)
    for i=shown+1,#rows do rows[i].event=false;rows[i]:Hide() end
end
local function UpdateReplies(card)
    local status=card.event.reply
    for value,button in pairs(card.buttons) do
        local selected=value==status
        if button.selected~=selected then
            C.SelectButton(button,selected,true)
            button.indicator:SetShown(selected)
        end
    end
     
    local count,nextIndex=0,nil
    for offset=0,#card.events-1 do
        local index=(card.index+offset-1)%#card.events+1
        if card.events[index].reply=="" then
            count=count+1
            if offset>0 and not nextIndex then nextIndex=index end
        end
    end
    home:ShowRaidReminder(count,nextIndex)
end
local function CreateCard(raid)
    local card=CreateFrame("Frame",nil,home,"BackdropTemplate")
    card.raid=raid;card.index=1;card.events={};card.event=false
    card:SetSize(395,112)
    C.Backdrop(card,.032,.032,.045,.8)
    card.head=C.SectionBar(card,raid and "NEXT RAID" or "UPCOMING PVP",1,-1,393,30)
    card.head.title:SetWidth(196)
    card.page=C.DirectoryLabel(card.head,"",0,0,60,"GameFontHighlightSmall")
    card.page:SetJustifyH("CENTER")
    Anchor(card.page,card.head,"RIGHT",-38,0)
    local function Move(step)
        if #card.events<2 then return end
        card.index=(card.index-1+step)%#card.events+1
        card:Display()
    end
    card.prev=C.Button(card.head,"<",26,0,0,function() Move(-1) end)
    card.next=C.Button(card.head,">",26,0,0,function() Move(1) end)
    Anchor(card.prev,card.head,"RIGHT",-100,0);Anchor(card.next,card.head,"RIGHT",-8,0)
    local body=CreateFrame("Button",nil,card)
    card.body=body;body:SetPoint("TOPLEFT",1,-32);body:SetPoint("BOTTOMRIGHT",-1,1)
    body:SetScript("OnClick",function() Open(card) end)
    card.date=C.CalendarBox(body,12,-12)
    card.symbol=C.ModuleMark(body,"pvp",23,-22,34)
    card.title=C.DirectoryLabel(body,"",80,-10,190)
    card.when=C.DirectoryLabel(body,"",80,-33,190,"GameFontHighlightSmall")
    card.info=C.DirectoryLabel(body,"",80,-54,295,"GameFontHighlightSmall")
    if raid then
        BuildReplies(card)
    else
        card.action=C.Button(body,"Sign up",98,0,0,function() Open(card) end)
        Anchor(card.action,body,"TOPRIGHT",-11,-13)
        card.tick=C.ModuleMark(card.action,"reply_going",0,0,16)
        card.tick:ClearAllPoints();card.tick:SetPoint("RIGHT",card.action.label,"LEFT",-4,0)
        card.tick:Hide()
        C.Tooltip(card.action,"Event signup",function()
            return card.event and "View the signup list, choose your class and role, or join the bench." or "Schedule an event for your guild."
        end)
    end
    C.Tooltip(body,function() return card.fullTitle or "Events" end,function() return card.description or "" end)
    function card:Display()
        local n=#self.events
        self.index=math.min(self.index,math.max(1,n))
        local event=self.events[self.index]
        self.event=event or false
        self.head.title:SetWidth(self:GetWidth()-(n>1 and 153 or 29))
        if raid and event then self.head.title:SetText("NEXT RAID   ·   "..event.teamName) end
        self.page:SetText(self.index.." / "..n)
        self.page:SetShown(n>1);self.prev:SetShown(n>1);self.next:SetShown(n>1)
        self.date:SetShown(event~=nil);self.symbol:SetShown(event==nil)
        if event then
            self.date:Display(event.start)
            self.when:SetText(W.RaidLocalDay(event.start)..W.DisplayDate("  ·  %H:%M",event.start).." local")
            local status,info
            if raid then
                local group=W.LootRaid(event.raid)
                local label=group[2].." #"..group.group
                self.title:SetText(label)
                self.fullTitle=event.teamName.."  ·  "..label
                status=event.reply
                local invites=event.inviteAt<=GetServerTime() and "Invites open" or "Invites "..U.InviteClock(event.start,event.inviteAt)
                self.description=self.fullTitle.."\n"..W.RaidLocalDay(event.start,true)..W.DisplayDate("  ·  %H:%M",event.start)..
                    " local\n"..invites.."\nYour reply · "..U.ReplyNames[status]..
                    (event.note~="" and "\n"..event.note or "").."\nClick for your raid brief."
                info=status=="" and "Please sign up  ·  "..invites or invites..(event.weekly and "  ·  Weekly" or "  ·  One time")
                UpdateReplies(self)
            else
                local r=event.record
                status=event.mine
                self.title:SetText(r.title);self.fullTitle=r.title
                local activities=P.ActivityText(r.mask)
                info=#event.going.." going  ·  "..#event.bench.." on bench  ·  "..W.DisplayName(r.owner)
                self.description=activities.."\nHosted by "..W.DisplayName(r.owner)..(r.weekly and "  ·  Weekly" or "")..
                    (r.note~="" and "\n"..r.note or "")
                if self.wide and r.title~=activities then info=info.."  ·  "..activities end
                self.action:SetText(replyNames[status] or "Sign up")
                self.action:SetEnabled(true)
                C.Emphasize(self.action,status=="")
            end
            self.status=status
            self.info:SetText(info)
            W.ThemeColor(self.info,"SetTextColor",raid and status=="" and "crimson" or "muted")
        else
            self.fullTitle="No upcoming PvP events"
            self.description="Anyone in the guild can host a one-time or weekly event."
            self.status=""
            self.title:SetText(self.fullTitle)
            self.when:SetText(P.CanParticipate() and "Organise a battleground or World PvP." or "Join a guild to host and attend events.")
            self.info:SetText(self.wide and P.CanParticipate() and self.description or "")
            self.action:SetText("Host event");self.action:SetEnabled(P.CanParticipate())
            C.Emphasize(self.action,false)
        end
        if not raid then
            local going=self.status=="going"
            W.UpdateReplyIcon(self.tick,going and "going" or nil,true)
            self.action.label:ClearAllPoints()
            self.action.label:SetPoint("CENTER",self.action,"CENTER",going and 10 or 0,0)
        end
    end
    function card:Bind(events,wide)
        if self.guild~=W.guildKey or self.player~=W.player then self.index=1;self.event=false end
        self.guild,self.player,self.events=W.guildKey,W.player,events
        if self.event and self.index>1 then
            local last=self.event;self.index=1
            for i,r in ipairs(events) do
                if last.id==r.id and last.start==r.start then self.index=i;break end
            end
        end
        if self.wide~=wide then
            self.wide=wide
            local width=wide and 802 or 395
            Anchor(self,home,"TOPLEFT",(raid or wide) and 24 or 431,-114)
            self:SetWidth(width);self.head:SetWidth(width-2)
            self.title:SetWidth(width-202);self.when:SetWidth(width-202);self.info:SetWidth(width-96)
        end
        self:Show();self:Display()
    end
    return card
end
function W.BuildHomeAgenda(parent)
    home=parent
    home.pendingTitle=C.DirectoryLabel(home,"OTHER RAIDS AWAITING REPLY",0,0,316,"GameFontHighlightSmall")
    home.pendingRows={}
    home.ShowPendingRaids=ShowPendingRaids
    home.raidCard=CreateCard(true)
    home.pvpCard=CreateCard(false)
    home:HookScript("OnHide",function() WakeAt(nil) end)
end
local function RefreshRaids(entries)
    local raids={}
    if W.CanViewLoot() then
        for _,entry in ipairs(entries or W.LootPlayerRaids()) do
            local e=W.NextRaid(entry.team,entry.raid)
            if e then
                e.teamName=entry.teamName
                e.reply=W.RaidResponse(e.id,e.start)
                raids[#raids+1]=e
            end
        end
        table.sort(raids,function(a,b)
            if a.start~=b.start then return a.start<b.start end
            return a.id<b.id
        end)
    end
    if #raids>0 then home.raidCard:Bind(raids,false)
    else
        home.raidCard:Hide();home.raidCard.event=false;home.raidCard.events={};home.raidCard.index=1
        home:ShowRaidReminder(0)
    end
end
function W.RefreshHomeAgenda(entries,area)
    if not home or not home:IsVisible() then return end
    local pvp=home.pvpCard
    if pvp.guild~=W.guildKey or pvp.player~=W.player then area=nil end
    if area~="pvp" then RefreshRaids(entries) end
    local wide=not home.raidCard:IsShown()
    if area=="raids" and pvp.wide==wide then return end
    local events=P.Upcoming()
    pvp:Bind(events,wide)
    WakeAt(events[1] and events[1].start)
end
