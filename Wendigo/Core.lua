local addonName, W = ...
W.version = "0.35.5"  
W.isRelease = true  
local parchment = {id="parchment",name="Blizzlike Parchment",border="solid",edge="bronze",background="parchment",opacity=1,ink="ink",outline="none"}
W.optionDefaults = {
    hideInactivePlayers = true, reviewLootAwards = false, showLootBanner = true,
    lootRosterSort = "name", lootGroupByRole = false, raidDateFormat = "auto", timeFormat = "24h",
    lootDisplayItem = true, lootDisplayGroup = true, lootDisplayTime = true,
    blacklistEnabled = true, workOrdersEnabled = true, autoRecipeSync = true,
    alerts = true, sound = true, highlight = true, lfgHighlight = true,
    hideInCombat = true, checkForUpdates = true, guildIcon = true, minimapIcon = false, minimapAngle = 225,
    alertStyle = "obsidian", alertScale = 1, alertDuration = 6,
    alertPosition = "top", alertOpacity = parchment.opacity, alertSound = "raid", soundChannel = "Master",
    nameplateColor = "red", nameplateThickness = 3, nameplatePadding = 2, nameplateOpacity = 1,
    nameplateBorderStyle = "solid", nameplateIcon = false, nameplateIconStyle = "skull",
    nameplateIconSize = 24, nameplateIconOffsetX = 0, nameplateIconOffsetY = 22, nameplateIconOpacity = 1,
    nameplateBorderFlash = true, nameplateIconFlash = true, nameplateFlashSpeed = 2, nameplateFlashMinOpacity = .25,
    nameplateIconOnlyNotSelected = false, nameplateFlashOnlyNotSelected = false,
    dashboardPeriod = "all", leaderboardReverse = false,
    woNotify = true, woNotifyKnownOnly = true, woNotifySound = true,
    woNotifyChanges = true, woToast = true,
    woDisplayRecipe = true, woDisplayRequester = true, woDisplayTip = true,
    globalFont = "default", globalTheme = "blizzlike", windowArtworkOpacity = 1,
    windowScale = 1, windowFocusedOpacity = 1, windowUnfocusedOpacity = 1, windowLocked = false,
    alertFontFace = "inherit", alertFontOutline = parchment.outline, alertFontSize = 18, alertTextColor = parchment.ink,
    alertBorderMode = parchment.border, alertBorderColor = parchment.edge, alertBorderSize = 1,
    alertBackgroundColor = parchment.background, alertOverallOpacity = 1,
}
W.optionChoices = {
    raidDateFormat = {{"auto","Automatic (local)"},{"dmy","DD/MM/YYYY"},{"mdy","MM/DD/YYYY"},{"ymd","YYYY-MM-DD"}},
    timeFormat = {{"24h","24 hour"},{"12h","12 hour"}},
    lootRosterSort = {{"name","Alphabetical"},{"low","Lowest +1"},{"high","Highest +1"},{"role","Role"},{"class","Class"}},
    globalTheme = {{"wendigo","Wendigo"},{"frost","Frost"},{"verdant","Verdant"},{"gold","Gold"},{"blizzlike","Blizzlike"}},
    alertStyle = { { "obsidian", "Standard" }, { "crimson", "Crimson" }, { "minimal", "Minimal" } },
    alertPosition = { { "top", "Top" }, { "center", "Center" }, { "bottom", "Bottom" } },
    alertSound = { { "raid", "Raid warning" }, { "ready", "Ready check" }, { "alarm", "Alarm clock" }, { "whisper", "Boss whisper" } },
    soundChannel = { { "Master", "Master" }, { "SFX", "Sound effects" } },
    nameplateColor = { { "red", "Red" }, { "amber", "Amber" }, { "bone", "Bone white" }, { "violet", "Violet" } },
    nameplateBorderStyle = {{"solid","Solid"},{"double","Double line"},{"corners","Corner brackets"},{"glow","Glow"},{"none","None"}},
    nameplateIconStyle = {{"skull","Raid skull"},{"warning","Warning"},{"wendigo","Wendigo skull"}},
    dashboardPeriod = { { "week", "This week" }, { "month", "This month" }, { "all", "All time" } },
}
W.optionRanges = {
    minimapAngle = {min=0,max=359,factor=1,suffix=""},
    windowScale = {min=.5,max=1.5,factor=100,suffix="%"},
    windowFocusedOpacity = {min=.25,max=1,factor=100,suffix="%"},
    windowUnfocusedOpacity = {min=.1,max=1,factor=100,suffix="%"},
    windowArtworkOpacity = {min=0,max=1,factor=100,suffix="%"},
    alertBorderSize = {min=1,max=6,factor=1,suffix=" px"},
    alertOverallOpacity = {min=0.1,max=1,factor=100,suffix="%"},
    alertFontSize = {min=10,max=30,factor=1,suffix=" px"},
    alertScale = { min = 0.8, max = 1.4, factor = 100, suffix = "%" },
    alertDuration = { min = 3, max = 10, factor = 1, suffix = " seconds" },
    alertOpacity = { min = 0, max = 1, factor = 100, suffix = "%" },
    nameplateThickness = { min = 1, max = 6, factor = 1, suffix = " px" },
    nameplatePadding = { min = 0, max = 8, factor = 1, suffix = " px" },
    nameplateOpacity = { min = 0.2, max = 1, factor = 100, suffix = "%" },
    nameplateIconSize = {min=12,max=48,factor=1,suffix=" px"},
    nameplateIconOffsetX = {min=-80,max=80,factor=1,suffix=" px"},
    nameplateIconOffsetY = {min=0,max=80,factor=1,suffix=" px"},
    nameplateIconOpacity = {min=.2,max=1,factor=100,suffix="%"},
    nameplateFlashSpeed = {min=1,max=5,factor=1,suffix=""},
    nameplateFlashMinOpacity = {min=.1,max=.8,factor=100,suffix="%"},
}
W.NameplateColors = {
    red = { 1, 0.08, 0.12 }, amber = { 1, 0.65, 0.08 },
    bone = { 0.95, 0.92, 0.85 }, violet = { 0.8, 0.25, 1 },
}
W.FontFaces={arial="Fonts\\ARIALN.TTF",friz="Fonts\\FRIZQT__.TTF",morpheus="Fonts\\MORPHEUS.TTF",skurri="Fonts\\SKURRI.TTF"}
local fontChoices={{"default","Game default"},{"friz","Friz Quadrata"},{"arial","Arial Narrow"},{"morpheus","Morpheus"},{"skurri","Skurri"}}
for _,font in ipairs({{"lato","Lato","Lato-Regular.ttf"},{"carlito","Carlito","Carlito-Regular.ttf"},
    {"balthazar","Balthazar","Balthazar-Regular.ttf"},{"cinzel","Cinzel Decorative","CinzelDecorative-Regular.ttf"},
    {"firasans","Fira Sans","FiraSans-Regular.ttf"},{"firasanscondensed","Fira Sans Condensed","FiraSansCondensed-Regular.ttf"},
    {"alegreyasans","Alegreya Sans","AlegreyaSans-Regular.ttf"},{"spectral","Spectral","Spectral-Regular.ttf"},
    {"rajdhani","Rajdhani","Rajdhani-Regular.ttf"},{"fondamento","Fondamento","Fondamento-Regular.ttf"}}) do
    W.FontFaces[font[1]]="Interface\\AddOns\\Wendigo\\Media\\Fonts\\"..font[3]
    fontChoices[#fontChoices+1]={font[1],font[2]}
end
W.optionChoices.globalFont=fontChoices
for _,prefix in ipairs({"alert"}) do
    local faces={{"inherit","Global font"}}
    for _,choice in ipairs(fontChoices) do faces[#faces+1]=choice end
    W.optionChoices[prefix.."FontFace"]=faces
    W.optionChoices[prefix.."FontOutline"]={{"none","None"},{"outline","Outline"},{"thick","Thick outline"},{"mono","Monochrome outline"}}
    W.optionChoices[prefix.."BorderMode"]={{"preset","Use banner preset"},{"solid","Solid"},{"double","Double line"},{"bevel","Bevelled"},{"corners","Corner brackets"},{"none","None"}}
    W.optionChoices[prefix.."BorderColor"]={{"preset","Use banner preset"},{"iron","Iron"},{"bone","Bone white"},{"crimson","Crimson"},{"gold","Gold"},{"black","Black"}}
    W.optionChoices[prefix.."BackgroundColor"]={{"preset","Use banner preset"},{"black","Black"},{"charcoal","Charcoal"},{"crimson","Crimson"},{"none","None"}}
    W.optionChoices[prefix.."TextColor"]={{"bone","Bone white"},{"white","White"},{"gold","Gold"},{"crimson","Crimson"}}
end
W.AppearanceColors={black={0,0,0},charcoal={0.025,0.025,0.03},crimson={0.68,0.055,0.10},
    iron={0.23,0.23,0.25},bone={0.91,0.88,0.82},white={1,1,1},gold={1,0.76,0.23},
    ice={0.42,0.78,1},emerald={0.30,0.88,0.55},midnight={0.015,0.028,0.055},forest={0.015,0.045,0.028},
    ink={.18,.105,.045},bronze={.45,.255,.095},brass={.89,.66,.30},ivory={1,.91,.70}}
for _,prefix in ipairs({"alert"}) do
    for _,choice in ipairs({{"ice","Ice blue"},{"emerald","Emerald"}}) do
        table.insert(W.optionChoices[prefix.."BorderColor"],choice)
        table.insert(W.optionChoices[prefix.."TextColor"],choice)
    end
    for _,choice in ipairs({{"midnight","Midnight blue"},{"forest","Forest"},{"parchment","Parchment"},{"leather","Leather"}}) do table.insert(W.optionChoices[prefix.."BackgroundColor"],choice) end
    for _,choice in ipairs({{"ink","Dark ink"},{"ivory","Ivory"}}) do table.insert(W.optionChoices[prefix.."TextColor"],choice) end
    for _,choice in ipairs({{"bronze","Bronze"},{"brass","Brass"}}) do table.insert(W.optionChoices[prefix.."BorderColor"],choice) end
end
 
W.WorkAppearanceKeys={}
for key,value in pairs(W.optionDefaults) do
    if key:match("^alert[A-Z]") and key~="alertSound" then W.WorkAppearanceKeys[#W.WorkAppearanceKeys+1]=key end
end
for _,key in ipairs(W.WorkAppearanceKeys) do
    local own="wo"..key:sub(1,1):upper()..key:sub(2)
    W.optionDefaults[own]=key=="alertDuration" and 10 or W.optionDefaults[key]
    local loot="loot"..key:sub(1,1):upper()..key:sub(2)
    W.optionDefaults[loot]=W.optionDefaults[key]
    W.optionChoices[loot]=W.optionChoices[key]; W.optionRanges[loot]=W.optionRanges[key]
    W.optionChoices[own]=W.optionChoices[key];W.optionRanges[own]=W.optionRanges[key]
end
W.optionDefaults.alertDisplayPlayer=true
W.optionDefaults.alertDisplayGuild=true
W.optionDefaults.alertDisplayReason=true
W.AppearancePresets={
    {id="obsidian",name="Obsidian",border="solid",edge="iron",background="black",opacity=.90,ink="bone",outline="outline"},
    {id="bloodforged",name="Bloodforged",border="double",edge="crimson",background="charcoal",opacity=.94,ink="bone",outline="outline"},
    {id="frost",name="Frost",border="corners",edge="ice",background="midnight",opacity=.85,ink="ice",outline="outline"},
    {id="minimal",name="Minimal",border="none",edge="iron",background="none",opacity=0,ink="white",outline="thick"},
    parchment,
    {id="leather",name="Blizzlike Leather",border="solid",edge="brass",background="leather",opacity=1,ink="ivory",outline="none"},
}
local function PresetValues(preset,target)
    local values={}
    local targets=target=="both" and {"alert","woAlert"} or {target}
    for _,prefix in ipairs(targets) do
        values[prefix.."BorderMode"]=preset.border;values[prefix.."BorderColor"]=preset.edge
        values[prefix.."BackgroundColor"]=preset.background;values[prefix.."TextColor"]=preset.ink
        values[prefix.."FontOutline"]=preset.outline;values[prefix.."BorderSize"]=1
        values[prefix.."Opacity"]=preset.opacity
        values[prefix.."OverallOpacity"]=1
        values[prefix.."Style"]=preset.id=="minimal" and "minimal" or "obsidian"
    end
    return values
end
function W.AppearancePresetMatches(preset,target)
    if not W.settings or (target~="alert" and target~="lootAlert" and target~="woAlert") then return false end
    for key,value in pairs(PresetValues(preset,target)) do if W.settings[key]~=value then return false end end
    return true
end
function W.ApplyAppearancePreset(id,target)
    if not W.settings or (target~="alert" and target~="lootAlert" and target~="woAlert" and target~="both") then return false end
    local preset;for _,p in ipairs(W.AppearancePresets) do if p.id==id then preset=p end end
    if not preset then return false end
    local values=PresetValues(preset,target)
    for key,value in pairs(values) do if not W.ValidOption(key,value) then return false end end
     
    for key,value in pairs(values) do W.settings[key]=value end
    W.ApplyFonts()
    if W.ApplyAlertOptions then W.ApplyAlertOptions() end
    if target=="lootAlert" and W.RefreshLootBanner then W.RefreshLootBanner(true) end
    if W.RefreshOptions then W.RefreshOptions() end
    return true
end
local fontRegions=setmetatable({},{__mode="k"})
local outlines={none="",outline="OUTLINE",thick="THICKOUTLINE",mono="MONOCHROME,OUTLINE"}
local function ApplyFont(region,record)
    local settings=W.settings or W.optionDefaults
    local prefix=(record.group=="alert" or record.group=="woAlert" or record.group=="lootAlert") and record.group or nil
    local face=record.previewFace or (prefix and settings[prefix.."FontFace"] or "inherit")
    if face=="inherit" then face=settings.globalFont end
    if face=="default" and region.journalTitle==true and W.IsBlizzlikeTheme and W.IsBlizzlikeTheme() then face="cinzel" end
    local path=W.FontFaces[face] or record.path
    local size=record.size
    if record.group=="control" then size=size+2
    elseif record.group=="heading" then size=size*1.25 end
    if prefix then size=settings[prefix.."FontSize"]*(record.factor or 1) end
    local flags=prefix and outlines[settings[prefix.."FontOutline"]] or record.flags
    local ink=prefix and settings[prefix.."TextColor"]=="ink" or not prefix and W.IsParchmentText and W.IsParchmentText(region)
    local rosterName=region.rosterName==true
    if rosterName then flags=outlines.outline
    elseif ink and not prefix then flags="" end
    local ok,accepted=pcall(region.SetFont,region,path,size,flags)
    if not ok or accepted==false then pcall(region.SetFont,region,record.path,size,flags) end
    if ink or rosterName then region:SetShadowOffset(0,0)
    else region:SetShadowOffset(record.shadowX,record.shadowY) end
end
function W.TrackFont(region,template,group,factor)
    local record=fontRegions[region]
    if not record then
        local ok,path,size,flags=pcall(region.GetFont,region)
        record={path=ok and type(path)=="string" and path or "Fonts\\FRIZQT__.TTF",
            size=ok and type(size)=="number" and size or (template=="GameFontNormalLarge" and 18 or 12),flags=ok and type(flags)=="string" and flags or ""}
        local shadowOK,x,y=pcall(region.GetShadowOffset,region)
        record.shadowX=shadowOK and type(x)=="number" and x or 1;record.shadowY=shadowOK and type(y)=="number" and y or -1
        fontRegions[region]=record
    end
    if group then record.group=group;if factor then record.factor=factor end end
    ApplyFont(region,record);return region
end
function W.ApplyFonts()
    W.fontRevision=(W.fontRevision or 0)+1
    for region,record in pairs(fontRegions) do ApplyFont(region,record) end
end
function W.IsFontOption(key)
    return key=="globalFont" or key=="alertFontFace" or key=="woAlertFontFace" or key=="lootAlertFontFace"
end
function W.SetFontPreview(region,face)
    if not fontRegions[region] then W.TrackFont(region) end
    local record=fontRegions[region]
    record.previewFace=face
    ApplyFont(region,record)
end
local sharedLibrary,sharedSignature,sharedMediaRefreshQueued
local sharedSoundSignature,builtinSoundChoices=nil,W.optionChoices.alertSound
W.SharedSounds={}
function W.RefreshSharedFonts()
    if not LibStub then return false end
    local ok,library=pcall(LibStub,"LibSharedMedia-3.0",true)
    if not ok or type(library)~="table" or type(library.HashTable)~="function" then return false end
    if library~=sharedLibrary and type(library.RegisterCallback)=="function" then
        local registered=pcall(library.RegisterCallback,W,"LibSharedMedia_Registered",function(_,kind)
            if (kind~="font" and kind~="sound") or sharedMediaRefreshQueued then return end
            sharedMediaRefreshQueued=true
            C_Timer.After(0,function() sharedMediaRefreshQueued=false;W.RefreshSharedMedia() end)
        end)
        if registered then sharedLibrary=library end
    end
    local got,media=pcall(library.HashTable,library,"font")
    if not got or type(media)~="table" or not W.IsPublic(media) then return false end
    local names,paths,signature={},{},{}
    for name,path in pairs(media) do
        if W.IsPublic(name) and W.IsPublic(path) and type(name)=="string" and #name>0 and #name<=120 and not name:find("[%z\001-\031\127|]")
            and type(path)=="string" and #path<=512 and not path:find("[%z\001-\031\127|]") and (path:lower():match("%.ttf$") or path:lower():match("%.otf$")) then
            names[#names+1]=name;paths[name]=path
        end
    end
    table.sort(names)
    for _,name in ipairs(names) do signature[#signature+1]=name.."\001"..paths[name] end
    signature=table.concat(signature,"\002")
    if signature==sharedSignature then return false end
    sharedSignature=signature
    for key in pairs(W.FontFaces) do if key:sub(1,7)=="shared:" then W.FontFaces[key]=nil end end
    local choices,seen={},{}
    local function PathKey(path) return path:lower():gsub("/","\\") end
    for _,choice in ipairs(fontChoices) do
        choices[#choices+1]=choice
        if W.FontFaces[choice[1]] then seen[PathKey(W.FontFaces[choice[1]])]=true end
    end
    for _,name in ipairs(names) do
        local path,key=paths[name],"shared:"..name
        W.FontFaces[key]=path
        if not seen[PathKey(path)] then choices[#choices+1]={key,name.." (Shared)"};seen[PathKey(path)]=true end
    end
    W.optionChoices.globalFont=choices
    for _,prefix in ipairs({"alert","woAlert","lootAlert"}) do
        local faces={{"inherit","Global font"}}
        for _,choice in ipairs(choices) do faces[#faces+1]=choice end
        W.optionChoices[prefix.."FontFace"]=faces
    end
    if W.settings then
        W.ApplyFonts()
        if W.RefreshOptions then W.RefreshOptions() end
    end
    return true
end
function W.RefreshSharedSounds()
    if not LibStub then return false end
    local ok,library=pcall(LibStub,"LibSharedMedia-3.0",true)
    if not ok or type(library)~="table" or type(library.HashTable)~="function" then return false end
    local got,media=pcall(library.HashTable,library,"sound")
    if not got or type(media)~="table" or not W.IsPublic(media) then return false end
    local names,sounds,signature={},{},{}
    for name,value in pairs(media) do
        local valid=W.IsPublic(value) and ((type(value)=="number" and value>=1 and value<=4294967295 and value%1==0)
            or (type(value)=="string" and #value<=512 and not value:find("[%z\001-\031\127|]")
                and (value:lower():match("%.ogg$") or value:lower():match("%.mp3$"))))
        if valid and W.IsPublic(name) and type(name)=="string" and #name>0 and #name<=120 and not name:find("[%z\001-\031\127|]") then
            names[#names+1]=name;sounds[name]=value
        end
    end
    table.sort(names)
    for _,name in ipairs(names) do signature[#signature+1]=name.."\001"..type(sounds[name])..":"..tostring(sounds[name]) end
    signature=table.concat(signature,"\002")
    if signature==sharedSoundSignature then return false end
    sharedSoundSignature=signature
    local choices,seen={},{}
    W.SharedSounds={}
    for _,choice in ipairs(builtinSoundChoices) do choices[#choices+1]=choice end
    for _,name in ipairs(names) do
        local value,key=sounds[name],"shared:"..name
        W.SharedSounds[key]=value
        local identity=type(value)..":"..tostring(value):lower():gsub("/","\\")
        if not seen[identity] then choices[#choices+1]={key,name.." (Shared)"};seen[identity]=true end
    end
    W.optionChoices.alertSound=choices
    if W.settings and W.RefreshOptions then W.RefreshOptions() end
    return true
end
function W.RefreshSharedMedia()
    local fonts=W.RefreshSharedFonts()
    local sounds=W.RefreshSharedSounds()
    return fonts or sounds
end
function W.StyleTooltipFonts(tooltip)
    local name=tooltip:GetName()
    if type(name)~="string" or not name:match("^WendigoGaming") then return end
    for i=1,tooltip:NumLines() do
        for _,side in ipairs({"Left","Right"}) do
            local text=_G[name.."Text"..side..i]
            if text then W.TrackFont(text) end
        end
    end
end
local appearanceBorders=setmetatable({},{__mode="k"})
local function DecorateBorder(frame,mode,color,thickness)
    local border=appearanceBorders[frame]
    if mode~="double" and mode~="bevel" and mode~="corners" then if border then border:Hide() end;return end
    if not border then
        border=CreateFrame("Frame",nil,frame);border:SetAllPoints();border:EnableMouse(false);border.parts={}
        for i=1,8 do border.parts[i]=border:CreateTexture(nil,"OVERLAY") end
        appearanceBorders[frame]=border;frame.appearanceBorder=border
    end
    for _,part in ipairs(border.parts) do part:Hide();part:ClearAllPoints() end
    local function Edge(i,first,second,inset,axis,size,shade)
        local part=border.parts[i];part:SetPoint(first,inset*(first:find("RIGHT") and -1 or 1),inset*(first:find("TOP") and -1 or 1))
        part:SetPoint(second,inset*(second:find("RIGHT") and -1 or 1),inset*(second:find("TOP") and -1 or 1))
        if axis=="h" then part:SetHeight(size) else part:SetWidth(size) end
        part:SetColorTexture(math.min(1,color[1]*shade),math.min(1,color[2]*shade),math.min(1,color[3]*shade),1);part:Show()
    end
    if mode=="double" or mode=="bevel" then
        local inset=mode=="double" and -3 or 0
        local size=mode=="double" and 1 or thickness
        Edge(1,"TOPLEFT","TOPRIGHT",inset,"h",size,mode=="bevel" and 1.6 or 1)
        Edge(2,"BOTTOMLEFT","BOTTOMRIGHT",inset,"h",size,mode=="bevel" and 0.4 or 1)
        Edge(3,"TOPLEFT","BOTTOMLEFT",inset,"v",size,mode=="bevel" and 1.6 or 1)
        Edge(4,"TOPRIGHT","BOTTOMRIGHT",inset,"v",size,mode=="bevel" and 0.4 or 1)
    else
        local length=math.max(10,thickness*2+2)
        for i,point in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
            for j=1,2 do
                local part=border.parts[(i-1)*2+j];part:SetPoint(point,border,point,0,0)
                part:SetSize(j==1 and length or thickness,j==1 and thickness or length)
                part:SetColorTexture(color[1],color[2],color[3],1);part:Show()
            end
        end
    end
    border:Show()
end
function W.StyleAppearance(frame,prefix,text,status)
    local s=W.settings or W.optionDefaults
    local preset=s[prefix.."Style"] or "obsidian"
    local mode=s[prefix.."BorderMode"]
    local border=mode=="solid" or mode=="double" or mode=="preset" and preset~="minimal"
    local bg=s[prefix.."BackgroundColor"]
    local color=W.AppearanceColors[bg] or (preset=="crimson" and {0.22,0.015,0.035} or W.AppearanceColors.charcoal)
    local edge=W.AppearanceColors[s[prefix.."BorderColor"]] or W.AppearanceColors[preset=="crimson" and "crimson" or "iron"]
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile=border and "Interface\\Buttons\\WHITE8X8" or nil,edgeSize=s[prefix.."BorderSize"]})
    local journal=W.StyleJournalBanner(frame,bg,s[prefix.."Opacity"],border,prefix)
    W.StyleNotificationProgress(frame,bg)
    frame:SetBackdropColor(color[1],color[2],color[3],(journal or bg=="none") and 0 or s[prefix.."Opacity"])
    frame:SetBackdropBorderColor(edge[1],edge[2],edge[3],border and 1 or 0)
    frame:SetAlpha(s[prefix.."OverallOpacity"])
    if type(frame.accent)=="table" or type(frame.accent)=="userdata" then
        frame.accent:SetShown(not journal and preset~="minimal" and mode~="corners")
    end
    if text then
        W.TrackFont(text,nil,prefix)
        local key=s[prefix.."TextColor"]
        local ink=W.AppearanceColors[key] or (status=="different" and {1,0.35,0.70} or W.AppearanceColors.bone)
        text:SetTextColor(unpack(ink))

    end
    DecorateBorder(frame,mode,edge,s[prefix.."BorderSize"])
end
W.ranks = { ["warchief"] = true, ["chieftain"] = true, ["high overlord"] = true }
W.roster = {}
W.MAX_RECORDS = 2000  

function W.IsPublic(value)
    return not (issecretvalue and issecretvalue(value))
end

function W.ParseVersion(version)
    if not W.IsPublic(version) or type(version) ~= "string" or #version > 14 then return end
    local major, minor, patch = version:match("^(%d+)%.(%d+)%.(%d+)$")
    if not major then return end
    major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
    if major > 9999 or minor > 9999 or patch > 9999 or string.format("%d.%d.%d", major, minor, patch) ~= version then return end
    return { major, minor, patch }
end

function W.CompareVersions(left, right)
    local a, b = W.ParseVersion(left), W.ParseVersion(right)
    if not a or not b then return end
    for index = 1, 3 do
        if a[index] ~= b[index] then return a[index] > b[index] and 1 or -1 end
    end
    return 0
end

function W.GetNewerVersion()
    if W.settings and not W.settings.checkForUpdates then return end
    local info = WendigoGamingDB and WendigoGamingDB.versionInfo
    local latest = type(info) == "table" and info.latest
    if W.CompareVersions(latest, W.version) == 1 then return latest end
end

function W.CheckPeerVersion(version)
    if W.settings and not W.settings.checkForUpdates then return false end
    if not W.ParseVersion(version) or not WendigoGamingDB then return false end
    local info = WendigoGamingDB.versionInfo
    if type(info) ~= "table" then info = {}; WendigoGamingDB.versionInfo = info end
    if not W.ParseVersion(info.latest) or W.CompareVersions(version, info.latest) == 1 then info.latest = version end
    if W.RefreshUpdatePopup then W.RefreshUpdatePopup() end
    return true
end

local startupVersionNoticeQueued = false
local function QueueStartupVersionNotice()
    if startupVersionNoticeQueued then return end
    startupVersionNoticeQueued = true
     
     
    C_Timer.After(30, function()
        local newer = W.GetNewerVersion()
        if newer then
            W.Print("A newer version of Wendigo Gaming is available: v" .. newer .. " (installed: v" .. W.version .. "). Get the latest addon files from your guild.")
        end
    end)
end

function W.Trim(text)
    return (text or ""):match("^%s*(.-)%s*$")
end

function W.Clean(text, limit)
    text = W.Trim(text):gsub("[%z\001-\031\127|]", " ")  
    if #text > limit then
        local cut = limit + 1
        while cut > 1 and text:byte(cut) >= 128 and text:byte(cut) < 192 do cut = cut - 1 end
        text = text:sub(1, cut - 1)
    end
    return W.Trim(text)
end

function W.Normalize(name)
    if not W.IsPublic(name) or type(name) ~= "string" then return end
    name = W.Trim(name)
    if name == "" or #name > 100 then return end
     
    if not name:find("-", 1, true) then name = name:gsub("%s+", "-") end
    local character, realm = name:match("^([^%-]+)%-(.+)$")
    if not character then
        if name:find("-", 1, true) then return end
        character, realm = name, W.realm
    end
    if not realm or realm == "" then return end
    if character:find("[%c%s|%%:]") or realm:find("[%c|%%:]") then return end
     
    return string.lower(character .. "-" .. realm:gsub("%s", ""))
end

function W.DisplayName(name, kind)
    if type(name) ~= "string" then return "" end
    local realm = "-" .. string.lower(W.realm or "")
    if #realm > 1 and string.lower(name):sub(-#realm) == realm then
        name = name:sub(1, #name - #realm)
    elseif kind == "guild" then
        name = name:match("^(.*)%-[^%-]+$") or name
    end
     
    local legacy = string.lower(name):match("(%-camwowau%d+realm%d+pvp)$")
    if legacy then name = name:sub(1,-#legacy-1) end
    if kind ~= "guild" then name = name:gsub("-", " ") end
    return (name:gsub("(%S)(%S*)", function(first, rest) return string.upper(first) .. rest end))
end
local function GuildSearchText(text)
    return string.lower(W.Trim(text)):gsub("%s+"," ")
end
function W.GuildMemberMatches(text,filter)
    if not W.IsPublic(text) or type(text)~="string" then return {} end
    local query=GuildSearchText(text);if query=="" then return {} end
    local matches={}
    for name,member in pairs(W.roster) do
        if not filter or filter(name,member) then
            local label=W.DisplayName(name);local lower=GuildSearchText(label)
            local position=lower:find(query,1,true) or name:find(query,1,true)
            if position then matches[#matches+1]={name,label,prefix=position==1,rank=member.rank,class=member.class} end
        end
    end
    table.sort(matches,function(a,b)
        if a.prefix~=b.prefix then return a.prefix end
        local al,bl=GuildSearchText(a[2]),GuildSearchText(b[2]);if al~=bl then return al<bl end;return a[1]<b[1]
    end)
    return matches
end
function W.ResolveGuildMemberName(text,filter)
    if not W.IsPublic(text) or type(text)~="string" then return end
    local name=W.Normalize(text)
    if name and W.roster[name] and (not filter or filter(name,W.roster[name])) then return name end
    local query=GuildSearchText(text);local found
    for _,entry in ipairs(W.GuildMemberMatches(text,filter)) do
        if GuildSearchText(entry[2])==query then if found and found~=entry[1] then return end;found=entry[1] end
    end
    return found
end

function W.AllowedRank(rank)
    return W.IsPublic(rank) and type(rank) == "string"
        and W.ranks[string.lower(W.Trim(rank):gsub("%s+", " "))] == true
end

function W.LocalRealm()
    if type(W.realm)=="string" and W.realm~="" then return W.realm end
    local realm=type(W.guildKey)=="string" and W.guildKey:match("^([^:]+):")
    return realm or nil
end

function W.NormalizeGuild(name, realm)
    if not W.IsPublic(name) or type(name) ~= "string" or not W.IsPublic(realm) then return end
    name = W.Trim(name)
    if not realm then
        local guild, suffix = name:match("^(.*)%-([^%-]+)$")
        if guild then name, realm = guild, suffix else realm = W.LocalRealm() end
    end
    if type(realm) ~= "string" then return end
    realm = realm:gsub("%s", "")
    name = W.Trim(name)
    if name == "" or realm == "" or name:find("[%c|%%]") or realm:find("[%c|%%]") then return end
    local normalized = string.lower(name .. "-" .. realm)
    if #normalized > 160 then return end
    return normalized
end

function W.Kind(record)
    return record.kind or "player"  
end

function W.RecordKey(name, kind)
    return kind == "guild" and ("guild:" .. name) or name
end

function W.UnitName(unit)
    local name, realm = UnitFullName(unit)
    if not W.IsPublic(name) or not W.IsPublic(realm) or not name then return end
    if not realm or realm == "" then realm = W.LocalRealm() end
    if type(realm)~="string" or realm=="" then return end
    return W.Normalize(name .. "-" .. realm)
end

local guildTooltips,guildTooltipCount={},0
local function PublicTable(value)
    return W.IsPublic(value) and type(value)=="table" and (not canaccesstable or canaccesstable(value))
end
local function TooltipGuild(unit)
    if not C_TooltipInfo or type(C_TooltipInfo.GetUnit)~="function" then return end
    local player=UnitIsPlayer(unit)
    if not W.IsPublic(player) or not player then return end
    local guid=UnitGUID(unit)
    if not W.IsPublic(guid) or type(guid)~="string" or not guid:match("^Player%-") then return end
    local now=GetTime();local cached=guildTooltips[guid]
    if cached and now-cached.at<2 then return cached.guild or nil end
    if not cached then
        if guildTooltipCount>=512 then W.ResetGuildTooltipCache() end
        cached={}
        guildTooltips[guid]=cached
        guildTooltipCount=guildTooltipCount+1
    end
    cached.at,cached.guild=now,false
    local ok,data=pcall(C_TooltipInfo.GetUnit,unit)
    if not ok or not PublicTable(data) or not PublicTable(data.lines) then return end
    if not W.IsPublic(data.guid) or (data.guid~=nil and data.guid~=guid) then return end
    for i=1,math.min(#data.lines,8) do
        local line=data.lines[i]
        if PublicTable(line) and W.IsPublic(line.leftText) and type(line.leftText)=="string" then
            local text=line.leftText:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            local guild=text:match("^%s*<([^<>]+)>%s*$")
            if guild then
                local normalized=W.NormalizeGuild(W.Trim(guild),W.LocalRealm())
                if normalized then cached.guild=normalized;return normalized end
            end
        end
    end
end
function W.ResetGuildTooltipCache() guildTooltips,guildTooltipCount={},0 end

function W.UnitGuild(unit)
    local guild, _, _, realm = GetGuildInfo(unit)
    if W.IsPublic(guild) and type(guild)=="string" and guild~="" then
         
         
        if type(IsInInstance)=="function" then
            local ok,inside,kind=pcall(IsInInstance)
            if ok and W.IsPublic(inside) and W.IsPublic(kind) and inside and kind=="pvp" then realm=W.LocalRealm() end
        end
        if W.IsPublic(realm) then
            if not realm or realm=="" then realm=W.LocalRealm() end
            local normalized=W.NormalizeGuild(guild,realm)
            if normalized then return normalized end
        end
    end
    return TooltipGuild(unit)
end

function W.UnitFaction(unit)
    local faction = UnitFactionGroup(unit)
    if not W.IsPublic(faction) then return end
    if faction == "Alliance" or faction == "Horde" then return faction end
end

function W.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffc6283eWendigo Gaming:|r " .. message)
end

local function IsBussBandito(name)
    if not W.IsPublic(name) or type(name) ~= "string" then return false end
    return name == "buss-bandito" or name == "buss-bandito-" .. string.lower(W.realm or "")
end

function W.GuildRank(name)
    local member = W.roster[name or W.player]
    if not member then return nil end
    return member.rank
end

function W.CanEdit(name)
    return W.data ~= nil and W.AllowedRank(W.GuildRank(name))
end

function W.DashboardAllowedRank(rank)
    if not W.IsPublic(rank) or type(rank) ~= "string" then return false end
    rank = string.lower(W.Trim(rank))
    return rank == "warchief" or rank == "chieftain"
end

function W.CanManageDashboard(name)
    return W.data ~= nil and W.DashboardAllowedRank(W.GuildRank(name))
end

W.StatCorrectorIdentity = IsBussBandito

function W.CanCorrectStats(name)
    name = name or W.player
    return W.data ~= nil and W.roster[name] ~= nil and W.StatCorrectorIdentity(name)
end

function W.CleanDashboardMessage(text)
    text = W.Trim(text:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("[%z\1-\9\11-\31\127|]", " "))
    if #text > 500 then
        local cut = 501
        while cut > 1 and text:byte(cut) >= 128 and text:byte(cut) < 192 do cut = cut - 1 end
        text = W.Trim(text:sub(1, cut - 1))
    end
    return text
end

function W.ValidDashboard(record)
    if type(record) ~= "table" or (record.key ~= "message" and record.key ~= "priority") then return false end
    if type(record.actor) ~= "string" or W.Normalize(record.actor) ~= record.actor
        or type(record.rank) ~= "string" or #record.rank > 40 or W.Clean(record.rank, 40) ~= record.rank
        or not W.DashboardAllowedRank(record.rank)
        or type(record.revision) ~= "number" or record.revision < 1 or record.revision > 1099511627776 or record.revision % 1 ~= 0
        or type(record.updatedAt) ~= "number" or record.updatedAt < 1 or record.updatedAt > 1099511627776 or record.updatedAt % 1 ~= 0
        or type(record.value) ~= "string" then return false end
    if record.key == "message" then
        return record.targetKind == "" and #record.value <= 500 and W.CleanDashboardMessage(record.value) == record.value
    end
    if record.targetKind ~= "player" and record.targetKind ~= "guild" then return false end
    if record.value == "" then return true end  
    local normalized
    if record.targetKind == "guild" then normalized = W.NormalizeGuild(record.value) else normalized = W.Normalize(record.value) end
    return normalized == record.value
end

function W.GetDashboard(key)
    local record = W.data and W.data.dashboard and W.data.dashboard[key]
    if W.ValidDashboard(record) then return record end
end

function W.MergeDashboard(record)
    if not W.data or not W.ValidDashboard(record) then return false end
    local old = W.GetDashboard(record.key)
    if old then
        local newer
        if record.revision ~= old.revision then newer = record.revision > old.revision
        elseif record.actor ~= old.actor then newer = record.actor > old.actor
        elseif record.value ~= old.value then newer = record.value > old.value
        elseif record.targetKind ~= old.targetKind then newer = record.targetKind > old.targetKind
        elseif record.updatedAt ~= old.updatedAt then newer = record.updatedAt > old.updatedAt
        else newer = record.rank > old.rank end
        if not newer then return false end
    end
    W.data.clock = math.max(W.data.clock, record.revision)
    W.data.dashboard[record.key] = record
    W.SyncChanged('dashboard',record.key)
    return true
end

function W.SetDashboard(key, value, targetKind)
    if not W.CanManageDashboard() then W.Print("Only Warchief and Chieftain can update the dashboard."); return false end
    if type(value) ~= "string" or (key ~= "message" and key ~= "priority") then return false end
    if key == "message" then value, targetKind = W.CleanDashboardMessage(value), ""
    else
        targetKind = targetKind or "player"
        if targetKind ~= "player" and targetKind ~= "guild" then return false end
        if W.Trim(value) == "" then value = ""
        elseif targetKind == "guild" then value = W.NormalizeGuild(value)
        else value = W.Normalize(value) end
        if not value then W.Print("Enter a valid priority target name."); return false end
    end
    local record = { key = key, value = value, targetKind = targetKind, actor = W.player,
        rank = W.roster[W.player].rank, revision = W.data.clock + 1, updatedAt = GetServerTime() }
    if not W.MergeDashboard(record) then return false end
    if W.BroadcastDashboard then W.BroadcastDashboard(record) end
    if W.RefreshUI then W.RefreshUI() end
    W.Print(key == "message" and "Guild dashboard message updated." or "Guild priority target updated.")
    return true
end

function W.ValidOption(key, value)
    local default = W.optionDefaults[key]
    if default == nil then return false end
    if type(default) == "boolean" then return type(value) == "boolean" end
     
    if (W.IsFontOption(key) or key=="alertSound") and W.IsPublic(value) and type(value)=="string"
        and value:sub(1,7)=="shared:" and #value>7 and #value<=127 and not value:find("[%z\001-\031\127|]") then return true end
    local range = W.optionRanges[key]
    if range then return type(value) == "number" and value >= range.min and value <= range.max end
    for _, choice in ipairs(W.optionChoices[key] or {}) do
        if choice[1] == value then return true end
    end
    return false
end

function W.SetOption(key, value)
    if not W.settings or not W.ValidOption(key, value) then return false end
    local previous = W.settings[key]
    W.settings[key] = value
    if (key=="raidDateFormat" or key=="timeFormat") and previous~=value then
        local oldDate=key=="raidDateFormat" and previous or nil
        if oldDate and W.RefreshLootDateFormat then W.RefreshLootDateFormat(oldDate) end
        if W.RefreshRaidDateFormat then W.RefreshRaidDateFormat(oldDate) end
        if W.RefreshPvPDateFormat then W.RefreshPvPDateFormat(oldDate) end
        W.Notify()
    end
    if key=="lootRosterSort" or key=="lootGroupByRole" then
        if W.RefreshOptionControls then W.RefreshOptionControls(key) end
        if W.RefreshLootUI then W.RefreshLootUI() end
        return true
    end
    if key:match("^lootAlert") or key:match("^lootDisplay") or key=="showLootBanner" then W.RefreshLootBanner(true) end
    if key=="autoRecipeSync" and value and W.EnableAutomaticRecipeSync then W.EnableAutomaticRecipeSync() end
    if key=="blacklistEnabled" and not value and W.ResetCombat then W.ResetCombat() end
    if (key=="blacklistEnabled" or key=="workOrdersEnabled") and W.ApplyModulePreferences then W.ApplyModulePreferences() end
    if (key=="hideInCombat" or key=="checkForUpdates" or key=="guildIcon" or key=="minimapIcon") and W.ApplyGeneralPreferences then W.ApplyGeneralPreferences() end
    if key=="windowArtworkOpacity" and W.ApplyWindowAppearance then W.ApplyWindowAppearance() end
    if key=="globalTheme" and W.ApplyTheme then
        W.ApplyTheme();W.Notify()
        if previous~=value and W.OnThemeSelected then W.OnThemeSelected(value) end
    end
    if key:match("^window") and W.ApplyWindowPreferences then W.ApplyWindowPreferences() end
    if key=="globalFont" or key:find("Font",1,true) then W.ApplyFonts() end
    if W.ApplyAlertOptions then W.ApplyAlertOptions() end
    if W.Scan and (key=="blacklistEnabled" or key=="alerts" or key=="highlight" or key:match("^nameplate")) then W.Scan() end
    if W.RefreshLFG and (key=="blacklistEnabled" or key=="lfgHighlight") then W.RefreshLFG() end
    if W.RefreshOptions then W.RefreshOptions() end
    if W.RefreshOnboarding then W.RefreshOnboarding() end
    return true
end

function W.Notify()
    if W.RefreshUI then W.RefreshUI() end
    if W.RefreshPvP then W.RefreshPvP() end
    if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
    if W.Scan then W.Scan() end
    if W.RefreshLFG then W.RefreshLFG() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    if W.RefreshMainWindow then W.RefreshMainWindow() end
    if W.RefreshLootUI then W.RefreshLootUI() end
    if W.RefreshLootOptions then W.RefreshLootOptions(true) end
    if W.RefreshGuildMemberInputs then W.RefreshGuildMemberInputs() end
end

function W.ModuleEnabled(id)
    local s=W.settings or W.optionDefaults
    return id=="blacklist" and s.blacklistEnabled~=false or id=="work_orders" and s.workOrdersEnabled~=false or (id~="blacklist" and id~="work_orders")
end

local function GuildStorageKey(guild,guildRealm)
    local realm=W.IsPublic(guildRealm) and type(guildRealm)=="string" and guildRealm~="" and guildRealm
        or type(W.realm)=="string" and W.realm~="" and W.realm
    if realm then return realm..":"..guild end
     
     
    local previousRealm,previousGuild=(W.guildKey or ""):match("^(.-):(.*)$")
    if previousGuild==guild and previousRealm~="" then return W.guildKey end
    local candidate
    for key in pairs(WendigoGamingDB.guilds) do
        if type(key)=="string" then
            local savedRealm,savedGuild=key:match("^(.-):(.*)$")
            if savedGuild==guild and savedRealm~="" then
                if candidate then return ":"..guild end  
                candidate=key
            end
        end
    end
    return candidate or ":"..guild
end

function W.ActivateGuild()
    local guild, _, _, guildRealm = GetGuildInfo("player")
    if not guild then
        W.guildKey, W.data = nil, nil
    else
        local key = GuildStorageKey(guild,guildRealm)
        if key ~= W.guildKey then
            W.guildKey = key
            WendigoGamingDB.guilds[key] = WendigoGamingDB.guilds[key] or { records = {}, clock = 0 }
            W.data = WendigoGamingDB.guilds[key]
            W.data.stats = W.data.stats or {}
            W.data.matchups = W.data.matchups or {}
            if type(W.data.dashboard) ~= "table" then W.data.dashboard = {} end
            if type(W.data.recentKills) ~= "table" then W.data.recentKills = {} end
            if type(W.data.periodStats) ~= "table" then W.data.periodStats = {} end
            if type(W.data.periodMatchups) ~= "table" then W.data.periodMatchups = {} end
            if type(W.data.periodSeeded) ~= "table" then W.data.periodSeeded = {} end
            if type(W.data.killDeletions) ~= "table" then W.data.killDeletions = {} end
            if type(W.data.recentDeaths) ~= "table" then W.data.recentDeaths = {} end
            if type(W.data.deathDeletions) ~= "table" then W.data.deathDeletions = {} end
            if type(W.data.corrections) ~= "table" then W.data.corrections = {} end
            if type(W.data.workOrders) ~= "table" then W.data.workOrders = {} end
            if type(W.data.workClaims) ~= "table" then W.data.workClaims = {} end
            if W.PruneWorkOrders then W.PruneWorkOrders() end
            if W.PruneBounties then W.PruneBounties() end
            if W.PruneSuggestions then W.PruneSuggestions() end
            if W.RecoverBountyStore and key~=":"..guild then
                W.RecoverBountyStore(WendigoGamingDB.guilds[":"..guild])
                if W.RecoverSuggestionStore then W.RecoverSuggestionStore(WendigoGamingDB.guilds[":"..guild]) end
            end
            if W.PruneCorrections then W.PruneCorrections() end
            if W.PruneRecentKills then W.PruneRecentKills() end
            if W.PruneRecentDeaths then W.PruneRecentDeaths() end
            if W.PrunePeriodStats then W.PrunePeriodStats() end
            if W.PrunePeriodMatches then W.PrunePeriodMatches() end
        end
    end
end

function W.RefreshRoster()
    local previous,oldRoster,oldPlayer = W.guildKey,W.roster,W.player
    W.player = W.UnitName("player") or W.player
    W.ActivateGuild()
    W.roster = {}
    W.guildPresence = {}
    if W.data then
        local playerGUID = UnitGUID("player")
        for i = 1, GetNumGuildMembers() do
            local info = { GetGuildRosterInfo(i) }
            local name, rank, guid = info[1], info[2], info[17]
            local key = W.Normalize(name)
            if key then
                W.guildPresence[key]={online=W.IsPublic(info[9]) and info[9]==true and (not W.IsPublic(info[14]) or info[14]~=true)}
            end
            if key and W.IsPublic(rank) and type(rank) == "string" and W.Trim(rank) ~= "" then
                W.roster[key] = { rank = W.Trim(rank),inviteName=name,
                    offline=(W.IsPublic(info[9]) and info[9]==false) or (W.IsPublic(info[14]) and info[14]==true),
                    rankIndex=W.IsPublic(info[3]) and type(info[3])=="number" and info[3] or nil,
                    class=W.IsPublic(info[11]) and type(info[11])=="string" and info[11] or W.IsPublic(info[5]) and type(info[5])=="string" and info[5] or "" }
                if W.IsPublic(playerGUID) and playerGUID and W.IsPublic(guid) and guid == playerGUID then
                    W.player = key
                end
            end
        end
        if W.player and not W.roster[W.player] then
             
            local _, rank = GetGuildInfo("player")
            if W.IsPublic(rank) and type(rank) == "string" and W.Trim(rank) ~= "" then
                W.roster[W.player] = { rank = W.Trim(rank) }
            end
        end
    end
    if W.data and W.player then
        W.guildPresence[W.player]=W.guildPresence[W.player] or {}
        W.guildPresence[W.player].online=true
    end
    if previous ~= W.guildKey or oldPlayer~=W.player then
        W.guildMOTD=nil
        if W.ResetSync then W.ResetSync() end
        if W.ResetAlerts then W.ResetAlerts() end
        if W.ResetCombat then W.ResetCombat() end
    end
    local ready=W.data and W.roster[W.player]
    if ready and not W.initialPoll then
        W.initialPoll=true
        W.SeedPeriodStats()
        W.SeedMatchHistory()
        W.PublishWorkKnowledge()
        W.ScheduleSyncCheck(0)
    end
    if ready and W.SyncEngine then W.SyncEngine.RosterChanged(oldRoster) end
    if W.PvP then W.PvP.CheckRoster(oldRoster);W.PvP.RosterChanged() end
    W.Notify()
end

function W.RequestRoster()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
    elseif GuildRoster then GuildRoster() end
end

function W.ValidRecord(record)
    if type(record) ~= "table" or record.scope=="personal" then return false end
    local kind = W.Kind(record)
    if kind ~= "player" and kind ~= "guild" then return false end
    local normalized
    if kind == "guild" then normalized = W.NormalizeGuild(record.name) else normalized = W.Normalize(record.name) end
    local function ValidDate(value)
        return value == nil or (type(value) == "number" and value >= 1 and value <= 1099511627776 and value == math.floor(value))
    end
    return type(record.name) == "string" and normalized == record.name
        and type(record.actor) == "string" and W.Normalize(record.actor) == record.actor
        and W.AllowedRank(record.rank)
        and type(record.reason) == "string" and #record.reason <= 160
        and W.Clean(record.reason, 160) == record.reason
        and type(record.revision) == "number" and record.revision >= 1
        and record.revision <= 1099511627776 and record.revision == math.floor(record.revision)
        and type(record.deleted) == "boolean"
        and (record.createdBy == nil or (type(record.createdBy) == "string" and W.Normalize(record.createdBy) == record.createdBy))
        and ValidDate(record.createdAt) and ValidDate(record.updatedAt)
end

function W.RecordCount()
    local indexed=W.SyncCount("records")
    if indexed then return indexed end
    local count = 0
    if W.data then for _ in pairs(W.data.records) do count = count + 1 end end
    return count
end

function W.Newer(a, b)
    if not b then return true end
    if a.revision ~= b.revision then return a.revision > b.revision end
    if a.actor ~= b.actor then return a.actor > b.actor end
    if a.deleted ~= b.deleted then return a.deleted end
    if a.reason ~= b.reason then return a.reason > b.reason end
    if a.rank ~= b.rank then return a.rank > b.rank end
    if (a.createdBy or "") ~= (b.createdBy or "") then return (a.createdBy or "") > (b.createdBy or "") end
    if (a.createdAt or 0) ~= (b.createdAt or 0) then return (a.createdAt or 0) > (b.createdAt or 0) end
    return (a.updatedAt or 0) > (b.updatedAt or 0)
end

function W.Merge(record)
    if not W.data or not W.ValidRecord(record) then return false end
    local key = W.RecordKey(record.name, W.Kind(record))
    local old = W.data.records[key]
    if not old and W.RecordCount() >= W.MAX_RECORDS then return W.SyncFull("records") end
    W.data.clock = math.max(W.data.clock, record.revision)
    if not W.Newer(record, old) then return false end
    W.data.records[key] = record
    W.SyncChanged('records',key)
    return true
end

function W.Edit(name, reason, deleted, kind)
    if not W.ModuleEnabled("blacklist") then W.Print("Enable Blacklist in Options first.");return false end
    if not W.CanEdit() then W.Print("Only Warchief, Chieftain and High Overlord can edit. Wait for the guild roster if your rank has just changed."); return false end
    kind = kind or "player"
    if kind ~= "player" and kind ~= "guild" then return false end
    if kind == "guild" then name = W.NormalizeGuild(name) else name = W.Normalize(name) end
    if not name then W.Print(kind == "guild" and "Enter a valid guild name." or "Enter a valid player name (First Last)."); return false end
    local key = W.RecordKey(name, kind)
    local old = W.data.records[key]
    if not W.data.records[key] and W.RecordCount() >= W.MAX_RECORDS then W.Print("Blacklist storage is full (including removal history)."); return false end
    if deleted and (not W.data.records[key] or W.data.records[key].deleted) then W.Print("That " .. kind .. " is not on the blacklist."); return false end
    local record = { name = name, reason = W.Clean(reason or "", 160), deleted = deleted == true,
        kind = kind, revision = W.data.clock + 1, actor = W.player, rank = W.roster[W.player].rank,
        updatedAt = GetServerTime() }
    if old then
        record.createdBy, record.createdAt = old.createdBy, old.createdAt
    else
        record.createdBy, record.createdAt = W.player, record.updatedAt
    end
    if not W.Merge(record) then W.Print("Could not save this change."); return false end
    if W.BroadcastEdit then W.BroadcastEdit(record) end
    W.Notify()
    W.Print((deleted and "Removed " or "Saved ") .. W.DisplayName(name, kind) .. ".")
    return true
end

function W.Find(name, kind)
    local record = name and W.data and W.data.records[W.RecordKey(name, kind)]
    if record and not record.deleted then return record end
end

function W.UpdateEntry(original, name, reason, kind)
    if not W.CanManageDashboard() then return false end
    local old = W.Find(original, kind)
    if not old then W.Print("That blacklist entry is no longer available."); return false end
    if name == W.DisplayName(original, kind) then name = original
    elseif kind == "guild" then name = W.NormalizeGuild(name) else name = W.Normalize(name) end
    if not name then W.Print("Enter a valid " .. kind .. " name."); return false end
    if name == original then return W.Edit(original, reason, false, kind) end
    local key = W.RecordKey(name, kind)
    if W.Find(name, kind) then W.Print("That name is already on the blacklist."); return false end
    if not W.data.records[key] and W.RecordCount() >= W.MAX_RECORDS then W.Print("Blacklist storage is full."); return false end
    local rank, stamp, revision = W.roster[W.player].rank, GetServerTime(), W.data.clock + 1
    local replacement = { name = name, kind = kind, reason = W.Clean(reason or "", 160), deleted = false,
        actor = W.player, rank = rank, revision = revision, updatedAt = stamp, createdBy = old.createdBy, createdAt = old.createdAt }
    local removal = { name = original, kind = kind, reason = "", deleted = true, actor = W.player,
        rank = rank, revision = revision + 1, updatedAt = stamp, createdBy = old.createdBy, createdAt = old.createdAt }
    if not W.ValidRecord(replacement) or not W.ValidRecord(removal) then return false end
    W.Merge(replacement); W.Merge(removal)
    if W.BroadcastEdit then W.BroadcastEdit(replacement); W.BroadcastEdit(removal) end
    W.Notify()
    W.Print("Updated " .. W.DisplayName(name, kind) .. ". Combat totals remain attached to the original opponent names.")
    return true
end

 
 
local function RestoreBannerColors(settings)
    for _,prefix in ipairs({"alert","woAlert","lootAlert"}) do
        local background,text=prefix.."BackgroundColor",prefix.."TextColor"
        local hasBackground=W.ValidOption(background,settings[background])
        local hasText=W.ValidOption(text,settings[text])
        if hasBackground and not hasText and settings[background]~=parchment.background then
            settings[text]=settings[background]=="leather" and "ivory" or "bone"
        elseif hasText and not hasBackground and settings[text]~=parchment.ink then
            settings[background]="preset"
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then W.RefreshSharedMedia();return end
        WendigoGamingDB = WendigoGamingDB or {}
        local db = WendigoGamingDB
        db.healthProbe = nil  
        db.guilds, db.settings = db.guilds or {}, db.settings or {}
        W.settings = db.settings
        db.classicLayout = nil
        W.settings.compactRoster = nil
        W.settings.nameplateFlash,W.settings.nameplateFlashTarget=nil,nil  
        if not db.workAppearanceSeparated then
            for _,key in ipairs(W.WorkAppearanceKeys) do
                local own="wo"..key:sub(1,1):upper()..key:sub(2)
                if W.settings[own]==nil and key~="alertDuration" and key~="alertPosition" and W.ValidOption(key,W.settings[key]) then W.settings[own]=W.settings[key] end
            end
            db.workAppearanceSeparated=true
        end
        RestoreBannerColors(W.settings)
        for key in pairs(W.settings) do if type(key)=="string" and key:match("^war[A-Z]") then W.settings[key]=nil end end
        for key, value in pairs(W.optionDefaults) do
            if not W.ValidOption(key, W.settings[key]) then W.settings[key] = value end
        end
        if W.InitOnboarding then W.InitOnboarding() end
        W.ApplyFonts()
        W.RefreshSharedMedia()
        if W.ApplyTheme then W.ApplyTheme() end
        local realm = GetNormalizedRealmName and GetNormalizedRealmName()
        if not realm or realm == "" then realm = GetRealmName() end
        W.realm = realm:gsub("%s", "")
        W.player = W.UnitName("player")
        if W.InitPersonal then W.InitPersonal() end
        if W.InitMinimapLauncher then W.InitMinimapLauncher() end
        events:RegisterEvent("PLAYER_LOGIN")
        events:RegisterEvent("PLAYER_GUILD_UPDATE")
        events:RegisterEvent("GUILD_ROSTER_UPDATE")
    elseif event == "PLAYER_LOGIN" then
        W.RefreshSharedMedia()
        W.player = W.UnitName("player")
        QueueStartupVersionNotice()
        W.RefreshRoster()
        W.RequestRoster()
        if W.StartSync then W.StartSync() end
        if W.StartPreferences then W.StartPreferences() end
        if W.StartPrivateOrders then W.StartPrivateOrders() end
        if W.StartAlerts then W.StartAlerts() end
        if W.StartCombat then W.StartCombat() end
        if W.StartLFG then W.StartLFG() end
        if W.StartWorkOrders then W.StartWorkOrders() end
        W.Print("Loaded. Type /wg to open Wendigo Gaming.")
    elseif event == "PLAYER_GUILD_UPDATE" or event == "GUILD_ROSTER_UPDATE" then
        W.RefreshRoster()
        if event == "PLAYER_GUILD_UPDATE" then W.RequestRoster() end
    end
end)
