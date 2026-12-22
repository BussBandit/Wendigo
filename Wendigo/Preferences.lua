local _,W=...
local C=W.UIComponents
local frames=setmetatable({},{__mode="k"})
local combat,applying,started=false,false,false
local minimapButton,minimapLibrary,minimapData,lastMinimapVisible,dragging,libraryDragStop
local MINIMAP_ID="WendigoGaming"
local visibilityParentHooks=setmetatable({},{__mode="k"})
local visibilityPending

function W.CombatUIBlocked()
    local s=W.settings or W.optionDefaults
    if not s.hideInCombat then return false end
    if combat then return true end
    if type(InCombatLockdown)=="function" then
        local ok,value=pcall(InCombatLockdown)
        return ok and W.IsPublic(value) and (value==true or value==1)
    end
    return false
end

local function Block(frame,record,preserve)
    if not record.blocked then
        record.wasVisible=preserve and record.restore and frame:IsVisible() or false
        local mouse=type(frame.IsMouseEnabled)=="function" and frame:IsMouseEnabled()
        record.mouse=mouse~=false and mouse~=0
        record.blocked=true
    end
    frame:EnableMouse(false);frame:Hide()
end
local function Depth(frame)
    local depth=0
    for _=1,100 do
        if not frame or type(frame.GetParent)~="function" then break end
        frame=frame:GetParent();depth=depth+1
    end
    return depth
