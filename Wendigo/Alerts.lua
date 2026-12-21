local _, W = ...
local plates, markers, sightings = {}, {}, {}
local scanID, styleID = 0, 0
local plateStyle = {}
for key, value in pairs(W.optionDefaults) do
    if key:match("^nameplate") then plateStyle[key] = value end
end

local function RefreshPlateStyle()
    for key, value in pairs(plateStyle) do
        if W.settings[key] ~= value then
            plateStyle[key] = W.settings[key]
            styleID = styleID + 1
        end
    end
end

local banner, bannerText, bannerAccent
local soundKits = { raid = "RAID_WARNING", ready = "READY_CHECK", alarm = "ALARM_CLOCK_WARNING_3", whisper = "UI_RAID_BOSS_WHISPER_WARNING" }

function W.PlayAlertSound(preview)
    if not W.settings then return end
    if not preview and (not W.settings.alerts or not W.settings.sound) then return end
    local shared=W.SharedSounds[W.settings.alertSound]
    if shared==1 then return end  
    if shared and type(PlaySoundFile)=="function" then
        local ok,played=pcall(PlaySoundFile,shared,W.settings.soundChannel)
        if ok and (played==true or played==1) then return end
    end
    if type(PlaySound)~="function" then return end
    local kit = SOUNDKIT and SOUNDKIT[soundKits[W.settings.alertSound]]
     
    PlaySound(kit or (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, W.settings.soundChannel)
end

function W.ResetAlerts()
    if next(sightings) then sightings = {} end
    for _, marker in pairs(markers) do if marker:IsShown() then marker:Hide() end end
    if banner and banner:IsShown() then banner:Hide() end
end

 
function W.FitBannerText(frame,minimum)
    local label=frame.text
    label:SetWidth(538)
    local height=label:GetStringHeight()
    local lines=label.GetNumLines and label:GetNumLines()
    local _,size=label:GetFont()
    if type(lines)=="number" and type(size)=="number" then
        height=math.max(tonumber(height) or 0,lines*(size+2))
    end
    frame:SetHeight(math.max(minimum,(tonumber(height) or 0)+24))
end

function W.ApplyAlertOptions()
    if W.RefreshWorkToastAppearance then W.RefreshWorkToastAppearance() end
    if not banner then return end
    if not W.settings.alerts then banner:Hide() end
    local style = W.settings.alertStyle
    banner:SetSize(650,78)
    banner:SetScale(W.settings.alertScale)
    banner:ClearAllPoints()
    if W.settings.alertPosition == "center" then banner:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    elseif W.settings.alertPosition == "bottom" then banner:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180)
    else banner:SetPoint("TOP", UIParent, "TOP", 0, -180) end
    W.StyleAppearance(banner,"alert",bannerText)
    W.FitBannerText(banner,style=="minimal" and 64 or 78)
    if banner.startedAt then banner.untilTime = banner.startedAt + W.settings.alertDuration end
end

local function CreateBanner()
    banner = CreateFrame("Frame", "WendigoGamingAlert", UIParent, "BackdropTemplate")
    banner.startedAt = false
    banner:SetFrameStrata("FULLSCREEN_DIALOG")
    banner:EnableMouse(false)
    banner:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bannerAccent = banner:CreateTexture(nil, "OVERLAY")
    banner.accent=bannerAccent
    bannerAccent:SetPoint("TOPLEFT", 0, 0)
    bannerAccent:SetPoint("BOTTOMLEFT", 0, 0)
    bannerAccent:SetWidth(3)
    W.ThemeColor(bannerAccent,"SetColorTexture","crimson")
    bannerText = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    banner.text=bannerText
    bannerText:SetPoint("CENTER",banner,"CENTER",0,1)
    bannerText:SetJustifyH("CENTER")
    bannerText:SetWordWrap(true)
    bannerText:SetTextColor(unpack(W.Theme.bone))
    W.ApplyAlertOptions()
    banner.icon=banner:CreateTexture(nil,"ARTWORK")
    banner.icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    banner.icon:SetSize(28,28);banner.icon:SetPoint("LEFT",16,0)
    banner:SetScript("OnUpdate",function(self)
        if type(self.untilTime)~="number" then return end
        local remaining=self.untilTime-GetTime()
        if remaining<=0 then self:Hide() else W.SetNotificationProgress(self,remaining,W.settings.alertDuration) end
    end)
    banner:Hide()
end

function W.BlacklistBannerText(player,guild,reason,private,observedGuild)
    local s=W.settings
    local heading=(private and "PERSONAL " or "")..(guild and "GUILD BLACKLIST" or "BLACKLIST")
    if s.alertDisplayPlayer and player and player~="" then heading=heading..": "..player end
    guild=guild or observedGuild
    if s.alertDisplayGuild and guild and guild~="" then heading=heading.." <"..guild..">" end
    local details=s.alertDisplayReason and reason and reason~="" and "\n"..reason or ""
    return heading..details
