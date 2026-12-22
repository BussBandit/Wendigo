local _,W=...
local C,T=W.UIComponents,W.Theme
local dashboard
local function MOTD()
    if not W.guildKey then return "Join a guild to see its message of the day." end
    local text=W.guildMOTD
    if text==nil and type(GetGuildRosterMOTD)=="function" then local ok,value=pcall(GetGuildRosterMOTD);if ok and W.IsPublic(value) and type(value)=="string" then text=value end end
    return text==nil and "Waiting for the guild message..." or text=="" and "No guild message has been set." or text
end
function W.GuildDashboardStats(owned)
    local result={online=0,total=0,professions={},motd=MOTD()}
    local members={}
    for _,p in ipairs(W.WorkProfessions) do result.professions[p[1]]={name=p[2],members={},count=0} end
    if not W.guildKey then return result end
    for name,member in pairs(W.guildPresence or {}) do
        result.total=result.total+1
        if member.online then members[name]={};result.online=result.online+1 end
    end
    for _,book in pairs(W.data and W.data.workRecipeBooks or {}) do
        if members[book.member] and W.roster[book.member] and result.professions[book.professionID] and type(book.recipes)=="table" then
             
            if #book.recipes>0 then members[book.member][book.professionID]=true end
        end
    end
    if members[W.player] then
        members[W.player]={}
        for id in pairs(owned or W.GetWorkProfessions()) do if result.professions[id] then members[W.player][id]=true end end
    end
    for member,professions in pairs(members) do
        for id in pairs(professions) do
            local p=result.professions[id];p.members[#p.members+1]=member;p.count=p.count+1
        end
    end
    for _,p in pairs(result.professions) do table.sort(p.members) end
    return result
end
local function PickProfession(id)
    dashboard.profession=id
    W.RefreshGuildDashboard()
end
local dayLeft,dayWidth,dayTop,dayStep=510,316,282,44
local shortRaids={onyxia="Onyxia",hyjal="Hyjal",barrow="Barrow"}
local function Place(f,x,top)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",x,-top)
end
local function BuildDay()
    local d=dashboard
    d.dayTitle=C.Label(d,"My day",dayLeft,-254,"GameFontNormalLarge")
    d.dayDate=C.DirectoryLabel(d,"",dayLeft+146,-258,170,"GameFontHighlightSmall")
    d.dayDate:SetJustifyH("RIGHT")
    d.dayReply=C.Button(d,"",178,dayLeft+dayWidth-178,-249,function(self)
        if not self.nextIndex or not self:IsVisible() or W.CombatUIBlocked() then return end
        d.raidCard.index=self.nextIndex
        d.raidCard:Display()
        C.RefreshHelp()
    end)
    d.dayReply:Hide()
    C.Tooltip(d.dayReply,"Next unanswered raid",function()
        local e=d.raidCard.events[d.dayReply.nextIndex]
        return e and e.teamName.."  ·  "..W.LootRaidLabel(e.raid).."\n"..W.RaidLocalDay(e.start)..W.DisplayDate("  ·  %H:%M",e.start).." local" or ""
    end)
    function d:ShowRaidReminder(count,index)
        self.dayReply.nextIndex=index or false
        if index then self.dayReply:SetText(count==1 and "1 raid needs a reply" or count.." raids need a reply") end
        self.dayReply:SetShown(index~=nil)
        self.dayDate:SetShown(not index and self.dayTitle:IsShown())
        self:ShowPendingRaids(index and self.pendingTop,dayLeft,dayWidth)
    end
    d.day={}
    for i=1,4 do
        local row=CreateFrame("Button",nil,d);row:SetSize(dayWidth,dayStep)
        row:SetPoint("TOPLEFT",dayLeft,-dayTop-(i-1)*dayStep);C.TableShade(row,i);C.DirectoryRow(row)
        row.icons={}
        row.title=C.DirectoryLabel(row,"",36,-6,191)
        row.detail=C.DirectoryLabel(row,"",36,-25,191,"GameFontHighlightSmall")
        local function Run() if row.run then row.run() end end
        row.action=C.Button(row,"",78,234,-10,Run)
        row:SetScript("OnClick",Run)
        local function Title() return row.title:GetText() end
        local function Detail() return row.tip end
        C.Tooltip(row,Title,Detail);C.Tooltip(row.action,Title,Detail)
        d.day[i]=row
    end
    local totals=CreateFrame("Frame",nil,d)
    d.raidTotals=totals
    totals:SetSize(dayWidth,60)
    C.DirectoryLabel(totals,"RAID +1s",0,0,74,"GameFontHighlightSmall")
    C.Divider(totals,75,-6,dayWidth-75,1)
    d.lootButtons={}
    for i,raid in ipairs(W.LootRaids) do
        local button=CreateFrame("Button",nil,totals,"BackdropTemplate")
        button:SetSize(100,40);C.Backdrop(button,.055,.055,.07,.8)
        button.art=button:CreateTexture(nil,"ARTWORK")
        button.art:SetSize(28,28);button.art:SetPoint("LEFT",7,0)
        C.DirectoryRow(button,false,button.art)
        button.name=C.DirectoryLabel(button,"",42,-5,54)
        button.total=C.DirectoryLabel(button,"",42,-22,54,"GameFontHighlightSmall")
        W.TrackFont(button.total,nil,"control")
        button:SetScript("OnClick",function(self)
            if not W.CanViewLoot() then return end
            local choices={}
            for _,entry in ipairs(W.LootPlayerRaids()) do
                local info=W.LootRaid(entry.raid)
                if info and info.base==raid[1] then choices[#choices+1]={entry,entry.teamName.." #"..info.group} end
            end
            local function Open(item) W.OpenRaidDirectory(item.team,item.raid,W.player) end
            if #choices==1 then Open(choices[1][1]) elseif #choices>1 then C.Pick(self,choices,nil,Open) end
        end)
        C.Tooltip(button,raid[2],function()
            return button.total:GetText().." main spec across all teams\n"..
                (button.multiple and "Choose a group to open." or "Open your raid group.")
        end)
        d.lootButtons[i]=button
    end
end
local function ShowRaidTotals(entries,y)
    local d=dashboard
    local groups,count={},0
    for _,entry in ipairs(entries) do
        local base=W.LootRaid(entry.raid).base
         
        if groups[base] then groups[base].multiple=true
        else groups[base]={points=entry.points};count=count+1 end
    end
    d.raidTotals:SetShown(count>0)
    if count==0 then return y end
    Place(d.raidTotals,dayLeft,y+9)
    local width=math.floor((dayWidth-8*(count-1))/count)
    local x=0
    for i,button in ipairs(d.lootButtons) do
        local raid=W.LootRaids[i]
        local group=groups[raid[1]]
        button:SetShown(group~=nil)
        if group then
            if button.loaded~=true then
                W.LootUI.RaidArt(button.art,W.LootRaid(raid[1]))
                button.loaded=true
            end
            button.multiple=group.multiple==true
            Place(button,x,20);button:SetWidth(width)
            button.name:SetWidth(width-46);button.total:SetWidth(width-46)
            button.name:SetText(count==3 and shortRaids[raid[1]] or raid[2])
            button.total:SetText(W.LootPointsLabel(group.points))
            W.ThemeColor(button.total,"SetTextColor",group.points>0 and "crimson" or "muted")
            x=x+width+8
        end
    end
    return y+9+d.raidTotals:GetHeight()
end
local function RefreshDay(orderCount,craftCount,owned)
    local d,n=dashboard,0
    local function Add(module,title,detail,label,run,tip)
        if n>=#d.day then return end
        n=n+1;local row=d.day[n]
        if not row.icons[module] then row.icons[module]=C.ModuleMark(row,module,7,-12,20) end
        for id,icon in pairs(row.icons) do icon:SetShown(id==module) end
        row.title:SetText(title);row.detail:SetText(detail);row.action:SetText(label)
        row.run,row.tip=run,tip or detail
    end
    local visible=W.CanViewLoot()
    if visible then
        local session,roll=W.LootTrackingState()
        if session and roll and not roll.direct and W.LootTrackingValid() and (roll.status=="rolling" or roll.status=="pending" or roll.status=="done") then
            Add("loot",session.simulation and "Solo test" or "Loot roll",roll.drop.link,"Review",W.ShowLootRolls)
        end
        local title,detail=W.LootResumeLabel()
        if title then Add("raids",title,detail,"Resume",W.OpenLootWindow) end
    end
    if W.ModuleEnabled("work_orders") and W.data then
        if W.NeedsRecipeSetup(owned) then
            Add("work_orders","Orders I can craft","Load your recipes","Recipes",function() W.OpenOptions("work_orders","Recipes") end)
        elseif orderCount>0 then
            local detail=craftCount==0 and "No matching orders" or craftCount.." open order"..(craftCount==1 and "" or "s")
            Add("work_orders","Orders I can craft",detail,"Browse",W.OpenCraftableOrders,"Browse orders that match your learned recipes.")
        end
    end
    if W.ModuleEnabled("blacklist") then
        local recent=W.GroupedAttackers()[1]
        if recent then
            local who=W.DisplayName(recent.killer)
            local detail=who.."  ·  "..#recent.events.." death"..(#recent.events==1 and "" or "s")
            Add("blacklist","Last killed by",detail,"Review",W.ShowRecentAttackers,detail.."\n"..W.DisplayDate("%d %b %H:%M",recent.timestamp))
        end
    end
    local entries=visible and W.LootPlayerRaids() or {}
    if n==0 and visible then Add("raids","My raids",#entries.." assigned group"..(#entries==1 and "" or "s"),"Raid",W.OpenLootWindow) end
    d.dayTitle:SetShown(n>0)
    if n>0 then d.dayDate:SetText(W.RaidLocalDay(GetServerTime())) end
    for i,row in ipairs(d.day) do row:SetShown(i<=n) end
    local bottom=ShowRaidTotals(entries,dayTop+n*dayStep)
    local y=n==0 and 254 or bottom+16
    d.orderTitle:SetShown(orderCount>0);d.all:SetShown(orderCount>0)
    Place(d.orderTitle,dayLeft,y);Place(d.all,730,y-4)
    d.emptyMark:SetShown(orderCount==0);d.empty:SetShown(orderCount==0)
    Place(d.emptyMark,dayLeft,y);Place(d.empty,dayLeft+25,y+3)
    d.empty:SetWidth(d.firstOrder:IsShown() and 126 or dayWidth-25)
    Place(d.firstOrder,dayLeft+dayWidth-d.firstOrder:GetWidth(),y-4)
    d.pendingTop=orderCount==0 and y+34 or false
    W.RefreshHomeAgenda(entries)
    for i,row in ipairs(d.orders) do
        local top=y+34+(i-1)*49
        Place(row,510,top);row:SetShown(row:IsShown() and top+48<=636)
    end
end
function W.CreateGuildDashboard(parent)
    if dashboard then return dashboard end
    dashboard=CreateFrame("Frame","WendigoGamingGuildDashboard",parent,"BackdropTemplate")
    dashboard:Hide();dashboard:SetSize(850,660)
    local banner=C.StoryBand(dashboard,"dashboard",24,-15,802,86,.18)
    dashboard.landscape=banner.art;dashboard.banner=banner
    C.StoryText(banner,"GUILD MESSAGE OF THE DAY",16,-12,415,"meta")
    dashboard.motd=C.StoryText(banner,"",16,-33,508)
    dashboard.motd:SetHeight(46);dashboard.motd:SetJustifyV("TOP");dashboard.motd:SetWordWrap(true)
    banner:EnableMouse(true);C.Tooltip(banner,"Guild message of the day",MOTD)
    W.BuildHomeAgenda(dashboard)
    dashboard.heading=C.Label(dashboard,"Crafters online",24,-254,"GameFontNormalLarge")
    dashboard.profession=false
    dashboard.rows={}
    for i,profession in ipairs(W.WorkProfessions) do
        local id,label=profession[1],profession[2]
        local row=CreateFrame("Button",nil,dashboard)
        row:SetPoint("TOPLEFT",24+((i-1)%2)*224,-290-math.floor((i-1)/2)*53);row:SetSize(216,48)
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("LEFT",6,0);row.icon:SetSize(27,27);row.icon:SetTexture(W.WorkProfessionIcon(id));row.icon:SetTexCoord(.07,.93,.07,.93)
        C.TableShade(row,math.ceil(i/2));C.DirectoryRow(row,false,row.icon)
        C.DirectoryLabel(row,label,42,-18,144)
        row.count=C.DirectoryLabel(row,"0",182,-18,30);row.count:SetJustifyH("RIGHT")
        row.members={}
        row:SetScript("OnClick",function() PickProfession(id) end)
        C.Tooltip(row,label,function(self)
            local names={};for _,member in ipairs(self.members) do names[#names+1]=W.DisplayName(member) end
            return #names>0 and table.concat(names,"\n") or "No crafters online."
        end,nil,dashboard)
        dashboard.rows[id]=row
    end
    dashboard.back=C.Button(dashboard,"All professions",135,322,-248,function() PickProfession(false) end)
    dashboard.members=C.DirectoryLabel(dashboard,"",26,-294,420);dashboard.members:SetHeight(264);dashboard.members:SetJustifyV("TOP");dashboard.members:SetWordWrap(true)
    local hover=CreateFrame("Frame",nil,dashboard);hover:SetAllPoints(dashboard.members);hover:EnableMouse(true);dashboard.memberHover=hover
    C.Tooltip(hover,"Online crafters",function() return dashboard.members:GetText() end,nil,dashboard)
    dashboard.request=C.Button(dashboard,"New order",140,24,-579,function()
        W.ShowCreateWorkOrder(nil,dashboard.profession)
    end,true)
    C.Divider(dashboard,486,-248,1,369)
    BuildDay()
    dashboard.orderTitle=C.Label(dashboard,"Open orders",510,-174,"GameFontNormalLarge")
    dashboard.all=C.Button(dashboard,"View all",96,730,-170,function() W.OpenWorkOrdersWindow(true) end)
    dashboard.orders={}
    for i=1,5 do
        local row=CreateFrame("Button",nil,dashboard)
        row:SetSize(316,48);row:SetPoint("TOPLEFT",510,-300-(i-1)*49)
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(30,30);row.icon:SetPoint("LEFT",5,0)
        C.TableShade(row,i);C.DirectoryRow(row,false,row.icon)
        row.title=C.DirectoryLabel(row,"",46,-7,266)
        row.member=C.DirectoryLabel(row,"",46,-28,138,"GameFontHighlightSmall")
        row.tip=C.DirectoryLabel(row,"",184,-28,128,"GameFontHighlightSmall");row.tip:SetJustifyH("RIGHT")
        row:SetScript("OnClick",function(self) if self.guild==W.guildKey and self.id then W.ShowWorkOrderDetails(self.id) end end)
        dashboard.orders[i]=row
    end
    dashboard.empty=C.DirectoryLabel(dashboard,"",510,-245,316)
    dashboard.emptyMark=C.ModuleMark(dashboard,"work_orders",dayLeft,0,18)
    dashboard.firstOrder=C.Button(dashboard,"Create work order",158,dayLeft,-275,function() W.ShowCreateWorkOrder() end,true)
    dashboard:SetScript("OnShow",W.RefreshGuildDashboard)
    return dashboard
end
function W.RefreshGuildDashboard(message)
    if W.IsPublic(message) and type(message)=="string" then W.guildMOTD=message end
    if not dashboard or not dashboard:IsVisible() then return end
    local owned=W.guildKey and W.GetWorkProfessions()
    local stats=W.GuildDashboardStats(owned);dashboard.stats=stats
    dashboard.motd:SetText(stats.motd)
    local selected=stats.professions[dashboard.profession]
    local enabled=W.ModuleEnabled("work_orders")
    dashboard.heading:SetText(selected and (selected.name.." ("..selected.count..")") or "Crafters online")
    dashboard.back:SetShown(selected~=nil);dashboard.members:SetShown(selected~=nil);dashboard.memberHover:SetShown(selected~=nil)
    dashboard.request:SetShown(selected~=nil and enabled and W.guildKey~=nil)
    if selected then
        local people={}
        for _,name in ipairs(selected.members) do people[#people+1]=W.DisplayName(name) end
        dashboard.members:SetText(#people>0 and table.concat(people,"     •     ") or "No crafters online.")
    end
    for id,row in pairs(dashboard.rows) do
        local p=stats.professions[id];row.members=p.members;row.count:SetText(tostring(p.count))
        row:SetShown(not selected)
        row.icon:SetDesaturated(p.count==0)
        row.icon:SetAlpha(p.count>0 and 1 or .55)
        W.ThemeColor(row.count,"SetTextColor",p.count>0 and "crimson" or "muted")
    end
    local count,craftCount=0,0
    if enabled and W.data then
        local orders
        orders,craftCount=W.HomeWorkOrders(owned,#dashboard.orders)
        count=#orders
        for i,r in ipairs(orders) do
            local row=dashboard.orders[i]
            row.id,row.guild=r.id,W.guildKey;row.title:SetText(r.title)
            row.icon:SetTexture(W.WorkRecipeIcon(r));row.member:SetText(W.DisplayName(r.owner));row.tip:SetText(W.WorkMoneyIcons(r.tipCopper))
        end
    end
    for i,row in ipairs(dashboard.orders) do row:SetShown(i<=count) end
    dashboard.empty:SetText(not enabled and "Work Orders is disabled." or not W.guildKey and "Join a guild to see work orders." or count==0 and "No open orders." or "")
    dashboard.firstOrder:SetShown(enabled and W.guildKey~=nil and count==0 and not selected)
    RefreshDay(count,craftCount,owned)
    C.RefreshHelp()
end
local events=CreateFrame("Frame");events:RegisterEvent("GUILD_MOTD")
events:SetScript("OnEvent",function(_,_,message) W.RefreshGuildDashboard(message) end)
