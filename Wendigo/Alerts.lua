local _, W = ...
local plates, markers, sightings = {}, {}, {}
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
    sightings = {}
    for _, marker in pairs(markers) do marker:Hide() end
    if banner then banner:Hide() end
end

function W.ApplyAlertOptions()
    if W.RefreshWorkToastAppearance then W.RefreshWorkToastAppearance() end
    if not banner then return end
    if not W.settings.alerts then banner:Hide() end
    local style = W.settings.alertStyle
    local height=bannerText:GetStringHeight()
    banner:SetSize(650,math.max(style=="minimal" and 64 or 78,type(height)=="number" and height+24 or 0))
    banner:SetScale(W.settings.alertScale)
    banner:ClearAllPoints()
    if W.settings.alertPosition == "center" then banner:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    elseif W.settings.alertPosition == "bottom" then banner:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180)
    else banner:SetPoint("TOP", UIParent, "TOP", 0, -180) end
    W.StyleAppearance(banner,"alert",bannerText)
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
    bannerText:SetPoint("TOPLEFT", 56, -12)
    bannerText:SetPoint("TOPRIGHT", -56, -12)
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

local function Alert(record, source, playerName)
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

local function HealthBar(frame)
    if not VisibleFrame(frame) then return end
    for _, key in ipairs({ "health", "healthBar", "HealthBar" }) do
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

function W.StyleNameplateBorder(border,target,selected)
    local s=W.settings
    local thickness,style=s.nameplateThickness,s.nameplateBorderStyle
    local margin=s.nameplatePadding+thickness
    border:ClearAllPoints()
    border:SetPoint("TOPLEFT",target,"TOPLEFT",-margin,margin)
    border:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",margin,-margin)
    local level=target.GetFrameLevel and target:GetFrameLevel()
    if W.IsPublic(level) and type(level)=="number" then border:SetFrameLevel(level+8) end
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
    if not record or not W.settings.highlight then if marker then marker:Hide() end; return end
     
    if not marker then
        marker = W.CreateNameplateBorder(plate)
        markers[plate] = marker
    end
    local selected=false
    if W.settings.nameplateIconOnlyNotSelected or W.settings.nameplateFlashOnlyNotSelected then selected=NameplateSelected(unit) end
    W.StyleNameplateBorder(marker, BorderTarget(plate),selected)
    marker:Show()
end

function W.CheckUnit(unit, source)
    if not W.ModuleEnabled("blacklist") then return end
    local exists = UnitExists(unit)
    if not W.IsPublic(exists) or not exists then return end
    local isPlayer = UnitIsPlayer(unit)
    if not W.IsPublic(isPlayer) or not isPlayer then
        if source == "nameplate" then Mark(unit, nil) end
        return
    end
    if W.ObserveCombatUnit then W.ObserveCombatUnit(unit) end
    local ownFaction, otherFaction = W.UnitFaction("player"), W.UnitFaction(unit)
    if not ownFaction or not otherFaction or ownFaction == otherFaction then
        if source == "nameplate" then Mark(unit, nil) end
        return
    end
    local name = W.UnitName(unit)
    local guild=W.UnitGuild(unit) or (W.ObservedUnitGuild and W.ObservedUnitGuild(unit))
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
        if W.settings.alerts then Alert(record, source, name); seen.lastAlert = now; seen.ready = false end
    end
end

function W.Scan()
    if not W.settings then return end
    if not W.ModuleEnabled("blacklist") then W.ResetAlerts();return end
    for plate in pairs(markers) do
        if markers[plate]:IsShown() then markers[plate]:Hide() end
    end
    for unit in pairs(plates) do W.CheckUnit(unit, "nameplate") end
    W.CheckUnit("target", "target")
    W.CheckUnit("mouseover", "mouseover")
    local now = GetTime()
    for name, seen in pairs(sightings) do
        if now - seen.lastSeen > 15 and now - seen.lastAlert >= 60 then seen.ready = true end
        if now - seen.lastSeen > 600 then sightings[name] = nil end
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

function W.TestAlert()
    if not W.ModuleEnabled("blacklist") then return end
    Alert({ name = "Example-" .. W.realm, reason = "Test alert: this player is not added to your blacklist." }, "test")
end