end
local function Alert(record, source, playerName, observedGuild)
    if not W.settings.alerts then return end
    local text
    if W.Kind(record) == "guild" then
        text = "GUILD BLACKLIST: " .. W.DisplayName(playerName) .. " <" .. W.DisplayName(record.name, "guild") .. "> detected"
    else
        text = "BLACKLIST: " .. W.DisplayName(record.name) .. " detected"
    end
    if record.scope=="personal" then text="PERSONAL "..text end
    local chatText = text .. (source == "nameplate" and "" or " (" .. source .. ")")
    if record.reason ~= "" then text = text .. "\n" .. record.reason; chatText = chatText .. "\n" .. record.reason end
    W.Print(chatText:gsub("\n", " - "))
    if not banner then CreateBanner() end
    local guild=W.Kind(record)=="guild"
    text=W.BlacklistBannerText(W.DisplayName(guild and playerName or record.name),guild and W.DisplayName(record.name,"guild") or nil,record.reason,record.scope=="personal",
        observedGuild and observedGuild~="" and W.DisplayName(observedGuild,"guild") or nil)
    bannerText:SetText(text)
    W.ApplyAlertOptions()
    banner:Show()
    banner.startedAt = GetTime()
    banner.untilTime = banner.startedAt + W.settings.alertDuration
    W.SetNotificationProgress(banner,W.settings.alertDuration,W.settings.alertDuration)
    W.PlayAlertSound()
end

local function ReadableFrame(frame)
    return W.IsPublic(frame) and (type(frame) == "table" or type(frame) == "userdata")
        and (not canaccesstable or type(frame) ~= "table" or canaccesstable(frame))
        and not (frame.IsForbidden and frame:IsForbidden())
end

local function VisibleFrame(frame)
    if not ReadableFrame(frame) or type(frame.IsVisible) ~= "function" then return false end
    local visible, alpha = frame:IsVisible(), frame.GetAlpha and frame:GetAlpha()
    return W.IsPublic(visible) and visible and W.IsPublic(alpha) and (type(alpha) ~= "number" or alpha > 0)
end

local healthBarKeys = { "health", "healthBar", "HealthBar" }
local function HealthBar(frame)
    if not VisibleFrame(frame) then return end
    for _, key in ipairs(healthBarKeys) do
        local bar = frame[key]
        if VisibleFrame(bar) then return bar end
    end
    local container = frame.HealthBarsContainer
    if ReadableFrame(container) and VisibleFrame(container.healthBar) then return container.healthBar end
end

local function BorderTarget(plate)
     
     
    if type(plate.GetChildren) == "function" then
        for _, child in ipairs({ plate:GetChildren() }) do
            local bar = HealthBar(child)
            if bar then return bar end
        end
    end
    return HealthBar(plate.UnitFrame) or HealthBar(plate) or plate
end

local function AnimateNameplate(border)
    local s=W.settings
    local pulse=s.nameplateFlashMinOpacity+(1-s.nameplateFlashMinOpacity)*(.5+.5*math.cos(GetTime()*s.nameplateFlashSpeed*2*math.pi))
    border.borderVisual:SetAlpha(s.nameplateBorderFlash and pulse or 1)
    border.icon:SetAlpha(s.nameplateIconOpacity*(s.nameplateIconFlash and pulse or 1))
end

function W.CreateNameplateBorder(parent)
    local border=CreateFrame("Frame",nil,parent);border:EnableMouse(false)
    border.borderVisual=CreateFrame("Frame",nil,border);border.borderVisual:SetAllPoints(border);border.borderVisual:EnableMouse(false)
    border.edges={};border.decorations={}
    for _,key in ipairs({"top","bottom","left","right"}) do border.edges[key]=border.borderVisual:CreateTexture(nil,"OVERLAY") end
    border.edges.top:SetPoint("TOPLEFT");border.edges.top:SetPoint("TOPRIGHT")
    border.edges.bottom:SetPoint("BOTTOMLEFT");border.edges.bottom:SetPoint("BOTTOMRIGHT")
    border.edges.left:SetPoint("TOPLEFT");border.edges.left:SetPoint("BOTTOMLEFT")
    border.edges.right:SetPoint("TOPRIGHT");border.edges.right:SetPoint("BOTTOMRIGHT")
    for i=1,8 do border.decorations[i]=border.borderVisual:CreateTexture(nil,"OVERLAY") end
    border.icon=border:CreateTexture(nil,"OVERLAY")
    return border
end

