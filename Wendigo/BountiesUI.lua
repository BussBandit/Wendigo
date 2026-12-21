local _,W=...
local C,T=W.UIComponents,W.Theme
local U={};W.BountyUI=U
local panel,overview,creator,details
local active,offset,sort,ascending="active",0,"reward",false
local leaderSort,leaderAscending="gold",false
local topSort,topAscending="reward",false
local labels={active="Active",completed="Completed",paid="Paid",cancelled="Cancelled",expired="Expired",settling="Syncing completion"}
local function Expiry(view)
    if view.state=="cancelled" then return "Cancelled "..C.DateText(view.bounty.cancelledAt) end
    if view.completedAt then return "Completed "..C.DateText(view.completedAt) end
    local label=view.state=="active" and "Expires" or view.state=="expired" and "Expired" or "Scheduled expiry"
    return label.." "..C.DateText(view.bounty.expiresAt)
end
local function CreditStatus(view)
    if view.state=="settling" then return "Waiting for kill credit to sync." end
    if view.state=="active" then return "No kill credit yet." end
    if view.state=="cancelled" then return "Cancelled before any kills were credited." end
    if view.state=="expired" then return "Expired without any credited kills." end
    return "No recorded contributors."
end
local function Money(amount)
    if type(GetCoinTextureString)=="function" then local ok,text=pcall(GetCoinTextureString,amount);if ok and W.IsPublic(text) and type(text)=="string" then return text end end
    return W.WorkGold(amount)
end
local function Text(parent,value,x,y,width,template)
    local label=C.Label(parent,value,x,y,template or "GameFontHighlightSmall")
    if width then label:SetWidth(width);label:SetWordWrap(false);label:SetJustifyH("LEFT") end;return label
end
local function Popup(name,title,width,height)
    local popup=CreateFrame("Frame",name,panel,"BackdropTemplate");popup:SetSize(width,height);popup:SetPoint("CENTER",panel:GetParent(),"CENTER")
    popup:SetFrameStrata("DIALOG");popup:SetFrameLevel(panel:GetParent():GetFrameLevel()+40);popup:EnableMouse(true)
    C.Backdrop(popup,.025,.025,.03,.99);W.TrackAddonWindow(popup)
    popup.title=Text(popup,title,20,-18,width-64,"GameFontNormalLarge")
    C.Button(popup,"X",24,width-42,-12,function() popup:Hide() end)
    popup:Hide();table.insert(UISpecialFrames,name);return popup
end
local function Scroll(parent,name,callback)
    local slider=CreateFrame("Slider",name,parent,"UIPanelScrollBarTemplate");slider:SetPoint("TOPRIGHT",-4,-30);slider:SetPoint("BOTTOMRIGHT",-4,14);slider:SetWidth(16)
    slider:SetOrientation("VERTICAL");slider:SetValueStep(1);slider:SetObeyStepOnDrag(true)
    slider:SetScript("OnValueChanged",function(self,value) if not self.updating then callback(math.floor(value+.5)) end end)
    parent:EnableMouseWheel(true);parent:SetScript("OnMouseWheel",function(_,delta) slider:SetValue(slider:GetValue()-delta*3) end)
    return slider
end
local function Range(slider,count,shown,value)
    value=math.max(0,math.min(value,math.max(0,count-shown)))
    slider.updating=true;slider:SetMinMaxValues(0,math.max(0,count-shown));slider:SetValue(value);slider.updating=false;slider:SetShown(count>shown)
    return value
end
local function ToggleSort(key,top)
    if top then if topSort==key then topAscending=not topAscending else topSort,topAscending=key,false end
    elseif active=="leaderboard" then if leaderSort==key then leaderAscending=not leaderAscending else leaderSort,leaderAscending=key,false end
    else if sort==key then ascending=not ascending else sort,ascending=key,false end end
    offset=0;U.Refresh();U.RefreshOverview()
end
local function SortLabel(button,title,key,current,up)
    C.SortIndicator(button,title,current==key,up)
end
local function Remaining(b)
    local seconds=math.max(0,b.expiresAt-GetServerTime());return seconds<3600 and "<1h left" or seconds<86400 and math.ceil(seconds/3600).."h left" or math.ceil(seconds/86400).."d left"
end
function W.OpenBounties(tab)
    if not W.ModuleEnabled("blacklist") then return false end
    if not panel or not panel:IsVisible() then W.OpenBlacklistWindow();W.SelectBlacklistTab("bounties") end
    active,offset=tab or "active",0;U.Refresh()
