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
local function BuildDay()
    local d=dashboard
    d.dayTitle=C.Label(d,"My day",510,-174,"GameFontNormalLarge")
    d.day={}
    for i=1,4 do
        local row=CreateFrame("Button",nil,d);row:SetSize(316,48)
        row:SetPoint("TOPLEFT",510,-201-(i-1)*49);C.DirectoryRow(row)
        row.title=C.DirectoryLabel(row,"",6,-6,214)
        row.detail=C.DirectoryLabel(row,"",6,-26,214,"GameFontHighlightSmall")
        row.action=C.Button(row,"",90,224,-10,function() if row.run then row.run() end end)
        row:SetScript("OnClick",function() if row.run then row.run() end end)
        d.day[i]=row
    end
    d.lootButtons={}
    for i,raid in ipairs(W.LootRaids) do
        local button=C.Button(d,"",100,510+(i-1)*107,-409,function(self)
            local choices={}
            for _,entry in ipairs(W.LootPlayerRaids()) do
                local info=W.LootRaid(entry.raid)
                if info and info.base==raid[1] then choices[#choices+1]={entry,entry.teamName.." #"..info.group} end
            end
            local function Open(item) W.OpenRaidDirectory(item.team,item.raid,W.player) end
            if #choices==1 then Open(choices[1][1]) elseif #choices>1 then C.Pick(self,choices,nil,Open) end
        end)
        C.Tooltip(button,raid[2],"Your main spec total across teams. Open your raid group.")
        d.lootButtons[i]=button
    end
end
local function RefreshDay(craftCount,owned)
    local d,n=dashboard,0
    local function Add(title,detail,label,run)
        if n>=#d.day then return end
        n=n+1;local row=d.day[n]
        row.title:SetText(title);row.detail:SetText(detail);row.action:SetText(label);row.run=run
        C.Tooltip(row,title,detail)
    end
    local visible=W.CanViewLoot()
    if visible then
        local session,roll=W.LootTrackingState()
        if session and roll and not roll.direct and W.LootTrackingValid() and (roll.status=="rolling" or roll.status=="pending" or roll.status=="done") then
            Add(session.simulation and "Solo test" or "Loot roll",roll.drop.link,"Review",W.ShowLootRolls)
        end
        local title,detail=W.LootResumeLabel()
        if title then Add(title,detail,"Resume",W.OpenLootWindow) end
    end
    if W.ModuleEnabled("work_orders") and W.data then
        if W.NeedsRecipeSetup(owned) then
            Add("Orders I can craft","Load your profession recipes","Recipes",function() W.OpenOptions("work_orders","Recipes") end)
        else
            Add("Orders I can craft",craftCount.." open · learned recipes","Browse",W.OpenCraftableOrders)
        end
    end
    if W.ModuleEnabled("blacklist") then
        local recent=W.GroupedAttackers()[1]
        if recent then Add(W.DisplayName(recent.killer),#recent.events.." death"..(#recent.events==1 and "" or "s").." · "..date("%d %b %H:%M",recent.timestamp),"Review",W.ShowRecentAttackers) end
    end
    local entries=visible and W.LootPlayerRaids() or {}
    if n==0 and visible then Add("My raids",#entries.." assigned groups","Loot",W.OpenLootWindow) end
    d.dayTitle:SetShown(n>0 or #entries>0)
    for i,row in ipairs(d.day) do row:SetShown(i<=n) end
    local y=201+n*49
    for i,button in ipairs(d.lootButtons) do
        local id=W.LootRaids[i][1];local points
        for _,e in ipairs(entries) do if W.LootRaid(e.raid).base==id then points=e.points;break end end
        button:SetShown(points~=nil)
        if points then
            button:SetText(({"Onyxia","Hyjal","Barrow"})[i].."  "..W.LootPointsLabel(points))
            button:ClearAllPoints();button:SetPoint("TOPLEFT",510+(i-1)*107,-y)
        end
    end
    if #entries>0 then y=y+36 end
    y=n==0 and #entries==0 and 174 or y+12
    local function Place(f,x,top) f:ClearAllPoints();f:SetPoint("TOPLEFT",x,-top) end
    Place(d.orderTitle,510,y);Place(d.all,730,y-4);Place(d.emptyMark,606,y+38);Place(d.empty,510,y+79);Place(d.firstOrder,582,y+105)
    for i,row in ipairs(d.orders) do
        local top=y+38+(i-1)*78
        Place(row,510,top);row:SetShown(row:IsShown() and top+70<=636)
    end
end
function W.CreateGuildDashboard(parent)
    if dashboard then return dashboard end
    dashboard=CreateFrame("Frame","WendigoGamingGuildDashboard",parent,"BackdropTemplate")
    dashboard:SetSize(850,660)
    local banner=CreateFrame("Frame",nil,dashboard)
    banner:SetPoint("TOPLEFT",24,-24);banner:SetSize(802,116)
    local wash=banner:CreateTexture(nil,"BACKGROUND");wash:SetAllPoints()
    W.ThemeColor(wash,"SetColorTexture","crimson",.08)
    local scene=banner:CreateTexture(nil,"BACKGROUND",nil,1)
     
    scene:SetPoint("RIGHT");scene:SetSize(272,116)
    scene:SetTexture("Interface\\AddOns\\Wendigo\\Media\\OverviewForest-v2.tga","CLAMP","CLAMP","LINEAR")
    W.ThemeColor(scene,"SetVertexColor","crimson",.48)
    dashboard.landscape=scene
    W.TrackThemeWidget(banner,"banner",{scene=scene,wash=wash})
    local heading=C.Label(banner,"GUILD MESSAGE OF THE DAY",18,-17,"GameFontHighlightSmall")
    W.ThemeColor(heading,"SetTextColor","crimson")
    dashboard.motd=C.Label(banner,"",18,-42)
    dashboard.motd:SetSize(512,62);dashboard.motd:SetJustifyH("LEFT");dashboard.motd:SetJustifyV("TOP");dashboard.motd:SetWordWrap(true)
    banner:EnableMouse(true);C.Tooltip(banner,"Guild message of the day",MOTD)
    dashboard.heading=C.Label(dashboard,"Crafters online",24,-174,"GameFontNormalLarge")
    dashboard.profession=false
    dashboard.rows={}
    for i,profession in ipairs(W.WorkProfessions) do
        local id,label=profession[1],profession[2]
        local row=CreateFrame("Button",nil,dashboard)
        row:SetPoint("TOPLEFT",24+((i-1)%2)*224,-216-math.floor((i-1)/2)*63);row:SetSize(216,52)
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("LEFT",6,0);row.icon:SetSize(27,27);row.icon:SetTexture(W.WorkProfessionIcon(id));row.icon:SetTexCoord(.07,.93,.07,.93)
        C.DirectoryRow(row,false,row.icon)
        C.DirectoryLabel(row,label,42,-18,144)
        row.count=C.DirectoryLabel(row,"0",182,-18,30);row.count:SetJustifyH("RIGHT")
        row.members={}
        row:SetScript("OnClick",function() PickProfession(id) end)
        C.Tooltip(row,label,function(self)
            local names={};for _,member in ipairs(self.members) do names[#names+1]=W.DisplayName(member) end
            return #names>0 and table.concat(names,"\n") or "No crafters online."
        end,i%2==1 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        dashboard.rows[id]=row
    end
    dashboard.back=C.Button(dashboard,"All professions",135,322,-170,function() PickProfession(false) end)
    dashboard.members=C.DirectoryLabel(dashboard,"",26,-222,420);dashboard.members:SetHeight(300);dashboard.members:SetJustifyV("TOP");dashboard.members:SetWordWrap(true)
    local hover=CreateFrame("Frame",nil,dashboard);hover:SetAllPoints(dashboard.members);hover:EnableMouse(true);dashboard.memberHover=hover
    C.Tooltip(hover,"Online crafters",function() return dashboard.members:GetText() end)
    dashboard.request=C.Button(dashboard,"New order",140,24,-548,function()
        W.ShowCreateWorkOrder(nil,dashboard.profession)
    end,true)
    C.Divider(dashboard,486,-170,1,436)
    BuildDay()
    dashboard.orderTitle=C.Label(dashboard,"Open orders",510,-174,"GameFontNormalLarge")
    dashboard.all=C.Button(dashboard,"View all",96,730,-170,function() W.OpenWorkOrdersWindow(true) end)
    dashboard.orders={}
    for i=1,5 do
        local row=CreateFrame("Button",nil,dashboard)
        row:SetSize(316,70);row:SetPoint("TOPLEFT",510,-212-(i-1)*78)
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(30,30);row.icon:SetPoint("LEFT",5,0)
        C.DirectoryRow(row,false,row.icon)
        row.title=C.DirectoryLabel(row,"",46,-12,266)
        row.member=C.DirectoryLabel(row,"",46,-38,138,"GameFontHighlightSmall")
        row.tip=C.DirectoryLabel(row,"",184,-38,128,"GameFontHighlightSmall");row.tip:SetJustifyH("RIGHT")
        row:SetScript("OnClick",function(self) if self.guild==W.guildKey and self.id then W.ShowWorkOrderDetails(self.id) end end)
        dashboard.orders[i]=row
    end
    dashboard.empty=C.DirectoryLabel(dashboard,"",510,-245,316)
    dashboard.empty:SetJustifyH("CENTER")
    dashboard.emptyMark=C.EmptyMark(dashboard,"work_orders")
    dashboard.firstOrder=C.Button(dashboard,"Create work order",172,582,-275,function() W.ShowCreateWorkOrder() end,true)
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
        for _,r in ipairs(W.FilterWorkOrders("all","",0,false,"newest")) do
            if owned and W.CanCraftOrder(r,owned) then craftCount=craftCount+1 end
            if count<#dashboard.orders and W.WorkOrderView(r)=="open" then
                count=count+1;local row=dashboard.orders[count]
                row.id,row.guild=r.id,W.guildKey;row.title:SetText(r.title)
                row.icon:SetTexture(W.WorkRecipeIcon(r));row.member:SetText(W.DisplayName(r.owner));row.tip:SetText(W.WorkMoneyIcons(r.tipCopper))
            end
        end
    end
    dashboard.all:SetShown(enabled)
    for i,row in ipairs(dashboard.orders) do row:SetShown(i<=count) end
    dashboard.empty:SetText(not enabled and "Work Orders is disabled." or not W.guildKey and "Join a guild to see work orders." or count==0 and "No open orders." or "")
    dashboard.firstOrder:SetShown(enabled and W.guildKey~=nil and count==0 and not selected)
    dashboard.emptyMark:SetShown(count==0);RefreshDay(craftCount,owned)
    C.RefreshHelp()
end
local events=CreateFrame("Frame");events:RegisterEvent("GUILD_MOTD")
events:SetScript("OnEvent",function(_,_,message) W.RefreshGuildDashboard(message) end)