local function FrameLevel(target)
    local level=target.GetFrameLevel and target:GetFrameLevel()
    return W.IsPublic(level) and type(level)=="number" and level or false
end

function W.StyleNameplateBorder(border,target,selected,level)
    local s=W.settings
    local thickness,style=s.nameplateThickness,s.nameplateBorderStyle
    local margin=s.nameplatePadding+thickness
    border:ClearAllPoints()
    border:SetPoint("TOPLEFT",target,"TOPLEFT",-margin,margin)
    border:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",margin,-margin)
    if level == nil then level=FrameLevel(target) end
    if level then border:SetFrameLevel(level+8) end
    border.edges.top:SetHeight(thickness);border.edges.bottom:SetHeight(thickness)
    border.edges.left:SetWidth(thickness);border.edges.right:SetWidth(thickness)
    local color=W.NameplateColors[s.nameplateColor]
    for _,edge in pairs(border.edges) do
        edge:SetColorTexture(color[1],color[2],color[3],s.nameplateOpacity)
        edge:SetShown(style~="none" and style~="corners")
    end
    for _,part in ipairs(border.decorations) do part:Hide();part:ClearAllPoints();part:SetBlendMode("BLEND") end
    local function Outline(first,inset,size,opacity,blend)
        local points={{"TOPLEFT","TOPRIGHT","h"},{"BOTTOMLEFT","BOTTOMRIGHT","h"},{"TOPLEFT","BOTTOMLEFT","v"},{"TOPRIGHT","BOTTOMRIGHT","v"}}
        for i,points in ipairs(points) do
            local part=border.decorations[first+i-1]
            for j=1,2 do
                local point=points[j]
                part:SetPoint(point,border.borderVisual,point,inset*(point:find("RIGHT") and -1 or 1),inset*(point:find("TOP") and -1 or 1))
            end
            if points[3]=="h" then part:SetHeight(size) else part:SetWidth(size) end
            part:SetColorTexture(color[1],color[2],color[3],s.nameplateOpacity*opacity)
            part:SetBlendMode(blend or "BLEND");part:Show()
        end
    end
    if style=="double" then Outline(1,-3,1,1)
    elseif style=="glow" then Outline(1,-4,thickness+2,.12,"ADD");Outline(5,-2,thickness+1,.25,"ADD")
    elseif style=="corners" then
        local length=math.max(10,thickness*2+2)
        for i,point in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
            for j=1,2 do
                local part=border.decorations[(i-1)*2+j]
                part:SetPoint(point,border.borderVisual,point,0,0)
                part:SetSize(j==1 and length or thickness,j==1 and thickness or length)
                part:SetColorTexture(color[1],color[2],color[3],s.nameplateOpacity);part:Show()
            end
        end
    end
    local icon=border.icon
    icon:SetSize(s.nameplateIconSize,s.nameplateIconSize);icon:ClearAllPoints()
    icon:SetPoint("BOTTOM",border,"TOP",s.nameplateIconOffsetX,s.nameplateIconOffsetY)
    if s.nameplateIconStyle=="wendigo" then
        icon:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga")
        icon:SetTexCoord(385/2048,865/2048,350/2048,830/2048)
    elseif s.nameplateIconStyle=="warning" then
        icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew");icon:SetTexCoord(0,1,0,1)
    else
        icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons");icon:SetTexCoord(.75,1,.25,.5)
    end
    local showIcon=s.nameplateIcon and (not s.nameplateIconOnlyNotSelected or selected==false)
    icon:SetShown(showIcon);icon:SetAlpha(s.nameplateIconOpacity)
    border.borderVisual:SetAlpha(1)
    local flashBorder=s.nameplateBorderFlash and style~="none"
    local flashIcon=s.nameplateIconFlash and showIcon
    if (not s.nameplateFlashOnlyNotSelected or selected==false) and (flashBorder or flashIcon) then
        border:SetScript("OnUpdate",AnimateNameplate);AnimateNameplate(border)
    else border:SetScript("OnUpdate",nil) end
end

local function NameplateSelected(unit)
    local exists=UnitExists("target")
    if W.IsPublic(exists) and not exists then return false end
    if type(UnitIsUnit)~="function" then return end
    local ok,selected=pcall(UnitIsUnit,unit,"target")
    if ok and W.IsPublic(selected) then return selected==true or selected==1 end
     
end