end
local function MakeCreator()
    creator=Popup("WendigoGamingBountyCreator","Place a bounty",560,330)
    Text(creator,"Enemy player",20,-58);creator.target=C.Input(creator,358,20,-80,100)
    C.Button(creator,"Use target",142,396,-80,function()
        local name=W.UnitName("target");local own,other=W.UnitFaction("player"),W.UnitFaction("target")
        local player=UnitIsPlayer("target")
        if W.IsPublic(player) and player and name and own and other and own~=other then creator.target:SetText(W.DisplayName(name))
        else C.Feedback(creator.notice,"Target an opposite-faction player with a readable name.","error") end
    end)
    Text(creator,"Total reward",20,-128)
    creator.money={}
    for i,coin in ipairs({{"Gold","Gold"},{"Silver","Silver"},{"Copper","Copper"}}) do
        local x=20+(i-1)*116
        local input=C.Input(creator,76,x,-152,6);input:SetNumeric(true);creator.money[i]=input
        local icon=creator:CreateTexture(nil,"ARTWORK");icon:SetSize(16,16);icon:SetPoint("TOPLEFT",x+82,-157);icon:SetTexture("Interface\\MoneyFrame\\UI-"..coin[2].."Icon")
        C.Tooltip(input,coin[1],"Total bounty reward, split between contributors by their credited kills. Payment is arranged in game and confirmed by the issuer.")
    end
    Text(creator,"Expires after (days)",20,-202);creator.days=C.Input(creator,160,20,-224,2);creator.days:SetNumeric(true)
    Text(creator,"Kills required",212,-202);creator.kills=C.Input(creator,160,212,-224,3);creator.kills:SetNumeric(true)
    C.Tooltip(creator.days,"Expiry","Choose 1-30 days. Only kill credit earned after placement and before expiry counts.")
    C.Tooltip(creator.kills,"Guild kill target","Choose 1-100 kills contributed together. Honor reports within five seconds are coalesced; a readable killing blow takes priority. Distinct killing-blow reports remain separate. With honor-only data the earliest named report gets the credit. The first required kills determine the split.")
    creator.notice=Text(creator,"",20,-263,520);creator.notice:SetWordWrap(true)
    C.Button(creator,"Place bounty",160,20,-292,function()
        local reward=W.WorkMoneyToCopper(creator.money[1]:GetText(),creator.money[2]:GetText(),creator.money[3]:GetText())
        local ok,message=W.CreateBounty(creator.target:GetText(),reward,tonumber(creator.days:GetText()),tonumber(creator.kills:GetText()),creator.guildKey)
        if ok then creator:Hide();W.ShowBountyDetails(message) else C.Feedback(creator.notice,message,"error") end
    end,true)
    C.Button(creator,"Cancel",110,430,-292,function() creator:Hide() end)
    creator:SetScript("OnHide",function() creator.target:ClearFocus();creator.days:ClearFocus();creator.kills:ClearFocus();for _,input in ipairs(creator.money) do input:ClearFocus() end end)
end
function W.ShowBountyCreator(target)
    if not W.ModuleEnabled("blacklist") then return false end
    W.OpenBounties("active")
    if not W.data or not W.roster[W.player] then C.Feedback(panel.notice,"Join a guild and wait for its roster before placing a bounty.","error");return end
    if not creator then MakeCreator() end
    creator.guildKey=W.guildKey;creator.target:SetText(target and W.DisplayName(target) or "");creator.days:SetText("7");creator.kills:SetText("1")
    for _,input in ipairs(creator.money) do input:SetText("0") end;creator.notice:SetText("");creator:Show();creator.target:SetFocus()
