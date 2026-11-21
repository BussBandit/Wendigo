local _,W=...
local C,T=W.UIComponents,W.Theme
local dashboard
local function MOTD()
    if not W.guildKey then return "Join a guild to see its message of the day." end
    local text=W.guildMOTD
    if text==nil and type(GetGuildRosterMOTD)=="function" then local ok,value=pcall(GetGuildRosterMOTD);if ok and W.IsPublic(value) and type(value)=="string" then text=value end end
    return text==nil and "Waiting for the guild message..." or text=="" and "No guild message has been set." or text
end
function W.GuildDashboardStats()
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
        for id in pairs(W.GetWorkProfessions()) do if result.professions[id] then members[W.player][id]=true end end
    end
    for member,professions in pairs(members) do
        for id in pairs(professions) do
            local p=result.professions[id];p.members[#p.members+1]=member;p.count=p.count+1
        end
    end
    for _,p in pairs(result.professions) do table.sort(p.members) end
    return result
end
local function Card(parent,x,y,width,height)
    local card=CreateFrame("Frame",nil,parent,"BackdropTemplate");card:SetPoint("TOPLEFT",x,y);card:SetSize(width,height)
    C.Backdrop(card,.018,.018,.024,.94);return card
end
function W.CreateGuildDashboard(parent)
    if dashboard then return dashboard end
    dashboard=CreateFrame("Frame","WendigoGamingGuildDashboard",parent,"BackdropTemplate");dashboard:SetSize(850,660)
    local message=Card(dashboard,24,-24,588,126)
    C.Label(message,"GUILD MESSAGE OF THE DAY",16,-14,"GameFontNormalLarge")
    dashboard.motd=C.Label(message,"",16,-48,"GameFontNormal");dashboard.motd:SetSize(554,64);dashboard.motd:SetJustifyH("LEFT");dashboard.motd:SetJustifyV("TOP");dashboard.motd:SetWordWrap(true)
    local online=Card(dashboard,630,-24,196,126);C.Label(online,"MEMBERS ONLINE",16,-14,"GameFontHighlightSmall")
    dashboard.online=C.Label(online,"",16,-56,"GameFontNormalLarge")
    C.Label(dashboard,"Crafters Online",24,-178,"GameFontNormalLarge")
    dashboard.rows={}
    for i,profession in ipairs(W.WorkProfessions) do
        local id,label=profession[1],profession[2]
        local row=Card(dashboard,24+((i-1)%2)*412,-216-math.floor((i-1)/2)*72,390,60)
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("LEFT",12,0);row.icon:SetSize(32,32);row.icon:SetTexture(W.WorkProfessionIcon(id));row.icon:SetTexCoord(.07,.93,.07,.93)
        C.Label(row,label,58,-22,"GameFontNormal")
        row.count=C.Label(row,"0",0,0,"GameFontNormalLarge");row.count:ClearAllPoints();row.count:SetPoint("RIGHT",-16,0)
        row:EnableMouse(true);row.members={}
        C.Tooltip(row,label,function(self)
            local names={};for _,member in ipairs(self.members) do names[#names+1]=W.DisplayName(member) end
            return (#names>0 and table.concat(names,"\n") or "No reported crafters online.").."\n\nBased on shared profession records; offline members are excluded."
        end)
        dashboard.rows[id]=row
    end
    dashboard:SetScript("OnShow",W.RefreshGuildDashboard)
    return dashboard
end
function W.RefreshGuildDashboard(message)
    if W.IsPublic(message) and type(message)=="string" then W.guildMOTD=message end
    if not dashboard or not dashboard:IsVisible() then return end
    local stats=W.GuildDashboardStats();dashboard.stats=stats
    dashboard.motd:SetText(stats.motd);dashboard.online:SetText(stats.online.." / "..stats.total)
    for id,row in pairs(dashboard.rows) do
        local p=stats.professions[id];row.members=p.members;row.count:SetText(tostring(p.count))
        row.count:SetTextColor(unpack(p.count>0 and T.bone or T.muted))
    end
    C.RefreshHelp()
end
local events=CreateFrame("Frame");events:RegisterEvent("GUILD_MOTD")
events:SetScript("OnEvent",function(_,_,message) W.RefreshGuildDashboard(message) end)