local function Mark(unit, record)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
    local marker = markers[plate]
    if not record or not W.settings.highlight then if marker and marker:IsShown() then marker:Hide() end; return end
     
    if not marker then
        marker = W.CreateNameplateBorder(plate)
        markers[plate] = marker
    end
    local selected=false
    if W.settings.nameplateIconOnlyNotSelected or W.settings.nameplateFlashOnlyNotSelected then selected=NameplateSelected(unit) end
     
    marker.lastScan = scanID
    local target = BorderTarget(plate)
    local level = FrameLevel(target)
    local shown = marker:IsShown()
    if shown and marker.styleID == styleID and marker.barTarget == target
        and marker.unselected == (selected == false) and marker.barLevel == level then return end
    W.StyleNameplateBorder(marker, target, selected, level)
    marker.styleID, marker.barTarget = styleID, target
    marker.unselected, marker.barLevel = selected == false, level
    if not shown then marker:Show() end
end

function W.CheckUnit(unit, source, ownFaction)
    if not W.ModuleEnabled("blacklist") then return end
    local exists = UnitExists(unit)
    if not W.IsPublic(exists) or not exists then return end
    local isPlayer = UnitIsPlayer(unit)
    if not W.IsPublic(isPlayer) or not isPlayer then
        if source == "nameplate" then Mark(unit, nil) end
        return
    end
    local name, guild, otherFaction
    if W.ObserveCombatUnit then name, guild, otherFaction = W.ObserveCombatUnit(unit) end
    ownFaction = ownFaction or W.UnitFaction("player")
    if not name then otherFaction = W.UnitFaction(unit) end
    if not ownFaction or not otherFaction or ownFaction == otherFaction then
        if source == "nameplate" then Mark(unit, nil) end
        return
    end
    if not name then
        name = W.UnitName(unit)
        guild = W.UnitGuild(unit) or (W.ObservedUnitGuild and W.ObservedUnitGuild(unit))
    end
    local record = name and W.DetectionMatch(name,guild)
    if source == "nameplate" then Mark(unit, record) end
    if not record then return end
    local now = GetTime()
    local key = name .. ":" .. (record.scope or "guild") .. ":" .. W.Kind(record) .. ":" .. record.name
    local seen = sightings[key]
    if not seen then seen = { lastSeen = now, lastAlert = -1000 }; sightings[key] = seen end
     
    if now - seen.lastSeen > 15 and now - seen.lastAlert >= 60 then seen.ready = true end
    seen.lastSeen = now
    if seen.lastAlert == -1000 or seen.ready then
        if W.settings.alerts then Alert(record, source, name, guild); seen.lastAlert = now; seen.ready = false end
    end
end

function W.Scan()
    if not W.settings then return end
    if not W.ModuleEnabled("blacklist") then W.ResetAlerts();return end
    scanID = scanID + 1
    RefreshPlateStyle()
    local ownFaction = W.UnitFaction("player")
    for unit in pairs(plates) do W.CheckUnit(unit, "nameplate", ownFaction) end
    for _, marker in pairs(markers) do
        if marker.lastScan ~= scanID and marker:IsShown() then marker:Hide() end
    end
    W.CheckUnit("target", "target", ownFaction)
    W.CheckUnit("mouseover", "mouseover", ownFaction)
    local now = GetTime()
    for name, seen in pairs(sightings) do
        if now - seen.lastSeen > 15 and now - seen.lastAlert >= 60 then seen.ready = true end
        if now - seen.lastSeen > 600 then sightings[name] = nil end
    end
end

 
local function CheckPointedUnit(unit)
    if not W.ModuleEnabled("blacklist") then return end
    W.CheckUnit(unit, unit)
    local guid = UnitGUID(unit)
    if not W.IsPublic(guid) or type(guid) ~= "string" or not guid:match("^Player%-") then return end
    for token in pairs(plates) do
        local other = UnitGUID(token)
        if W.IsPublic(other) and other == guid then
            W.CheckUnit(token, "nameplate")
            return
        end
    end
end

function W.StartAlerts()
    local events = CreateFrame("Frame")
    for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_ENTERING_WORLD", "UNIT_FACTION" }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            plates[unit] = true
            W.CheckUnit(unit, "nameplate")
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            plates[unit] = nil
            Mark(unit, nil)
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            CheckPointedUnit("mouseover")
        elseif event == "PLAYER_TARGET_CHANGED" and not (W.settings.nameplateIconOnlyNotSelected or W.settings.nameplateFlashOnlyNotSelected) then
            CheckPointedUnit("target")
        elseif event == "PLAYER_ENTERING_WORLD" then
            plates = {}
            if W.ResetGuildTooltipCache then W.ResetGuildTooltipCache() end
            W.ResetAlerts()
            if C_NamePlate and C_NamePlate.GetNamePlates then
                for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
                    local token = plate.namePlateUnitToken
                    if W.IsPublic(token) and token then plates[token] = true end
                end
            end
            W.Scan()
        else W.Scan() end
    end)
    C_Timer.NewTicker(1, function()
        W.Scan()
        if banner and banner.untilTime and GetTime() > banner.untilTime then banner:Hide() end
    end)
end







