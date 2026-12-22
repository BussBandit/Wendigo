local _,W=...
local C,T=W.UIComponents,W.Theme
local window
local definitions={{"dashboard","Home"},{"work_orders","Work Orders"},{"blacklist","Blacklist"},{"loot","Raid"},{"pvp","PvP"},{"options","Options"}}
W.modules={dashboard={label="Home",available=true},work_orders={label="Work Orders",available=true},
    blacklist={label="Blacklist",available=true},loot={label="Raid",available=true},pvp={label="PvP",available=true},options={label="Options",available=true}}

function W.RefreshMainSyncLabel()
    if not window then return end
    local text,state=W.GuildSyncStatus()
    if W.data and W.roster[W.player] then
        if state=="waiting" then text="Sync pending"
        elseif state=="busy" and text~="Checking shared records" then text="Syncing"
        elseif state=="error" then text="Sync issue" end
        if state~="ok" and W.lastSync then
            text=text.."  ·  Last activity "..W.DisplayDate("%H:%M %d/%m/%y",W.lastSync)
        end
    end
    if window.lastSyncLabel:GetText()~=text then window.lastSyncLabel:SetText(text) end
end
local function Identity()
    if not window then return end
    local total,online=0,0
    for _,info in pairs(W.guildPresence or {}) do total=total+1;if info.online then online=online+1 end end
    window.online:SetText(total>0 and (online.." online / "..total) or "")
    window.identity:SetText(W.DisplayName(W.player).." | "..(W.GuildRank() or (W.guildKey and "Roster pending" or "No guild")))