end
local function MakeDetails()
    details=Popup("WendigoGamingBountyDetails","Bounty",650,466)
    details.meta=Text(details,"",20,-54,610);details.summary=Text(details,"",20,-84,610,"GameFontNormal")
    details.summary:SetWordWrap(true);details.summary:SetHeight(48)
    Text(details,"CONTRIBUTOR",26,-140);Text(details,"KILLS",268,-140);Text(details,"REWARD / PAYMENT",336,-140)
    local list=CreateFrame("Frame",nil,details,"BackdropTemplate");list:SetSize(610,250);list:SetPoint("TOPLEFT",20,-164);C.Backdrop(list,0,0,0,.8)
    details.offset=0;details.rows={};details.scroll=Scroll(list,"WendigoGamingBountyPayoutScroll",function(value) details.offset=value;U.RefreshDetails() end)
    for i=1,7 do
        local row=CreateFrame("Frame",nil,list);row:SetPoint("TOPLEFT",6,-8-(i-1)*34);row:SetSize(576,32)
        row.member=Text(row,"",0,-8,238);row.kills=Text(row,"",242,-8,50);row.reward=Text(row,"",308,-8,136)
        row.pay=C.Button(row,"Confirm paid",122,452,-3,function()
            if details.guildKey~=W.guildKey then details:Hide();return end
            if details.confirmPaid~=row.recipient then
                details.confirmPaid=row.recipient;C.Feedback(details.notice,"Confirm you have paid "..Money(row.amount).." to "..W.DisplayName(row.recipient)..".","normal");U.RefreshDetails();return
            end
            local ok,message=W.ConfirmBountyPayment(details.bountyID,row.recipient,details.guildKey)
            details.confirmPaid=nil;C.Feedback(details.notice,ok and "Payment recorded and queued for sync." or message,ok and "success" or "error");U.RefreshDetails()
        end)
        C.Tooltip(row.pay,"Record payment","Confirm only after trading or mailing the reward. This records payment and locks the contributor split; it does not transfer gold.")
        details.rows[i]=row
    end
    details.empty=Text(list,"No kill credit yet.",16,-62,570)
    details.notice=Text(details,"",20,-425,610);details.notice:SetWordWrap(true)
    details.cancel=C.Button(details,"Cancel bounty",146,20,-428,function()
        if not details.confirmCancel then details.confirmCancel=true;details.cancel:SetText("Confirm cancel");return end
        local ok,message=W.CancelBounty(details.bountyID,details.guildKey);details.confirmCancel=false
        C.Feedback(panel.notice,ok and "Bounty cancelled." or message,ok and "success" or "error");if ok then details:Hide() end
    end)
    C.Tooltip(details.cancel,"Cancel bounty","End an active bounty and move it into History. Completed bounties cannot be cancelled.")
     
    details.notice:ClearAllPoints();details.notice:SetPoint("TOPLEFT",20,-112);details.notice:SetHeight(24)
end
function W.ShowBountyDetails(id)
    if not W.ModuleEnabled("blacklist") then return false end
    local bounty=W.data and W.data.bounties and W.data.bounties[id];if not bounty then return end
    W.OpenBounties(W.BountyView(bounty).state=="active" and "active" or "history")
    if not details then MakeDetails() end
    details.bountyID,details.guildKey,details.offset=id,W.guildKey,0;details.confirmCancel=false;details.confirmPaid=nil;details.notice:SetText("")
    details:Show();U.RefreshDetails()