end
function W.ApplyCombatPreference()
    if applying then return end
    applying=true
    if W.CombatUIBlocked() then
         
        for frame,record in pairs(frames) do
            if not record.blocked then
                record.wasVisible=record.restore and frame:IsVisible() or false
                local mouse=type(frame.IsMouseEnabled)=="function" and frame:IsMouseEnabled()
                record.mouse=mouse~=false and mouse~=0;record.blocked=true
            end
        end
        for frame,record in pairs(frames) do Block(frame,record,false) end
        C.HideMenu();if C.RefreshHelp then C.RefreshHelp() end
    else
        local restore={}
        for frame,record in pairs(frames) do
            if record.blocked then
                record.blocked=false;frame:EnableMouse(record.mouse)
                if record.wasVisible then restore[#restore+1]=frame end
                record.wasVisible=false
            end
        end
        table.sort(restore,function(a,b) return Depth(a)<Depth(b) end)
        for _,frame in ipairs(restore) do frame:Show() end
        if #restore>0 then
            if W.RefreshUI then W.RefreshUI() end
            if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
            if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
            if W.RefreshPvP then W.RefreshPvP() end
            if W.RefreshLootUI then W.RefreshLootUI() end
        end
    end
    applying=false
end
function W.TrackCombatFrame(frame,restore)
    if frames[frame] then
        if restore==false then frames[frame].restore=false;frames[frame].wasVisible=false end
        return
    end
    local record={restore=restore~=false};frames[frame]=record
    frame:HookScript("OnShow",function()
        if W.CombatUIBlocked() then Block(frame,record,false) end
    end)
    if W.CombatUIBlocked() then Block(frame,record,false) end
end

local function MinimapClick(owner,button)
    if W.CombatUIBlocked() then return end
    if owner==minimapButton and not W.settings.minimapIcon then return end
    if button=="RightButton" then W.OpenOptions("general") else W.OpenModule("dashboard") end
end
local function MinimapTooltip(tooltip)
    tooltip:SetText("Wendigo Gaming")
    tooltip:AddLine("Left click: open Home. Right click: Options.",1,1,1)
    tooltip:AddLine("Drag to move; addon-button managers control grouped placement.",.7,.7,.7,true)
end
local function GetLibrary(name)
    if not LibStub then return end
    local ok,library=pcall(LibStub,name,true)
    if ok and type(library)=="table" then return library end
end
local function SaveMinimapAngle()
    local angle=minimapData and minimapData.minimapPos
    if type(angle)=="number" and angle==angle then W.settings.minimapAngle=math.floor(angle+.5)%360 end
end
local function OwnMinimapPlacement()
    if not minimapButton or minimapLibrary or minimapButton:GetParent()~=Minimap then return false end
    local point,relative=minimapButton:GetPoint(1)
    return not point or point=="CENTER" and relative==Minimap
end
local function PositionMinimap()
    if not OwnMinimapPlacement() then return end
    local angle=math.rad(W.settings.minimapAngle)
    local x,y=math.cos(angle),math.sin(angle)
    if type(GetMinimapShape)=="function" and GetMinimapShape()=="SQUARE" then
        local length=math.max(math.abs(x),math.abs(y));x,y=x/length,y/length
    end
    local width,height=Minimap:GetWidth(),Minimap:GetHeight()
    width=type(width)=="number" and width>0 and width or 160
    height=type(height)=="number" and height>0 and height or 160
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER",Minimap,"CENTER",x*(width/2+8),y*(height/2+8))
end
local function StopMinimapDrag()
    if not dragging or not minimapButton then return end
    dragging=false
    if minimapLibrary and type(libraryDragStop)=="function" then libraryDragStop(minimapButton)
    else minimapButton:SetScript("OnUpdate",nil) end
    SaveMinimapAngle()
end
local function RegisterLibraryButton()
    if minimapLibrary then return true end
    local icons,broker=GetLibrary("LibDBIcon-1.0"),GetLibrary("LibDataBroker-1.1")
    if not icons or not broker or type(icons.Register)~="function" or type(icons.GetMinimapButton)~="function"
        or type(broker.NewDataObject)~="function" then return false end
    local object=type(broker.GetDataObjectByName)=="function" and broker:GetDataObjectByName(MINIMAP_ID)
    if not object then
        object=broker:NewDataObject(MINIMAP_ID,{
            type="launcher",label="Wendigo Gaming",text="Wendigo Gaming",
            icon="Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga",
            iconCoords={385/2048,865/2048,350/2048,830/2048},
            OnClick=MinimapClick,OnTooltipShow=MinimapTooltip,
        })
    end
    if not icons:GetMinimapButton(MINIMAP_ID) then icons:Register(MINIMAP_ID,object,minimapData) end
    local button=icons:GetMinimapButton(MINIMAP_ID)
    if not button then return false end
    if minimapButton and minimapButton~=button then
         
        StopMinimapDrag();minimapButton:Hide();minimapButton:EnableMouse(false)
        minimapButton:SetAlpha(0);minimapButton:SetParent(UIParent)
    end
    minimapButton,minimapLibrary=button,icons
    minimapButton.Icon=minimapButton.icon
    _G.WendigoGamingMinimapButton=minimapButton  
    libraryDragStop=minimapButton:GetScript("OnDragStop")
    minimapButton:HookScript("OnDragStart",function() dragging=true end)
    minimapButton:HookScript("OnDragStop",function() dragging=false;SaveMinimapAngle() end)
    minimapButton:HookScript("OnHide",StopMinimapDrag)
    lastMinimapVisible=nil
    return true
end
local function CreateStandaloneButton()
    minimapButton=CreateFrame("Button","WendigoGamingMinimapButton",Minimap,"BackdropTemplate")
    minimapButton:SetSize(32,32);minimapButton:SetFrameLevel(Minimap:GetFrameLevel()+10)
    C.Backdrop(minimapButton,.012,.012,.018,1)
    local icon=minimapButton:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",3,-3);icon:SetPoint("BOTTOMRIGHT",-3,3)
    icon:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga")
    icon:SetTexCoord(385/2048,865/2048,350/2048,830/2048)
    minimapButton.icon,minimapButton.Icon=icon,icon
    minimapButton:RegisterForClicks("LeftButtonUp","RightButtonUp");minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnClick",MinimapClick)
    minimapButton:SetScript("OnEnter",function(self)
        W.ThemeColor(self,"SetBackdropBorderColor","crimson")
        GameTooltip:SetOwner(self,"ANCHOR_LEFT");MinimapTooltip(GameTooltip);GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave",function(self) W.ThemeColor(self,"SetBackdropBorderColor","iron");GameTooltip:Hide() end)
    minimapButton:SetScript("OnDragStart",function(self)
        if W.CombatUIBlocked() or not OwnMinimapPlacement() then return end
        dragging=true
        self:SetScript("OnUpdate",function()
            if W.CombatUIBlocked() then StopMinimapDrag();return end
            local x,y=GetCursorPosition();local cx,cy=Minimap:GetCenter();local scale=Minimap:GetEffectiveScale()
            if type(cx)~="number" or type(cy)~="number" or type(scale)~="number" or scale<=0 then return end
            W.settings.minimapAngle=math.floor(math.deg(math.atan2(y/scale-cy,x/scale-cx))+.5)%360
            minimapData.minimapPos=W.settings.minimapAngle;PositionMinimap()
        end)
    end)
    minimapButton:SetScript("OnDragStop",StopMinimapDrag);minimapButton:HookScript("OnHide",StopMinimapDrag)
    Minimap:HookScript("OnSizeChanged",PositionMinimap)
    PositionMinimap()
end
local function ApplyMinimapVisibility(wanted)
    minimapData.hide=not wanted
    if minimapLibrary then
        if wanted then
            if minimapButton:GetParent()==Minimap then minimapLibrary:Show(MINIMAP_ID) else minimapButton:Show() end
        else minimapLibrary:Hide(MINIMAP_ID) end
    else minimapButton:SetShown(wanted) end
end
function W.InitMinimapLauncher()
    if not W.settings or not Minimap then return end
    if not minimapData then
        if type(WendigoGamingDB.minimap)~="table" then WendigoGamingDB.minimap={} end
        minimapData=WendigoGamingDB.minimap
        local angle=minimapData.minimapPos
        if type(angle)~="number" or angle~=angle or angle<0 or angle>=360 then minimapData.minimapPos=W.settings.minimapAngle end
        SaveMinimapAngle();minimapData.hide=not W.settings.minimapIcon
    end
    if not RegisterLibraryButton() and not minimapButton then CreateStandaloneButton() end
    local wanted=W.settings.minimapIcon
    if minimapButton and lastMinimapVisible~=wanted then
        local owner=minimapButton:GetParent()
        if owner~=Minimap then
             
            visibilityPending=true
            if not visibilityParentHooks[owner] then
                visibilityParentHooks[owner]=true
                owner:HookScript("OnHide",function()
                    C_Timer.After(0,function()
                        if visibilityPending then
                            visibilityPending=nil;ApplyMinimapVisibility(W.settings.minimapIcon)
                        end
                    end)
                end)
            end
        end
        ApplyMinimapVisibility(wanted)
        lastMinimapVisible=wanted
    end
end
function W.RefreshLauncherPreferences()
    if not W.settings then return end
    if W.AttachGuildLauncher then W.AttachGuildLauncher() end
    W.InitMinimapLauncher()
    if minimapButton then
        local enabled=W.settings.minimapIcon and not W.CombatUIBlocked()
        minimapButton:EnableMouse(enabled);minimapButton:SetEnabled(enabled)
        if not enabled then StopMinimapDrag() end
         
    end
end
function W.ApplyGeneralPreferences()
    W.ApplyCombatPreference();W.RefreshLauncherPreferences()
    if W.settings and not W.settings.checkForUpdates and W.HideUpdatePopup then W.HideUpdatePopup() end
end
function W.StartPreferences()
    if started then return end
    started=true
    local events=CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_DISABLED");events:RegisterEvent("PLAYER_REGEN_ENABLED");events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent",function(_,event)
        if event=="ADDON_LOADED" then
            if not minimapLibrary then W.RefreshLauncherPreferences() end
        else combat=event=="PLAYER_REGEN_DISABLED";W.ApplyGeneralPreferences() end
    end)
    W.ApplyGeneralPreferences()
end