end
local function Fit() W.ApplyWindowPreferences() end
local function Build()
    window=CreateFrame("Frame","WendigoGamingMainWindow",UIParent,"BackdropTemplate")
    window:Hide();window:SetSize(882,778);window:SetPoint("CENTER");window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true);window:EnableMouse(true);window:SetMovable(true);window:RegisterForDrag("LeftButton")
    W.TrackAddonWindow(window)
    window:SetScript("OnDragStart",function(self) if not W.settings.windowLocked then self:StartMoving() end end);window:SetScript("OnDragStop",window.StopMovingOrSizing)
    C.Backdrop(window,0,0,0,1);W.CreateWindowArtwork(window,772,.055)
    local mark=window:CreateTexture(nil,"ARTWORK")
    mark:SetSize(34,34);mark:SetPoint("TOPLEFT",24,-13)
    mark:SetTexture("Interface\\AddOns\\Wendigo\\Media\\OverviewMark.tga")
    W.ThemeColor(mark,"SetVertexColor","crimson")
    window.title=C.Label(window,"WENDIGO GAMING",66,-20,"GameFontNormalLarge")
    window.identity=C.DirectoryLabel(window,"",350,-23,310,"GameFontHighlightSmall")
    window.identity:SetJustifyH("RIGHT")
    window.online=C.DirectoryLabel(window,"",670,-23,148,"GameFontHighlightSmall")
    window.online:SetJustifyH("RIGHT")
    window.title.journalTitle=true
    window.identity.journalMeta=true;window.online.journalMeta=true
    local rail=C.Divider(window,24,-94,834,1)
    local footer=C.Divider(window,24,-750,834,1)
    C.Button(window,"X",25,838,-18,function() window:Hide() end)
    window.body=CreateFrame("Frame",nil,window,"BackdropTemplate");window.body:SetPoint("TOPLEFT",16,-94);window.body:SetSize(850,660)
    window.body.flatSurface=true;C.Backdrop(window.body,.018,.018,.024,.86)
    window.moduleFrames={};window.navigationTabs={}
    local initialWidth=math.floor(834/#definitions)
    for i,definition in ipairs(definitions) do
        local id,label=definition[1],definition[2]
        local tab=C.NavigationTab(window,label,id,24+(i-1)*initialWidth,-66,initialWidth-2,function() W.OpenModule(id) end)
        tab.isModuleTab=true
        C.ButtonIcon(tab,id=="loot" and "raids" or id,true)
        tab:SetFrameLevel(window:GetFrameLevel()+100);window.navigationTabs[i]=tab
    end
    window.lastSyncLabel=C.Label(window,"",24,0,"GameFontDisableSmall")
    window.lastSyncLabel:SetWidth(318);window.lastSyncLabel:SetWordWrap(false);window.lastSyncLabel:SetJustifyH("LEFT")
    window.lastSyncLabel:ClearAllPoints();window.lastSyncLabel:SetPoint("BOTTOMLEFT",window,"BOTTOMLEFT",24,9)
    window.syncInfo=CreateFrame("Frame",nil,window)
    window.syncInfo:SetPoint("LEFT",window.lastSyncLabel,"LEFT",-3,0)
    window.syncInfo:SetSize(324,20);window.syncInfo:EnableMouse(true)
    C.Tooltip(window.syncInfo,"Guild sync",W.GuildSyncDetails,"ANCHOR_TOPLEFT")
    local version=C.Label(window,"v"..W.version,0,0,"GameFontDisableSmall");version:ClearAllPoints();version:SetPoint("BOTTOMRIGHT",-24,9)
    W.TrackThemeWidget(window,"journal",{mark=mark,version=version,rail=rail,footer=footer})
    window:SetScript("OnShow",function() Fit();Identity();W.RefreshMainSyncLabel();W.RefreshWindowArtwork(window);W.ShowUpdatePopup(window) end)
    window:SetScript("OnHide",function()
        C.HideMenu();W.HideUpdatePopup()
        for _,frame in pairs(window.moduleFrames) do frame:Hide() end
    end)
    table.insert(UISpecialFrames,"WendigoGamingMainWindow")
end

function W.AttachModuleWindow(id,frame)
    if W.CombatUIBlocked() then return false end
    if not window then Build() end
    if frame.embedded~=true then
        frame.embedded=true;frame:SetParent(window.body);frame:SetMovable(false);frame:SetClampedToScreen(false)
        W.TrackCombatFrame(frame)
        frame:SetScript("OnDragStart",nil);frame:SetScript("OnDragStop",nil)
        frame:SetFrameStrata("HIGH");frame:SetFrameLevel(window.body:GetFrameLevel()+3)
        W.ApplyWindowPreferences()
        frame:ClearAllPoints();frame:SetPoint("TOP",window.body,"TOP",0,id=="dashboard" and 0 or 40)
        frame:SetBackdropColor(0,0,0,0);frame:SetBackdropBorderColor(0,0,0,0)
        W.RefreshThemeFrame(frame)
        if type(frame.shellChrome)=="table" then for _,item in ipairs(frame.shellChrome) do item:Hide() end end
        if type(frame.artwork)=="table" or type(frame.artwork)=="userdata" then frame.artwork:Hide() end
        local name=frame:GetName()
        for i=#UISpecialFrames,1,-1 do if UISpecialFrames[i]==name then table.remove(UISpecialFrames,i) end end
        window.moduleFrames[id]=frame
    end
    C.HideMenu()
    for key,other in pairs(window.moduleFrames) do if key~=id then other:Hide() end end
    window.selectedModule,window.selectedNavigationTab=id,id
    for _,tab in ipairs(window.navigationTabs) do C.SelectButton(tab,tab.tabID==id) end
    W.RefreshMainWindow();window:Show()
end
function W.OpenModule(id)
    if W.CombatUIBlocked() then return false end
    if id=="home" then id="dashboard" elseif id=="raid" then id="loot" end
    if not W.settings or not W.modules[id] then return false end
    if not W.ModuleEnabled(id) then return false end
    if id=="loot" and not W.CanViewLoot() then return false end
    if id=="dashboard" then
        if not window then Build() end
        local dashboard=window.moduleFrames.dashboard or W.CreateGuildDashboard(window.body)
         
        local alreadyOpen=dashboard:IsVisible()
        W.AttachModuleWindow(id,dashboard);dashboard:Show()
        if alreadyOpen then W.RefreshGuildDashboard() end
        W.RequestRoster()
    elseif id=="blacklist" then W.OpenBlacklistWindow(true)
    elseif id=="work_orders" then W.OpenWorkOrdersWindow()
    elseif id=="loot" then W.OpenLootWindow()
    elseif id=="pvp" then W.OpenPvPWindow()
    elseif id=="options" then
        local context=window and window.selectedModule
        W.OpenOptions(context=="blacklist" and "blacklist" or context=="work_orders" and "work_orders" or context=="loot" and W.LootLeader() and "raids" or "general")
    end
    return true
end
function W.ToggleMainWindow()
    if window and window:IsShown() then window:Hide() else W.OpenModule("dashboard") end
end
function W.RefreshMainWindow()
    Identity();W.RefreshMainSyncLabel()
    if window then
        local count=0
        for _,tab in ipairs(window.navigationTabs) do if tab.tabID~="loot" or W.CanViewLoot() then count=count+1 end end
        local width=math.floor(834/count);local index=0
        for _,tab in ipairs(window.navigationTabs) do
            local visible=tab.tabID~="loot" or W.CanViewLoot();tab:SetShown(visible)
            if visible then
                tab.tabX,tab.tabY=24+index*width,-66;tab:SetWidth(width-2);index=index+1
                C.SelectButton(tab,window.selectedModule==tab.tabID)
                if not W.ModuleEnabled(tab.tabID) then tab:SetEnabled(false) end
            else tab:SetEnabled(false) end
        end
        if window.selectedModule=="loot" and not W.CanViewLoot() then W.OpenModule("dashboard") end
    end
end
function W.ApplyModulePreferences()
    if window and window:IsShown() and not W.ModuleEnabled(window.selectedModule) then W.OpenModule("dashboard") end
    W.RefreshMainWindow()
    if not W.ModuleEnabled("work_orders") and W.HideWorkOrderToast then W.HideWorkOrderToast() end
    if W.ModuleEnabled("work_orders") and W.ScanWorkKnowledge then W.ScanWorkKnowledge()
    elseif W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
end

local guildButton
local guildHosts,guildTabs=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
local guildTabKeys={"GuildInfoTab","GuildBenefitsTab","RosterTab","ChatTab"}
local function GuildFrameObject(frame)
    return W.IsPublic(frame) and (type(frame)=="table" or type(frame)=="userdata") and type(frame.SetPoint)=="function"
end
local function GuildSideButtons(host)
    local buttons,seen,columnX={},{},nil
    local function Add(button) if not seen[button] then seen[button]=true;buttons[#buttons+1]=button end end
    for _,key in ipairs(guildTabKeys) do
        local tab=host[key]
        if GuildFrameObject(tab) then
            Add(tab)
            if not columnX then
                local icon=GuildFrameObject(tab.Icon) and tab.Icon or tab
                local x=icon:GetCenter();local scale=type(icon.GetEffectiveScale)=="function" and icon:GetEffectiveScale() or host:GetEffectiveScale()
                if W.IsPublic(x) and type(x)=="number" and W.IsPublic(scale) and type(scale)=="number" then columnX=x*scale end
            end
        end
    end
    local function Visit(parent,depth)
        if type(parent.GetChildren)~="function" then return end
        for _,child in ipairs({parent:GetChildren()}) do
            if GuildFrameObject(child) and child~=guildButton then
                local isButton=type(child.IsObjectType)=="function" and child:IsObjectType("Button")
                if isButton then
                    local icon=GuildFrameObject(child.Icon) and child.Icon or child
                    local x=icon:GetCenter();local scale=type(icon.GetEffectiveScale)=="function" and icon:GetEffectiveScale() or host:GetEffectiveScale()
                    local width,height=icon:GetWidth(),icon:GetHeight()
                    if columnX and W.IsPublic(x) and type(x)=="number" and W.IsPublic(scale) and type(scale)=="number"
                        and W.IsPublic(width) and W.IsPublic(height) and type(width)=="number" and type(height)=="number"
                        and width>=16 and width<=80 and height>=16 and height<=80
                        and math.abs(x*scale-columnX)<=24*scale then Add(child) end
                elseif depth>0 then Visit(child,depth-1) end
            end
        end
    end
    Visit(host,1)
    return buttons
end
local function PlaceGuildButton(host)
    if not guildButton or guildButton:GetParent()~=host then return end
    local anchor,lowest
    for _,tab in ipairs(GuildSideButtons(host)) do
        if GuildFrameObject(tab) and tab:IsVisible() then
            local candidate=GuildFrameObject(tab.Icon) and tab.Icon or tab
            local ok,bottom=pcall(candidate.GetBottom,candidate)
            local scale=type(candidate.GetEffectiveScale)=="function" and candidate:GetEffectiveScale() or host:GetEffectiveScale()
            if ok and W.IsPublic(bottom) and type(bottom)=="number" and W.IsPublic(scale) and type(scale)=="number" then
                bottom=bottom*scale
                if not lowest or bottom<lowest then anchor,lowest=candidate,bottom end
            elseif not anchor then anchor=candidate end
        end
    end
    guildButton:ClearAllPoints()
    if anchor then guildButton:SetPoint("TOP",anchor,"BOTTOM",0,-18)
    else guildButton:SetPoint("TOPLEFT",host,"TOPRIGHT",4,-36) end
    guildButton:SetFrameLevel(host:GetFrameLevel()+10)
end
function W.AttachGuildLauncher()
    if not W.settings or not W.settings.guildIcon then
        if guildButton then guildButton:Hide() end
        return false
    end
    local host=GuildFrameObject(_G.CommunitiesFrame) and _G.CommunitiesFrame or _G.GuildFrame
    if not GuildFrameObject(host) then return false end
    if not guildButton then
        guildButton=CreateFrame("Button","WendigoGamingGuildButton",host,"BackdropTemplate")
        guildButton:SetSize(38,38);guildButton:EnableMouse(true);guildButton:RegisterForClicks("LeftButtonUp")
        C.Backdrop(guildButton,.012,.012,.018,1)
        local icon=guildButton:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("TOPLEFT",3,-3);icon:SetPoint("BOTTOMRIGHT",-3,3)
        W.SetWendigoIcon(icon)
        guildButton.Icon=icon
        guildButton:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","ADD")
        local highlight=guildButton:GetHighlightTexture()
        if highlight then highlight:SetAlpha(.12) end
        guildButton:SetScript("OnClick",function() W.OpenModule("dashboard") end)
        guildButton:SetScript("OnEnter",function(self) W.ThemeColor(self,"SetBackdropBorderColor","crimson") end)
        guildButton:SetScript("OnLeave",function(self) W.ThemeColor(self,"SetBackdropBorderColor","iron") end)
        C.Tooltip(guildButton,"Wendigo Gaming","Open the guild dashboard, Work Orders, Blacklist, Raid, PvP and Options.")
    else guildButton:SetParent(host) end
    if not guildHosts[host] then
        guildHosts[host]=true
        host:HookScript("OnShow",function()
            W.AttachGuildLauncher()
            C_Timer.After(0,W.AttachGuildLauncher)
            C_Timer.After(.15,W.AttachGuildLauncher)
        end)
        if type(hooksecurefunc)=="function" and type(host.UpdateCommunitiesTabs)=="function" then
            hooksecurefunc(host,"UpdateCommunitiesTabs",function() W.AttachGuildLauncher() end)
        end
    end
    for _,tab in ipairs(GuildSideButtons(host)) do
        if GuildFrameObject(tab) and not guildTabs[tab] then
            guildTabs[tab]=true
            local function Relayout() C_Timer.After(0,function() PlaceGuildButton(host) end) end
            tab:HookScript("OnShow",Relayout);tab:HookScript("OnHide",Relayout)
        end
    end
    PlaceGuildButton(host);guildButton:Show()
    local enabled=not W.CombatUIBlocked()
    guildButton:EnableMouse(enabled);guildButton:SetEnabled(enabled)
    return true
end

 
local function RemoveWheelBinding()
    if type(GetBindingKey)~="function" or type(GetBindingAction)~="function" or type(SetBinding)~="function" then return end
    if type(InCombatLockdown)=="function" and InCombatLockdown() then return false end
    local keys={GetBindingKey("WENDIGOGAMING_TOGGLE")};local changed=false
    for _,key in ipairs(keys) do
        if W.IsPublic(key) and type(key)=="string" and GetBindingAction(key)=="WENDIGOGAMING_TOGGLE" then
            local ok,cleared=pcall(SetBinding,key);if ok and cleared then changed=true end
        end
    end
    if changed and type(SaveBindings)=="function" and type(GetCurrentBindingSet)=="function" then pcall(SaveBindings,GetCurrentBindingSet()) end
    return true
end
local events=CreateFrame("Frame");events:RegisterEvent("PLAYER_LOGIN");events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent",function(self,event,name)
    if event=="PLAYER_LOGIN" or event=="PLAYER_REGEN_ENABLED" then
        if RemoveWheelBinding()==false then self:RegisterEvent("PLAYER_REGEN_ENABLED")
        elseif event=="PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
    end
    if event=="PLAYER_LOGIN" or event=="ADDON_LOADED" and (name=="Blizzard_Communities" or name=="Blizzard_GuildUI") then
        W.AttachGuildLauncher()
    end
end)