end
function U.RefreshDetails()
    if not details or not details:IsShown() then return end
    local bounty=W.data and W.data.bounties and W.data.bounties[details.bountyID]
    if not bounty or details.guildKey~=W.guildKey then details:Hide();return end
    local view=W.BountyView(bounty);details.title:SetText(W.DisplayName(bounty.target).." | "..(labels[view.state] or view.state))
    details.meta:SetText("Issuer: "..W.DisplayName(bounty.owner).." | "..Expiry(view))
    details.summary:SetText("Total reward: "..Money(bounty.reward).." | Guild kills: "..view.kills.." / "..bounty.requiredKills)
    local contributors={};for _,claim in ipairs(view.claims) do local r=contributors[claim.member] or {member=claim.member,kills=0};contributors[claim.member]=r;r.kills=r.kills+1 end
    local rows={};for member,r in pairs(contributors) do r.share=view.shares[member];rows[#rows+1]=r end;table.sort(rows,function(a,b) return a.member<b.member end)
    details.offset=Range(details.scroll,#rows,7,details.offset);details.empty:SetShown(#rows==0)
    details.empty:SetText(CreditStatus(view))
    for i,row in ipairs(details.rows) do local r=rows[details.offset+i];row:SetShown(r~=nil)
        if r then
            row.member:SetText(W.DisplayName(r.member));row.kills:SetText(tostring(r.kills));row.recipient=r.member
            row.amount=r.share and r.share.copper or 0
            row.reward:SetText(r.share and (Money(r.share.copper)..(r.share.retained and " | Retained" or r.share.paid and " | Paid" or "")) or "Pending completion")
            row.pay:SetShown(bounty.owner==W.player and r.share~=nil and not r.share.paid)
            row.pay:SetText(details.confirmPaid==r.member and "I've paid" or "Confirm paid")
        end
    end
    details.cancel:SetShown(bounty.owner==W.player and view.state=="active");details.cancel:SetText(details.confirmCancel and "Confirm cancel" or "Cancel bounty")
end
local function BuildDirectory()
    local f=CreateFrame("Frame",nil,panel)
    f:SetSize(420,516);f:SetPoint("TOPLEFT",380,-42)
    C.Divider(f,0,0,1,516)
    f.name=Text(f,"",22,-12,388,"GameFontNormalLarge")
    f.state=Text(f,"",22,-52,390)
    f.owner=Text(f,"",22,-86,390)
    f.expires=Text(f,"",22,-116,390)
    f.progress=Text(f,"",22,-164,390,"GameFontNormal")
    C.Divider(f,22,-204,390,1)
    Text(f,"Contributors",22,-226,380,"GameFontNormalLarge")
    f.names={}
    for i=1,6 do f.names[i]=Text(f,"",22,-236-i*28,390) end
    f.open=C.Button(f,"Details and payments",216,22,-450,function()
        if f.id and f.guild==W.guildKey then W.ShowBountyDetails(f.id) end
    end,true)
    function f:Refresh(view)
        self:SetShown(view~=nil)
        if not view then self.id=false;return end
        local b=view.bounty
        self.id,self.guild=b.id,W.guildKey
        self.name:SetText(W.DisplayName(b.target))
        self.state:SetText((labels[view.state] or view.state).."   /   "..Money(b.reward).." total")
        self.owner:SetText("Posted by "..W.DisplayName(b.owner).."   /   "..C.DateText(b.createdAt))
        self.expires:SetText(Expiry(view))
        self.progress:SetText("Guild kills     "..view.kills.." / "..b.requiredKills)
        local counts,members={},{}
        for _,r in ipairs(view.claims) do
            if not counts[r.member] then members[#members+1]=r.member end
            counts[r.member]=(counts[r.member] or 0)+1
        end
        table.sort(members,function(a,b) if counts[a]~=counts[b] then return counts[a]>counts[b] end;return a<b end)
        for i,text in ipairs(self.names) do
            local name=members[i]
            local share=name and view.shares[name]
            text:SetText(name and (W.DisplayName(name).."    /    "..counts[name].." kill"..(counts[name]==1 and "" or "s")..
                (share and "    /    "..Money(share.copper) or "")) or i==1 and CreditStatus(view) or "")
        end
    end
    return f
end
function U.Build(parent)
    panel=CreateFrame("Frame","WendigoGamingBounties",parent);panel:SetPoint("TOPLEFT",24,-93);panel:SetSize(802,588);panel:Hide()
    panel.tabs={}
    for i,entry in ipairs({{"active","Active"},{"history","History"},{"leaderboard","Leaderboard"}}) do local key,title=entry[1],entry[2]
        panel.tabs[key]=C.Button(panel,title,132,(i-1)*144,0,function() active,offset=key,0;U.Refresh() end)
        panel.tabs[key].isJournalTab=true
    end
    C.Button(panel,"Place bounty",172,630,0,function() W.ShowBountyCreator() end,true)
    local list=CreateFrame("Frame",nil,panel,"BackdropTemplate");list:SetPoint("TOPLEFT",0,-42);list:SetSize(802,516);C.Backdrop(list,0,0,0,.85)
    panel.list=list;panel.directory=BuildDirectory()
    panel.emptyMark=C.EmptyMark(list,"blacklist")
    panel.emptyMark:SetPoint("TOP",0,-164)
    panel.hint=Text(list,"",0,-238,520)
    panel.hint:ClearAllPoints();panel.hint:SetPoint("TOP",0,-238)
    panel.hint:SetJustifyH("CENTER");panel.hint:SetWordWrap(true)
    panel.sortLabel=Text(list,"Sort by",12,-11,62)
    panel.nameHeading=Text(list,"TARGET / ISSUER",10,-12,290)
    panel.reward=C.Button(list,"Reward",138,312,-4,function() ToggleSort(active=="leaderboard" and "completed" or "reward") end)
    panel.killsHeading=Text(list,"GUILD KILLS",466,-12,110)
    panel.recent=C.Button(list,"Recent",160,608,-4,function() ToggleSort(active=="leaderboard" and "gold" or "recent") end)
    C.Tooltip(panel.recent,"Sort column","Active / History: sort by when the bounty was placed. Leaderboard: sort by issuer-confirmed gold received. Click again to reverse direction.")
    panel.scroll=Scroll(list,"WendigoGamingBountyScroll",function(value) offset=value;U.Refresh() end);panel.rows={}
    for i=1,13 do
        local row=CreateFrame("Button",nil,list,"BackdropTemplate");row:SetPoint("TOPLEFT",4,-36-(i-1)*36);row:SetSize(772,36);C.Backdrop(row,.035,.035,.04,i%2==0 and .7 or .35)
        row.name=Text(row,"",8,-3,290);row.meta=Text(row,"",8,-20,290,"GameFontDisableSmall")
        row.reward=Text(row,"",316,-11,140);row.kills=Text(row,"",462,-11,120);row.when=Text(row,"",604,-11,164)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,button)
            if not self.bountyID or self.guildKey~=W.guildKey then return end
            if button=="LeftButton" then panel.directory.id=self.bountyID;U.Refresh()
            else W.ShowBountyDetails(self.bountyID) end
        end)
        C.Tooltip(row,function(self) return self.tipTitle end,function(self) return self.tipBody end)
        panel.rows[i]=row
    end
    panel.empty=Text(list,"",20,-116,742);panel.notice=Text(panel,"",0,-570,800)
    panel:SetScript("OnHide",function() if creator then creator:Hide() end;if details then details:Hide() end end)
    C_Timer.NewTicker(5,function() if panel:IsVisible() then U.Refresh() end;if overview and overview:IsVisible() then U.RefreshOverview() end end)
end
function U.Show(tab) if not panel then return end;panel:SetShown(tab=="bounties");if tab=="bounties" then U.Refresh() end end
function U.Hide() if panel then panel:Hide() end;if creator then creator:Hide() end;if details then details:Hide() end end
function U.Refresh()
    if not panel or not panel:IsVisible() then return end
    if panel.guildKey~=W.guildKey then panel.guildKey=W.guildKey;offset=0;panel.notice:SetText("");if creator then creator:Hide() end end
    for key,button in pairs(panel.tabs) do C.SelectButton(button,key==active) end
    local leader=active=="leaderboard";local list=leader and W.BountyLeaderboard(leaderSort,leaderAscending) or W.FilterBounties(active=="history",sort,ascending)
    local function Place(widget,x,y,width)
        widget:ClearAllPoints();widget:SetPoint("TOPLEFT",x,y);widget:SetWidth(width)
    end
    local vacant=#list==0
    panel.list:SetWidth((leader or vacant) and 802 or 364)
    panel.emptyMark:SetShown(vacant);panel.hint:SetShown(vacant)
    panel.hint:SetText(not W.data and "" or leader and "Complete a bounty to earn a place here."
        or active=="history" and "Completed, cancelled and expired bounties appear here."
        or "Use Place bounty to set a target, a kill goal and a shared reward.")
    panel.empty:ClearAllPoints();panel.empty:SetPoint("TOP",0,-210);panel.empty:SetJustifyH("CENTER")
    panel.reward:SetShown(not vacant);panel.recent:SetShown(not vacant)
    panel.empty:SetWidth(leader and 742 or 324)
    panel.killsHeading:SetShown(leader and not vacant);panel.nameHeading:SetShown(leader and not vacant)
    panel.sortLabel:SetShown(not leader and not vacant)
    Place(panel.reward,leader and 312 or 76,-4,leader and 138 or 126)
    Place(panel.recent,leader and 608 or 210,-4,leader and 160 or 126)
    panel.nameHeading:SetText(leader and "GUILD MEMBER" or "TARGET / ISSUER");panel.killsHeading:SetText(leader and "KILL CREDIT" or "GUILD KILLS")
    local currentSort,currentAscending=sort,ascending;if leader then currentSort,currentAscending=leaderSort,leaderAscending end
    SortLabel(panel.reward,leader and "Completed" or "Reward",leader and "completed" or "reward",currentSort,currentAscending)
    SortLabel(panel.recent,leader and "Gold made" or "Recent",leader and "gold" or "recent",currentSort,currentAscending)
    offset=Range(panel.scroll,#list,#panel.rows,offset);panel.empty:SetShown(#list==0)
    panel.empty:SetText(not W.data and "Join a guild to share bounties." or leader and "No completed bounties yet." or active=="history" and "No bounty history yet." or "No active bounties.")
    local selected
    if not leader then
        selected=list[offset+1]
        for _,view in ipairs(list) do if view.bounty.id==panel.directory.id then selected=view;break end end
    end
    panel.directory:Refresh(selected)
    for i,row in ipairs(panel.rows) do local r=list[offset+i];row:SetShown(r~=nil);row.guildKey=W.guildKey;row.bountyID=false
        row:SetWidth(leader and 772 or 330);row.name:SetWidth(leader and 290 or 182);row.meta:SetWidth(leader and 290 or 182)
        row.kills:SetShown(leader)
        Place(row.reward,leader and 316 or 194,leader and -11 or -3,leader and 140 or 132)
        Place(row.when,leader and 604 or 194,leader and -11 or -20,leader and 164 or 132)
        C.DirectoryRow(row,r and r==selected)
        if r then
            if leader then
                row.name:SetText(W.DisplayName(r.member));row.meta:SetText("");row.reward:SetText(tostring(r.completed));row.kills:SetText(tostring(r.kills));row.when:SetText(Money(r.gold))
                row.tipTitle=W.DisplayName(r.member);row.tipBody="Completed counts each bounty this member helped finish. Gold made includes only issuer-confirmed payments; pending rewards and the issuer's retained share are excluded."
            else
                local b=r.bounty;row.bountyID=b.id;row.name:SetText(W.DisplayName(b.target));row.meta:SetText(W.DisplayName(b.owner))
                row.reward:SetText(Money(b.reward));row.kills:SetText(r.kills.." / "..b.requiredKills);row.when:SetText(r.state=="active" and Remaining(b) or labels[r.state] or r.state)
                row.tipTitle=W.DisplayName(b.target);row.tipBody="Placed: "..C.DateText(b.createdAt).."\n"..Expiry(r).."\nTotal reward is split by credited kills. Select for contributors and payments."
            end
        end
    end
    U.RefreshDetails();C.RefreshHelp()
end
function U.BuildOverview(parent)
    overview=CreateFrame("Frame",nil,parent,"BackdropTemplate");overview:SetSize(802,217);overview:SetPoint("TOPLEFT",0,0);C.Backdrop(overview,0,0,0,.8)
    parent.bounties=overview
    Text(overview,"TOP 5 BOUNTIES",16,-14,nil,"GameFontNormal")
    overview.all=C.Button(overview,"All bounties",140,360,-10,function() W.OpenBounties() end)
    overview.reward=C.Button(overview,"Reward",120,520,-10,function() ToggleSort("reward",true) end)
    overview.recent=C.Button(overview,"Recent",120,660,-10,function() ToggleSort("recent",true) end)
    overview.headers={Text(overview,"TARGET",16,-46),Text(overview,"REWARD",358,-46),Text(overview,"GUILD KILLS",510,-46),Text(overview,"EXPIRES",646,-46)}
    overview.rows={}
    for i=1,5 do
        local row=CreateFrame("Button",nil,overview);row:SetSize(770,26);row:SetPoint("TOPLEFT",16,-66-(i-1)*28)
        row.name=Text(row,"",0,-5,326);row.reward=Text(row,"",342,-5,146);row.kills=Text(row,"",494,-5,124);row.expires=Text(row,"",630,-5,140)
        row:SetScript("OnClick",function(self) if self.guildKey==W.guildKey then W.ShowBountyDetails(self.bountyID) end end)
        C.Tooltip(row,"Bounty","Select for progress, contributors and reward details.");overview.rows[i]=row
    end
    overview.empty=Text(overview,"No active bounties.",176,-16,442)
end
function U.RefreshOverview()
    if not overview then return end
    local list=W.FilterBounties(false,topSort,topAscending)
    local n=math.min(#list,5)
    if overview.visibleRows~=n then
        overview.visibleRows=n
        local height=n==0 and 48 or 77+28*n
        overview:SetHeight(height)
        overview.reward:SetShown(n>0);overview.recent:SetShown(n>0)
        for _,header in ipairs(overview.headers) do header:SetShown(n>0) end
        overview.all:ClearAllPoints();overview.all:SetPoint("TOPLEFT",n==0 and 646 or 360,-10)
        overview:GetParent():LayoutOverview(height)
    end
    SortLabel(overview.reward,"Reward","reward",topSort,topAscending);SortLabel(overview.recent,"Recent","recent",topSort,topAscending)
    overview.empty:SetShown(#list==0)
    for i,row in ipairs(overview.rows) do local r=list[i];row:SetShown(r~=nil)
        if r then local b=r.bounty;row.bountyID,row.guildKey=b.id,W.guildKey;row.name:SetText(W.DisplayName(b.target));row.reward:SetText(Money(b.reward));row.kills:SetText(r.kills.." / "..b.requiredKills);row.expires:SetText(Remaining(b)) end
    end
end
