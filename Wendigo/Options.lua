local _,W=...
local C,T=W.UIComponents,W.Theme
local window,panel
local recipePanels,syncPanels={},{}
function W.RefreshGuildSyncOptions()
    if not W.settings then return end
    for _,panel in ipairs(syncPanels) do
        if panel.page:IsVisible() then
            local status=W.GuildSyncStatus()
            if status~=panel.text then panel.label:SetText(status);panel.text=status end
            local choose=W.ModuleEnabled("work_orders") and not W.AutomaticRecipeSyncEnabled()
            if not choose then panel.once:SetChecked(false) end
            panel.once:SetShown(choose)
            panel.button:SetEnabled(W.data~=nil and W.roster[W.player]~=nil and not W.ManualSyncPending())
        end
    end
end
function W.RefreshRecipeSyncOptions(syncOnly)
    if not W.settings then return end
    local sent,received=W.RecipeSyncStatus()
    local latest=math.max(sent or 0,received or 0)
    local function Stamp(value) return value and W.DisplayDate("%H:%M %d/%m/%y",value) or "Never" end
    local pending=W.RecipeSyncPending()
    for _,entry in ipairs(recipePanels) do
        if not syncOnly and entry.page:IsVisible() then entry.RefreshProfessions() end
        entry.last:SetText("Last recipe sync: "..Stamp(latest>0 and latest or nil))
        entry.sent:SetText("Last sent: "..Stamp(sent));entry.received:SetText("Last received: "..Stamp(received))
        entry.status:SetText(not W.ModuleEnabled("work_orders") and "Work Orders is disabled." or not W.data and "Join a guild to share recipes."
            or not W.roster[W.player] and "Waiting for the guild roster." or pending and "Sending recorded recipes..." or W.recipeSyncError
            or entry.needsScan and "Open a profession below to load this character's recipes."
            or W.AutomaticRecipeSyncEnabled() and "Newly learned recipes share automatically." or "Automatic syncing is off. Use Sync all in General to share once.")
    end
end
local definitions={
    {"general","General",{"General"}},
    {"blacklist","Blacklist",{"Detection","Appearance"}},
    {"work_orders","Work Orders",{"Notifications","Appearance","Recipes"}},
    {"raids","Raid Teams",{"Teams","Schedules","Raid Leaders"}},
    {"loot","Loot",{"Audit","Behaviour","Appearance"}},
}
local function LeaderModule(id) return id=="raids" or id=="loot" end
local artworkFrames=setmetatable({},{__mode="k"})
function W.TrackWindowArtwork(frame,art,opacity)
    W.TrackAddonWindow(frame)
    frame.artwork=art;artworkFrames[frame]=opacity
    art:SetAlpha(opacity*(W.settings or W.optionDefaults).windowArtworkOpacity)
end
function W.ApplyWindowAppearance()
    local strength=(W.settings or W.optionDefaults).windowArtworkOpacity
    for frame,opacity in pairs(artworkFrames) do
        frame.artwork:SetAlpha(opacity*strength)
        frame.artwork:SetShown(frame.embedded~=true and not W.IsBlizzlikeTheme())
        if W.IsBlizzlikeTheme() and frame.embedded~=true then W.UpdateJournalMark(frame) end
    end
end
function W.RefreshWindowArtwork(frame)
    local art=frame.artwork
    if frame.embedded==true then if art then art:Hide() end;return end
    if not art then return end
    if W.IsBlizzlikeTheme() then art:Hide();return end
    art:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga")
    art:SetDrawLayer("BACKGROUND",1); art:SetTexCoord(0,1254/2048,0,1254/2048)
    W.ApplyWindowAppearance();art:Show()
end
function W.CreateWindowArtwork(frame,size,alpha)
    frame.artwork=frame:CreateTexture(nil,"BACKGROUND",nil,1)
    frame.artwork:SetSize(size,size); frame.artwork:SetPoint("CENTER",frame,"CENTER",0,0)
    W.TrackWindowArtwork(frame,frame.artwork,(alpha or 0.16)*0.6)
    W.RefreshWindowArtwork(frame)
end
local bannerPrompt
function W.OnThemeSelected(theme)
    if theme~="blizzlike" or W.CombatUIBlocked() then
        if bannerPrompt then bannerPrompt:Hide() end
        return
    end
    if not bannerPrompt then
        local f=CreateFrame("Frame","WendigoGamingBannerPrompt",UIParent,"BackdropTemplate")
        bannerPrompt=f
        f:Hide();f:SetSize(432,164);f:SetPoint("CENTER");f:SetClampedToScreen(true)
        f:SetFrameStrata("DIALOG");f:SetFrameLevel(200);f:EnableMouse(true)
        W.TrackCombatFrame(f,false);W.TrackAddonWindow(f)
        C.Backdrop(f,.015,.015,.022,1)
        local title=C.Label(f,"Match banners to Blizzlike?",24,-22,"GameFontNormalLarge")
        title:SetWidth(384);title:SetJustifyH("CENTER")
        W.PopupHeader(f,title,44)
        local message=C.Label(f,"Apply the Blizzlike Parchment preset to both Blacklist alerts and Work Order notifications?",24,-56)
        message:SetWidth(384);message:SetJustifyH("CENTER");message:SetWordWrap(true)
        C.Button(f,"Keep current banners",186,24,-113,function() f:Hide() end)
        C.Button(f,"Apply to both",186,222,-113,function()
            if f:IsShown() and W.IsBlizzlikeTheme() then W.ApplyAppearancePreset("parchment","both") end
            f:Hide()
        end,true)
        table.insert(UISpecialFrames,f:GetName())
    end
    bannerPrompt:Show()
end

local help={
    lootRosterSort="Choose the display order in Player details. The 40-player roster always keeps your assigned parties.",
    lootGroupByRole="Group the Player details list by main role before sorting. Party assignments stay the same.",
    blacklistEnabled="Enable Blacklist, its highlights, alerts and local combat tracking. Guild data continues to be received while disabled.",
    workOrdersEnabled="Enable Work Orders, its notifications and recipe sharing.",
    autoRecipeSync="Share loaded and newly learned recipes automatically. Turn off to keep future changes local and use Sync all in General to share once. Previously shared recipes remain visible to your guild.",
    hideInCombat="Hide Wendigo windows and disable launcher interaction during combat. Previously open windows return when combat ends. Nameplate warnings and alert banners remain active.",
    checkForUpdates="Check guild peers for new addon releases and show update notices. Turn off to suppress both chat notices and update popups; guild data still syncs.",
    guildIcon="Show the Wendigo launcher in the Guild & Communities window.",
    minimapIcon="Show the Wendigo minimap launcher. Drag it to change position; right click it to open Options.",
    windowArtworkOpacity="Adjust the Wendigo artwork and the skull burned into parchment. Set to zero to hide the artwork without fading text or controls.",
    globalTheme="Choose a theme for all modules. When switching to Blizzlike, you can also apply the parchment preset to both notification banners.",
    raidDateFormat=function()
        return "Your local calendar uses "..W.RaidDateHint()..". Automatic uses day first for Australian and New Zealand time zones. Choose a specific format to override automatic detection on this computer."
    end,
    timeFormat=function()
        return "Choose how times appear throughout Wendigo. You can enter either 20:00 or 8:00 PM when scheduling. Changing the clock keeps every event at the same instant."
    end,
    windowScale="Resize all Wendigo module windows and their popups. Large sizes are limited to fit your screen.",
    windowFocusedOpacity="Window opacity while the pointer is over a Wendigo window or you are typing in one of its fields.",
    windowUnfocusedOpacity="Window opacity when you are not interacting with any Wendigo window. Does not fade nameplates or notifications.",
    windowLocked="Prevent moving Wendigo windows. Size and opacity can still be adjusted.",
    globalFont="Font used across Wendigo Gaming. Shared fonts come from enabled addons such as EllesmereUI or BigWigs. Unavailable shared fonts use a fallback until their source loads. Game default restores original fonts; Blizzard's own UI is unchanged.",
    alertFontFace="Use the global font or override it for this module's alert text.",alertFontOutline="Choose how alert text is outlined.",alertFontSize="Base alert text size. Work Order notification text uses a proportional smaller size.",alertTextColor="Text colour for this module's notifications.",
    alertBorderMode="Follow the preset or choose solid, double-line, bevelled, corner-bracket or no borders.",alertBorderColor="Follow the selected banner preset or choose a border colour.",alertBorderSize="Thickness of the alert border when visible.",
    alertBackgroundColor="Follow the banner preset or choose a fill. None removes the background.",alertOverallOpacity="Opacity of the entire alert, including its text and border.",
    alerts="Show nearby opposite-faction blacklist warnings in chat and on screen.",sound="Play blacklist sounds while Personal alerts is enabled.",
    highlight="Show warnings on opposite-faction blacklist nameplates. Choose Blacklist nameplate in the Appearance preview to configure its border, icon and flashing.",
    lfgHighlight="Show same-faction blacklist warnings in the LFG and Who lists. Hover the warning icon for the reason.",
    alertStyle="Choose a banner layout. The background material and colours are set separately under Border & background.",alertScale="Resize this module's notifications.",alertPosition="Choose where this module's notifications appear on screen.",
    alertDuration="How long a warning stays on screen.",alertOpacity="Adjust how much of the world is visible behind a warning.",
    alertSound="Sound used by Blacklist and Work Order notifications. Shared sounds come from enabled addons; missing sounds fall back to Raid warning until their source loads. Preview sound is available under Blacklist > Detection.",
    soundChannel="Playback follows this WoW audio channel and its volume settings.",
    nameplateColor="Colour of the blacklist border.",nameplateThickness="Width of the border around a matching nameplate.",
    nameplatePadding="Space between the nameplate and its border.",nameplateOpacity="Transparency of the blacklist border.",
    nameplateBorderStyle="Choose a solid outline, double line, corner brackets, glow or no border. The overhead icon can be used without a border.",
    nameplateIcon="Show an icon above matching opposite-faction nameplates while Highlight nameplates is enabled.",
    nameplateIconStyle="Choose the icon above blacklisted enemy nameplates.",nameplateIconSize="Size of the overhead icon.",
    nameplateIconOffsetX="Move the icon left or right of the nameplate centre.",nameplateIconOffsetY="Height of the icon above the nameplate border. Increase this to clear player names.",
    nameplateIconOpacity="Opacity of the overhead icon.",nameplateBorderFlash="Flash the nameplate border. Animation runs only on visible warnings.",
    nameplateIconFlash="Flash the overhead icon when it is shown.",nameplateFlashSpeed="Number of pulses each second.",
    nameplateFlashMinOpacity="Lowest intensity during each pulse, relative to the selected border and icon opacity.",
    nameplateIconOnlyNotSelected="Hide the overhead icon while this player is your current target. It returns when you target someone else or clear your target.",
    nameplateFlashOnlyNotSelected="Stop flashing while this player is your current target. The border stays steady, and any enabled icon retains its own settings.",
    woNotify="Notify you when a new order matches one of your professions.",woNotifyKnownOnly="Limit new-order notifications to recipes you have recorded as learned.",
    woNotifySound="Play your selected alert sound for matching new orders.",woToast="Show a small notification you can click to open the order.",
    woNotifyChanges="Show local chat updates when one of your orders changes. Private orders notify their requester and selected crafter.",
    woDisplayRecipe="Show the recipe icon, recipe name and quantity in new-order notifications.",
    woDisplayRequester="Show who requested the work order in notifications.",
    woDisplayTip="Show the total tip with gold, silver and copper icons in notifications.",
}
local UX={}
local sectionPadding=10
function UX.Section(parent,title,x,y,width,height,centered)
     
    local left,span=x-sectionPadding,width+2*sectionPadding
    local fill=parent:CreateTexture(nil,"BACKGROUND",nil,2);fill:SetPoint("TOPLEFT",left,y)
    fill:SetSize(span,height);fill:SetColorTexture(.025,.025,.032,.93)
    W.TrackThemeWidget(fill,"section")
    local rule=parent:CreateTexture(nil,"BACKGROUND",nil,3);rule:SetPoint("TOPLEFT",left,y)
    rule:SetSize(span,1);W.ThemeColor(rule,"SetColorTexture","iron",.75)
    local heading=C.Label(parent,string.upper(title),x,y-10,"GameFontNormalLarge")
    if centered then heading:SetWidth(width);heading:SetJustifyH("CENTER") end
    return fill
end
function UX.Preview(parent,x,width,y,height,scene,selectable,module)
    local stage=CreateFrame("Frame",nil,parent,"BackdropTemplate");stage:SetPoint("TOPLEFT",x,y);stage:SetSize(width,height)
    C.Backdrop(stage,.012,.014,.019,1);stage:SetBackdropBorderColor(.19,.19,.22,1)
    stage.scene=scene;stage.samples={};C.Label(stage,"LIVE PREVIEW",12,-11,"GameFontHighlightSmall")
    local area=CreateFrame("Frame",nil,stage);area:SetPoint("TOPLEFT",12,-40);area:SetPoint("BOTTOMRIGHT",-12,18)
    local art=area:CreateTexture(nil,"BACKGROUND");art:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga")
    art:SetTexCoord(0,1254/2048,0,1254/2048);art:SetSize(height-40,height-40);art:SetPoint("CENTER");art:SetAlpha(.12)
    W.TrackThemeWidget(art,"artwork")
    for _,id in ipairs({"alert","toast"}) do
        local sample=id=="toast" and W.CreateWorkNotification(area,nil,true) or CreateFrame("Frame",nil,area,"BackdropTemplate")
        sample.ignoreThemeText=true
        if id=="toast" then sample.text=sample.body
        else
            sample:SetSize(650,78);sample:EnableMouse(false)
            sample.text=C.Label(sample,"BLACKLIST: Example Enemy\nRepeated attacks on guild members.",56,-12,"GameFontNormalLarge")
            sample.text:ClearAllPoints();sample.text:SetPoint("CENTER",sample,"CENTER",0,1);sample.text:SetJustifyH("CENTER");sample.text:SetWordWrap(true)
            sample.icon=sample:CreateTexture(nil,"ARTWORK");sample.icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
            sample.icon:SetSize(28,28);sample.icon:SetPoint("LEFT",16,0)
            sample.accent=sample:CreateTexture(nil,"OVERLAY");sample.accent:SetPoint("TOPLEFT");sample.accent:SetPoint("BOTTOMLEFT");sample.accent:SetWidth(3);W.ThemeColor(sample.accent,"SetColorTexture","crimson")
        end
        stage.samples[id]=sample
    end
    local plate=CreateFrame("Frame",nil,area,"BackdropTemplate");plate.ignoreGlobalTheme=true;plate:SetSize(240,22);plate:SetPoint("CENTER");plate:EnableMouse(false);C.Backdrop(plate,.05,.05,.06,1)
    plate.health=plate:CreateTexture(nil,"ARTWORK");plate.health:SetPoint("TOPLEFT",1,-1);plate.health:SetSize(190,20);plate.health:SetColorTexture(.20,.40,.28,1)
    local name=C.Label(plate,"Example Enemy",0,0);name:ClearAllPoints();name:SetPoint("BOTTOM",plate,"TOP",0,5)
    local hp=C.Label(plate,"80%",0,0);hp:ClearAllPoints();hp:SetPoint("CENTER")
    plate.border=W.CreateNameplateBorder(plate);stage.samples.plate=plate
    local choices=module=="work_orders" and {{"toast","Work Order notification"}} or module=="loot" and {{"alert","Loot roll"}} or {{"alert","Blacklist alert"},{"plate","Blacklist nameplate"}}
    local selector=C.Button(stage,"",230,width-242,-6,function(self)
        C.Pick(self,choices,stage.scene,function(id)
            stage.scene=id
            if type(stage.onSceneChanged)=="function" then stage.onSceneChanged(id) end
            stage:Refresh()
        end)
    end)
    C.Dropdown(selector);selector:SetShown(selectable~=false and #choices>1);stage.selector=selector
    local edit=C.Button(stage,"Edit appearance",140,width-(#choices>1 and 390 or 152),-6,function() W.OpenOptions(module or "blacklist","Appearance",stage.scene=="plate" and "Nameplates" or "Banner") end)
    edit:SetShown(selectable~=false);stage.editButton=edit;C.Tooltip(edit,"Edit this appearance","Open the settings for the previewed element.")
    local caption=C.Label(stage,"Scaled sample",0,0,"GameFontDisableSmall");caption:ClearAllPoints();caption:SetPoint("BOTTOMLEFT",12,6)
    function stage:Refresh()
        local s=W.settings or W.optionDefaults
        for id,sample in pairs(self.samples) do sample:SetShown(id==self.scene) end
        for _,choice in ipairs(choices) do if choice[1]==self.scene then selector:SetText(choice[2]) end end
        for _,id in ipairs({"alert","toast"}) do
            local prefix=id=="toast" and "woAlert" or module=="loot" and "lootAlert" or "alert"
            local sample=self.samples[id]
            if id=="toast" then
                W.LayoutWorkNotification(sample,{title="Runed Arcanite Rod",quantity=1,owner="Example-Crafter",professionID=333,recipeID=0,itemID=16207,tipCopper=51234,urgency="high"})
            else
                if module=="loot" then
                    sample.text:SetText(W.LootBannerText("Great-Horn Gauntlets","Onyxia's Lair #1","Main spec",15))
                    C.SetBannerIcon(sample.icon,132938);sample.icon:SetShown(s.lootDisplayItem)
                else
                    sample.text:SetText(W.BlacklistBannerText("Example Enemy","Example Guild","Repeated attacks on guild members."))
                end
                W.StyleAppearance(sample,prefix,sample.text)
                W.FitBannerText(sample,s[prefix.."Style"]=="minimal" and 64 or 78)
                W.SetNotificationProgress(sample,s[prefix.."Duration"],s[prefix.."Duration"])
            end
            local maxScale=math.min(.85*s[prefix.."Scale"],(width-48)/sample:GetWidth())
            sample:SetScale(math.min(maxScale,(height-74)/sample:GetHeight()))
            if id=="alert" then
                W.FitBannerText(sample,s[prefix.."Style"]=="minimal" and 64 or 78)
                sample:SetScale(math.min(maxScale,(height-74)/sample:GetHeight()))
            end
            sample:ClearAllPoints()
            local anchor=s[prefix.."Position"]=="top" and "TOP" or s[prefix.."Position"]=="bottom" and "BOTTOM" or "CENTER"
            sample:SetPoint(anchor,area,anchor,0,anchor=="TOP" and -8 or anchor=="BOTTOM" and 8 or 0)
        end
        W.StyleNameplateBorder(plate.border,plate,false);plate.border:SetShown(s.highlight)
        local margin=s.nameplatePadding+s.nameplateThickness+(s.nameplateBorderStyle=="glow" and 4 or s.nameplateBorderStyle=="double" and 3 or 0)
        local top=math.max(31,s.nameplateIcon and 11+margin+s.nameplateIconOffsetY+s.nameplateIconSize or 0)
        local bottom=11+margin
        local scale=math.min(1,(height-66)/(top+bottom),(width-48)/(240+margin*2+math.abs(s.nameplateIconOffsetX)))
        plate:SetScale(scale);plate:ClearAllPoints();plate:SetPoint("CENTER",area,"CENTER",0,(bottom-top)*scale/2)
    end
    stage:EnableMouse(true);C.Tooltip(stage,"Live appearance preview","Isolated sample data. Previewing never detects a player, sends a message or plays a sound. Samples are scaled to fit.")
    return stage
end
local function BuildOptions(root,pageWidth)
    pageWidth=pageWidth or 650
    local panelName=root:GetName()
    local directory=panelName=="WendigoGamingOptionsPanel"
    root.directory=directory
    local inset=directory and 150 or 0
    pageWidth=pageWidth-inset
    local panelLeft=directory and 24-sectionPadding or 24
    if directory then
        C.Divider(root,inset,-6,1,592)
        root.banner=C.StoryBand(root,"options",inset+panelLeft,-3,pageWidth-48,36,.19)
        root.banner.heading=C.StoryText(root.banner,"",sectionPadding,-10,pageWidth-188)
    end
    local fieldWidth=math.floor((pageWidth-96)/2)
    local columnStep=fieldWidth+24
    local function Column(x) return x==324 and 24+columnStep or x end
    local controls,pages,moduleTabs,categoryTabs={},{},{},{}
    root.optionPages,root.moduleTabs,root.categoryTabs=pages,moduleTabs,categoryTabs
    if not directory then
        local surface=root:CreateTexture(nil,"BACKGROUND",nil,2);surface:SetPoint("TOPLEFT",14,-80);surface:SetPoint("BOTTOMRIGHT",-14,28)
        surface:SetColorTexture(.012,.012,.018,.86)
        W.TrackThemeWidget(root,"surface",{background=surface})
    end
    local lastCategories={}
    local selectedModule,selectedCategory="general","General"
    local function Show(module,category,section)
        if module=="loot" and (category=="Teams" or category=="Raid Leaders" or category=="Schedules") then module="raids" end
        if LeaderModule(module) and not W.LootLeader() then module="general";category="General" end
        if module=="general" then category="General" end
        if module=="loot" and (category=="Windows" or category=="Appearance" and section=="Windows and rolls") then category="Behaviour" end
        if module=="blacklist" and category=="Sound" then category="Detection" end
        if module=="blacklist" then
            local aliases={["Alert style"]="Border & background",["Alert text"]="Text",Nameplates="Nameplates"}
            if aliases[category] then section=aliases[category];category="Appearance" end
        end
        local definition
        for _,d in ipairs(definitions) do if d[1]==module then definition=d end end
        definition=definition or definitions[1]; module=definition[1]
        category=category or lastCategories[module]
        if module=="raids" and category=="Raid Leaders" and not W.LootAdmin() then category="Teams" end
        local valid=false; for _,c in ipairs(definition[3]) do if c==category then valid=true end end
        category=valid and category or definition[3][1]
        selectedModule,selectedCategory=module,category
        if module=="raids" then W.RequestLootSync() end
        root.selectedModule,root.selectedCategory=module,category
        if directory then
            root.banner.heading:SetText(module=="general" and "General settings" or definition[2].."   /   "..category)
        end
        lastCategories[module]=category
        C.HideMenu()
        for key,button in pairs(moduleTabs) do C.SelectButton(button,key==module) end
        for key,page in pairs(pages) do page:SetShown(key==module..":"..category) end
        for key,list in pairs(categoryTabs) do for label,button in pairs(list) do C.SelectButton(button,key==module and label==category) end end
        local appearance=pages[module..":Appearance"]



        if category=="Appearance" and appearance and type(appearance.RevealSection)=="function" then appearance.RevealSection(section) end
        root.RefreshLootAccess()
        if root:IsVisible() then W.RefreshOptions() end
    end
    root.ShowCategory=Show
    local accessLeader,accessAdmin,accessModule
    function root.RefreshLootAccess()
        local leader,admin=W.LootLeader(),W.LootAdmin()
        if LeaderModule(selectedModule) and not leader then return Show("general","General") end
        if selectedModule=="raids" and selectedCategory=="Raid Leaders" and not admin then return Show("raids","Teams") end
        if accessLeader==leader and accessAdmin==admin and accessModule==selectedModule then return end
        if accessAdmin and not admin and selectedModule=="raids" then C.HideMenu() end
        accessLeader,accessAdmin,accessModule=leader,admin,selectedModule
        local count=0
        for _,d in ipairs(definitions) do if leader or not LeaderModule(d[1]) then count=count+1 end end
        local width=math.floor((pageWidth-48-(count-1)*6)/count)
        local x,y=24,-4
        for _,definition in ipairs(definitions) do
            local id=definition[1];local tab=moduleTabs[id];local visible=leader or not LeaderModule(id)
            tab:SetShown(visible)
            if visible then
                tab:ClearAllPoints()
                if directory then tab:SetPoint("TOPLEFT",6,y);tab:SetWidth(140);y=y-C.buttonHeight-5
                else tab:SetPoint("TOPLEFT",x,-8);tab:SetWidth(width);x=x+width+6 end
            end
            local columns=#definition[3]-(id=="raids" and not admin and 1 or 0)
            local categoryWidth=math.floor((pageWidth-48-(columns-1)*8)/columns)
            for i,name in ipairs(definition[3]) do
                local button=categoryTabs[id][name]
                if button then
                    local allowed=visible and (directory or id==selectedModule) and (name~="Raid Leaders" or admin)
                    button:SetShown(allowed)
                    if allowed then
                        button:ClearAllPoints()
                        if directory then button:SetPoint("TOPLEFT",18,y);button:SetWidth(128);y=y-C.buttonHeight-5
                        else button:SetPoint("TOPLEFT",24+(i-1)*(categoryWidth+8),-44);button:SetWidth(categoryWidth) end
                    end
                end
            end
            if visible then y=y-10 end
        end
    end
    for _,d in ipairs(definitions) do
        local id,label,categories=d[1],d[2],d[3]
        moduleTabs[id]=C.Button(root,label,140,24,-8,function() Show(id) end)
        moduleTabs[id].isOptionsTab=true
        C.ButtonIcon(moduleTabs[id],id,not directory)
        if directory then
            moduleTabs[id].label:ClearAllPoints();moduleTabs[id].label:SetPoint("LEFT",32,0)
        end
        categoryTabs[id]={}
        for i,category in ipairs(categories) do
            local page=CreateFrame("Frame",nil,root)
            page:SetPoint("TOPLEFT",inset,directory and -46 or (id=="general" and -66 or -124))
            page:SetPoint("BOTTOMRIGHT",0,id=="raids" and category=="Teams" and 8 or directory and 4 or 34);page.body=page
            if id~="general" and not directory then
                C.Label(page,string.upper(category),24,31,"GameFontNormalLarge")
                local rule=page:CreateTexture(nil,"BACKGROUND");rule:SetPoint("TOPLEFT",24,8);rule:SetSize(pageWidth-48,1);rule:SetColorTexture(.25,.20,.21,1)
            end
             
            local fixedLootPage=directory and LeaderModule(id) and category~="Teams"
            if not fixedLootPage and (not directory and pageWidth<750 or id=="general" or LeaderModule(id)) and category~="Appearance" then
                local scroll=CreateFrame("ScrollFrame",type(panelName)=="string" and panelName..id..i.."Scroll" or nil,page,"UIPanelScrollFrameTemplate")
                scroll:SetPoint("TOPLEFT",0,0);scroll:SetPoint("BOTTOMRIGHT",-24,0)
                local heights={General=812,Teams=670,Schedules=570,["Raid Leaders"]=570,Audit=568,Behaviour=424,Detection=426,Notifications=480,Recipes=558}
                local body=CreateFrame("Frame",nil,scroll);body:SetSize(pageWidth-24,heights[category] or 390);page.body=body;page.scroll=scroll
                scroll:SetScrollChild(body);scroll:EnableMouseWheel(true)
                scroll:SetScript("OnMouseWheel",function(self,delta) C.HideMenu();self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*40))) end)
                scroll:HookScript("OnVerticalScroll",C.HideMenu)
                W.TrackThemeWidget(scroll,"scrollEdges")
            end
            pages[id..":"..category]=page
            if id~="general" then
                categoryTabs[id][category]=C.Button(root,category,128,24,-44,function() Show(id,category) end)
                categoryTabs[id][category].isOptionsTab=true
                if directory then
                    local b=categoryTabs[id][category]
                    b.isJournalSubcategory=true
                    b.label:ClearAllPoints();b.label:SetPoint("LEFT",10,0)
                end
            end
        end
    end
    local function Page(module,category) return pages[module..":"..category].body end
    local function Toggle(parent,title,key,x,y)
        local control=C.Toggle(parent,title,key,Column(x),y);controls[#controls+1]=control;C.Tooltip(control,title,help[key]);return control
    end
    local function Setting(parent,title,key,x,y)
        local control=(W.optionRanges[key] and C.Slider or C.Choice)(parent,title,key,Column(x),y,fieldWidth)
        controls[#controls+1]=control;C.Tooltip(control,title,help[key] or help[key:gsub("^woAlert","alert"):gsub("^lootAlert","alert")])
        return control
    end
    local function Info(module,category,body)
        local page=pages[module..":"..category]
        page.help=C.Help(page,category,body,pageWidth-44,34)
        if directory then
            page.help:ClearAllPoints()
            page.help:SetPoint("RIGHT",root.banner,"RIGHT",-8,0)
        end
    end
    controls.appearancePreviews={}
    controls.visualPreviews={};controls.presetCards={}
    local function Scene(parent,y,height,scene,selectable,module)
        local stage=UX.Preview(parent,panelLeft,pageWidth-48,y,height,scene,selectable,module)
        controls.visualPreviews[#controls.visualPreviews+1]=stage;return stage
    end
    local general=Page("general","General")
    UX.Section(general,"Preferences",24,0,pageWidth-68,100)
    Toggle(general,"Hide in combat","hideInCombat",24,-36)
    Toggle(general,"Check for updates","checkForUpdates",324,-36)
    Toggle(general,"Guild & Community icon","guildIcon",24,-68)
    Toggle(general,"Minimap icon","minimapIcon",324,-68)
    UX.Section(general,"Guild sync",24,-112,pageWidth-68,72)
    local syncPanel={page=general}
    syncPanels[#syncPanels+1]=syncPanel
    general.guildSync=syncPanel
    syncPanel.label=C.DirectoryLabel(general,"",24,-156,pageWidth-244,"GameFontNormal")
    syncPanel.info=CreateFrame("Frame",nil,general)
    syncPanel.info:SetPoint("TOPLEFT",24,-148)
    syncPanel.info:SetSize(pageWidth-244,30)
    syncPanel.info:EnableMouse(true)
    C.Tooltip(syncPanel.info,"Guild sync",W.GuildSyncDetails,"ANCHOR_BOTTOMLEFT")
    syncPanel.once=C.Toggle(general,"Include my loaded recipes once",nil,24+columnStep,-115)
    syncPanel.once:SetScript("OnClick",nil)
    syncPanel.once:SetScript("OnShow",function(self) self:SetChecked(false) end)
    syncPanel.once:SetScript("OnHide",function(self) self:SetChecked(false) end)
    C.Tooltip(syncPanel.once,"One-time sharing","Share the recipes loaded on this character for this check only. Automatic sharing stays off. Previously shared recipes stay visible.")
    syncPanel.button=C.Button(general,"Sync all",148,pageWidth-206,-150,function()
        local ok,message=W.SyncAll(syncPanel.once:IsShown() and syncPanel.once:GetChecked()==true)
        if ok then syncPanel.once:SetChecked(false) else W.Print(message) end
        W.RefreshGuildSyncOptions()
    end)
    C.Tooltip(syncPanel.button,"Sync all","Wendigo checks automatically. Use this to compare shared guild data and repair missing records without reloading. Private orders are checked directly with the other player. Your personal settings and lists stay local.")
    general:HookScript("OnShow",W.RefreshGuildSyncOptions)
    UX.Section(general,"Global",24,-196,pageWidth-68,216)
    Setting(general,"Font","globalFont",24,-232)
    Setting(general,"Theme","globalTheme",324,-232)
    Setting(general,"Shared notification sound","alertSound",24,-292)
    Setting(general,"Playback channel","soundChannel",324,-292)
    Setting(general,"Date format","raidDateFormat",24,-352)
    Setting(general,"Time format","timeFormat",324,-352)
    UX.Section(general,"Window",24,-424,pageWidth-68,224)
    Setting(general,"Window size","windowScale",24,-462)
    Setting(general,"Background artwork","windowArtworkOpacity",324,-462)
    Setting(general,"Opacity when focused","windowFocusedOpacity",24,-534)
    Setting(general,"Opacity when not focused","windowUnfocusedOpacity",324,-534)
    Toggle(general,"Lock window position","windowLocked",24,-608)
    C.Tooltip(C.Button(general,"Reset window position",fieldWidth,24+columnStep,-608,W.CenterAddonWindows),"Reset window position","Centre Wendigo windows on screen. Your saved size, opacity and other settings are preserved.")
    UX.Section(general,"PvP signups",24,-660,pageWidth-68,134)
    general.signup=C.PvPDefaults(general,24,-702,pageWidth-72)
    C.DirectoryLabel(general,"For new signups on this character. You can change your role for each event.",24,-760,pageWidth-72,"GameFontHighlightSmall"):SetWordWrap(true)
    local detection=Page("blacklist","Detection")
    Toggle(detection,"Enabled","blacklistEnabled",24,0)
    local function DetectionColumn(x,title,action,section)
        UX.Section(detection,title,x+10,-54,fieldWidth-20,128,true)
        C.Button(detection,action,fieldWidth,x,-196,function() Show("blacklist","Appearance",section) end)
        return x+10
    end
    local highlights=DetectionColumn(24,"Highlights","Nameplate appearance","Nameplates")
    local nearby=DetectionColumn(24+columnStep,"Nearby alerts","Alert appearance","Banner")
    Toggle(detection,"Highlight nameplates","highlight",highlights,-94)
    Toggle(detection,"Highlight LFG","lfgHighlight",highlights,-138)
    Toggle(detection,"Personal alerts","alerts",nearby,-94)
    Toggle(detection,"Blacklist alert sound","sound",nearby,-138)
    for _,module in ipairs({"blacklist","work_orders","loot"}) do
        local prefix=module=="blacklist" and "alert" or module=="loot" and "lootAlert" or "woAlert"
        local appearance=Page(module,"Appearance")
        local previewHeight=module=="work_orders" and 200 or module=="loot" and 150 or 160
        appearance.preview=Scene(appearance,0,previewHeight,module=="work_orders" and "toast" or "alert",true,module)
        local presets=appearance.preview.editButton
        presets:SetText("Visual presets")
        presets:SetScript("OnClick",function(self)
            local choices,selected={},nil
            for _,preset in ipairs(W.AppearancePresets) do
                choices[#choices+1]={preset.id,preset.name}
                if W.AppearancePresetMatches(preset,prefix) then selected=preset.id end
            end
            C.Pick(self,choices,selected,function(id) W.ApplyAppearancePreset(id,prefix) end)
        end)
        C.Tooltip(presets,"Visual presets","Apply a preset to this module only. Fine-tune the settings below.")
        local scroll=CreateFrame("ScrollFrame",type(panelName)=="string" and panelName..module.."AppearanceScroll" or nil,appearance,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",0,-previewHeight-18);scroll:SetPoint("BOTTOMRIGHT",-24,0)
        W.TrackThemeWidget(scroll,"scrollEdges")
        appearance.scroll,appearance.sections,appearance.contents=scroll,{},{}
        local alertScene=module=="work_orders" and "toast" or "alert"
        local function View(scene,height)
            local content=CreateFrame("Frame",nil,scroll);content:SetSize(pageWidth-24,height);content:Hide()
            appearance.contents[scene]=content;return content
        end
        local contentOffset=130
        local content=View(alertScene,contentOffset+682)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel",function(self,delta)
            C.HideMenu();self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*40)))
        end)
        scroll:HookScript("OnVerticalScroll",C.HideMenu)
        local function Section(view,scene,title,y,height,settings)
            appearance.sections[title]={scene=scene,offset=-y}
            UX.Section(view,title,24,y,pageWidth-68,height)
            local rowStep=title=="Display" and 38 or 72
            for i,c in ipairs(settings) do
                local x,cy=24+((i-1)%2)*300,y-36-math.floor((i-1)/2)*rowStep
                if type(W.optionDefaults[c[2]])=="boolean" then Toggle(view,c[1],c[2],x,cy)
                else Setting(view,c[1],c[2],x,cy) end
            end
        end
        Section(content,alertScene,"Banner",-contentOffset,188,{{"Banner layout",prefix.."Style"},{"Banner size",prefix.."Scale"},{"Screen position",prefix.."Position"},{"Duration",prefix.."Duration"}})
        Section(content,alertScene,"Border & background",-202-contentOffset,260,{{"Border",prefix.."BorderMode"},{"Border colour",prefix.."BorderColor"},{"Border thickness",prefix.."BorderSize"},{"Background",prefix.."BackgroundColor"},{"Background opacity",prefix.."Opacity"},{"Overall opacity",prefix.."OverallOpacity"}})
        Section(content,alertScene,"Text",-478-contentOffset,188,{{"Font",prefix.."FontFace"},{"Font outline",prefix.."FontOutline"},{"Font size",prefix.."FontSize"},{"Text colour",prefix.."TextColor"}})
        if module=="loot" then
            Section(content,alertScene,"Display",0,114,{{"Show roll banner","showLootBanner"},{"Display item","lootDisplayItem"},{"Display raid group","lootDisplayGroup"},{"Time remaining","lootDisplayTime"}})
            local behaviour=Page("loot","Behaviour")
            UX.Section(behaviour,"Loot distribution",24,0,pageWidth-68,128)
            local review=Toggle(behaviour,"Review before awarding","reviewLootAwards",24,-39)
            C.Tooltip(review,"Review before awarding","Pause after announcing a winner. Confirm the award in the roll window to begin delivery. Trades still require confirmation.")
            C.DirectoryLabel(behaviour,"When enabled, confirm the winning roll before awarding loot. Trades always require confirmation.",24,-80,pageWidth-72,"GameFontHighlightSmall"):SetWordWrap(true)
            UX.Section(behaviour,"Player details",24,-142,pageWidth-68,120)
            Setting(behaviour,"Sort players by","lootRosterSort",24,-184)
            Toggle(behaviour,"Group by role","lootGroupByRole",324,-201)
            UX.Section(behaviour,"Loot windows",24,-276,pageWidth-68,130)
            local notice=C.Label(behaviour,"",24,-364,"GameFontHighlightSmall")
            C.Tooltip(C.Button(behaviour,"Reset popup positions",fieldWidth,24,-320,function()
                W.ResetLootPopupPositions();C.Feedback(notice,"Loot popup positions reset.","success")
            end),"Reset Loot popup positions","Return all Loot popups to their default positions on this client.")
            C.Tooltip(C.Button(behaviour,"Reset roster size",fieldWidth,24+columnStep,-320,function()
                W.ResetLootRosterSize();C.Feedback(notice,"Roster size reset.","success")
            end),"Reset roster size","Restore the roster popup's default size and keep its position.")
            C.Button(appearance.preview,"Windows and rolls",152,pageWidth-362,-6,function()
                Show("loot","Behaviour")
            end)
        elseif module=="blacklist" then
            Section(content,alertScene,"Display",0,114,{{"Display player","alertDisplayPlayer"},{"Display guild","alertDisplayGuild"},{"Display reason","alertDisplayReason"}})
        elseif module=="work_orders" then
            Section(content,alertScene,"Display",0,114,{{"Display recipe","woDisplayRecipe"},{"Display requester","woDisplayRequester"},{"Display tip","woDisplayTip"}})
        end
        if module=="blacklist" then
            local plates=View("plate",824)
            Section(plates,"plate","Nameplate border",0,260,{{"Border style","nameplateBorderStyle"},{"Border colour","nameplateColor"},{"Border thickness","nameplateThickness"},{"Border spacing","nameplatePadding"},{"Border opacity","nameplateOpacity"},{"Flashing","nameplateBorderFlash"}})
            Section(plates,"plate","Overhead icon",-274,332,{{"Show overhead icon","nameplateIcon"},{"Only when not selected","nameplateIconOnlyNotSelected"},{"Icon style","nameplateIconStyle"},{"Icon size","nameplateIconSize"},{"Horizontal offset","nameplateIconOffsetX"},{"Height above nameplate","nameplateIconOffsetY"},{"Icon opacity","nameplateIconOpacity"},{"Flashing","nameplateIconFlash"}})
            Section(plates,"plate","Flashing",-620,188,{{"Only when not selected","nameplateFlashOnlyNotSelected"},{"Flashes per second","nameplateFlashSpeed"},{"Minimum intensity","nameplateFlashMinOpacity"}})
            appearance.sections.Nameplates={scene="plate",offset=0}
            controls.nameplatePreview=appearance.preview.samples.plate
        end
        function appearance.SelectScene(scene)
            scene=appearance.contents[scene] and scene or alertScene
            appearance.requestedSection=nil
            appearance.preview.scene=scene
            presets:SetShown(scene~="plate")
            if appearance.activeScene~=scene then
                C.HideMenu()
                for _,view in pairs(appearance.contents) do view:Hide() end
                appearance.content=appearance.contents[scene]
                scroll:SetScrollChild(appearance.content);appearance.content:Show()
                scroll:SetVerticalScroll(0);appearance.activeScene=scene
            end





        end
        appearance.preview.onSceneChanged=appearance.SelectScene
        function appearance.RevealSection(section)
            local destination=section and appearance.sections[section]
            if not destination then return end
            appearance.SelectScene(destination.scene)
            appearance.requestedSection=section
            local function Reveal()
                if appearance:IsVisible() and appearance.requestedSection==section then scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(),destination.offset)) end
            end
            Reveal();C_Timer.After(0,Reveal)
        end
        appearance.SelectScene(alertScene)
        Info(module,"Appearance",module=="loot" and "A local banner for rolls you run. These choices do not affect raid chat or the roll timer." or module=="blacklist"
            and "The settings below follow the selected preview and save independently. Nameplate effects require Highlight nameplates under Detection. Drag sliders or edit number fields; the wheel scrolls the page. The live preview stays visible and silent."
            or module=="loot" and "Adjust the item, raid and countdown shown during loot rolls. Scroll to customise the banner."
            or "These settings style Work Order notifications. Drag sliders or edit number fields; the wheel scrolls the page. The live preview stays visible and silent.")
    end
    local function SharedSound(parent,y)
        UX.Section(parent,"Shared sound",34,y,pageWidth-96,158)
        Setting(parent,"Notification sound","alertSound",24,y-43)
        Setting(parent,"Playback channel","soundChannel",324,y-43)
        C.Tooltip(C.Button(parent,"Preview sound",140,24,y-111,function() W.PlayAlertSound(true) end),"Preview sound","Play the selected notification sound without changing your alert switches.")
        C.DirectoryLabel(parent,"Used by Blacklist and Work Orders.",180,y-118,pageWidth-228,"GameFontHighlightSmall")
    end
    SharedSound(detection,-250)
    Info("blacklist","Detection","Notification sound and channel are common settings, also available in General. Each module has its own notification switches.")
    local notifications=Page("work_orders","Notifications")
    Toggle(notifications,"Enable Work Orders","workOrdersEnabled",24,0)
    UX.Section(notifications,"New orders",34,-48,pageWidth-96,156)
    notifications.matches=Toggle(notifications,"Notify for my professions","woNotify",24,-88)
    notifications.known=Toggle(notifications,"Only recipes I know","woNotifyKnownOnly",324,-88)
    notifications.sound=Toggle(notifications,"Play a sound","woNotifySound",24,-128)
    notifications.banner=Toggle(notifications,"Show clickable notifications","woToast",324,-128)
    C.Tooltip(C.Button(notifications,"Alert appearance",fieldWidth,24+columnStep,-164,function() Show("work_orders","Appearance") end),"Alert appearance","Edit the Work Order banner and preview it with a sample request.")
    UX.Section(notifications,"My orders",34,-218,pageWidth-96,78)
    notifications.updates=Toggle(notifications,"Chat updates for my orders","woNotifyChanges",24,-256)
    SharedSound(notifications,-310)
    function controls.refreshNotifications()
        local active=W.ModuleEnabled("work_orders")
        local function Available(control,enabled)
            control:SetEnabled(enabled);control:SetAlpha(enabled and 1 or .56)
        end
        Available(notifications.matches,active);Available(notifications.updates,active)
        Available(notifications.known,active and W.settings.woNotify)
        Available(notifications.sound,active and W.settings.woNotify)
        Available(notifications.banner,active and W.settings.woNotify)
    end
    Info("work_orders","Notifications","Private orders notify the requester and selected crafter. Blacklist and Work Orders use the same sound and channel, with separate switches.")
    local recipes=Page("work_orders","Recipes")
    UX.Section(recipes,"Recipe sharing",34,0,pageWidth-96,178)
    local recipeStatus={page=recipes,professions={}}
    recipes.recipeStatus=recipeStatus
    recipeStatus.last=C.Label(recipes,"",34,-41)
    recipeStatus.sent=C.Label(recipes,"",34,-66,"GameFontHighlightSmall")
    recipeStatus.received=C.Label(recipes,"",24+columnStep,-66,"GameFontHighlightSmall")
    Toggle(recipes,"Enable automatic recipe syncing","autoRecipeSync",34,-89)
    recipeStatus.status=C.DirectoryLabel(recipes,"",38,-118,pageWidth-104,"GameFontHighlightSmall");recipeStatus.status:SetWordWrap(true)
    recipeStatus.notice=C.DirectoryLabel(recipes,"",34,-146,pageWidth-96,"GameFontHighlightSmall");recipeStatus.notice:SetWordWrap(true)
    recipeStatus.card=UX.Section(recipes,"Your professions",34,-192,pageWidth-96,150)
    recipeStatus.summary=C.DirectoryLabel(recipes,"",columnStep,-205,fieldWidth-12,"GameFontHighlightSmall")
    recipeStatus.summary:SetJustifyH("RIGHT")
    recipeStatus.empty=C.DirectoryLabel(recipes,"No supported professions found on this character.",34,-236,pageWidth-110,"GameFontHighlightSmall")
    local function ProfessionFeedback(ok,message)
        if ok then recipeStatus.notice:SetText("") else C.Feedback(recipeStatus.notice,message,"error") end
    end
    function recipeStatus.RefreshProfessions()
        local professions,total,scanned=W.LocalRecipeSummary()
        recipeStatus.needsScan=#professions>0 and scanned==0
        recipeStatus.card:SetHeight(52+math.max(1,math.ceil(#professions/2))*43)
        recipeStatus.empty:SetShown(#professions==0)
        if #professions==0 then
            recipeStatus.empty:SetText(next(W.GetLocalWorkKnowledge() or {}) and "Waiting for WoW to confirm your professions." or "No supported professions found on this character.")
        end
        local totals=scanned>0 and ("   ·   "..total..(total==1 and " recipe" or " recipes")) or ""
        recipeStatus.summary:SetText(#professions>0 and (scanned.."/"..#professions.." loaded"..totals) or "")
        for i=1,math.max(#professions,#recipeStatus.professions) do
            local row=recipeStatus.professions[i]
            if not row then
                row=C.ProfessionButton(recipes,fieldWidth-16,34+((i-1)%2)*columnStep,-236-math.floor((i-1)/2)*43,ProfessionFeedback)
                recipeStatus.professions[i]=row
            end
            row:Display(professions[i])
        end
    end
    recipePanels[#recipePanels+1]=recipeStatus
    Info("work_orders","Recipes","Only recorded, shared recipes appear in the guild lookup. Hover a recipe for its crafters. Last sent records a completed outbound recipe report; Last received records a complete incoming report. These are recipe timestamps, separate from the addon's general sync status.")
    W.BuildLootOptions(root,pages,pageWidth)






    W.TrackOptionsPanel(root,controls)
    if not directory then root:SetScript("OnShow",W.RefreshOptions) end
    Show("general","General")
end
W.BuildOptionsPanel=BuildOptions
local function CreateOptionsWindow()
    window=CreateFrame("Frame","WendigoGamingOptionsWindow",UIParent,"BackdropTemplate")
    window:Hide();window:SetSize(850,700);window:SetPoint("CENTER");window:SetFrameStrata("HIGH");window:EnableMouse(true)
    window:SetClampedToScreen(true);window:SetMovable(true);window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",function(self) if not W.settings.windowLocked then self:StartMoving() end end);window:SetScript("OnDragStop",window.StopMovingOrSizing)
    C.Backdrop(window,0,0,0,1);W.CreateWindowArtwork(window,616,0.25)
    local mark=C.ModuleMark(window,"options",24,-22,22)
    window.title=C.Label(window,"WENDIGO GAMING | OPTIONS",54,-22,"GameFontNormalLarge")
    local close=C.Button(window,"X",25,806,-18,function() window:Hide() end)
    panel=CreateFrame("Frame","WendigoGamingOptionsPanel",window)
    panel:SetPoint("TOPLEFT",0,-52);panel:SetPoint("BOTTOMRIGHT",0,30);BuildOptions(panel,850)
    local version=C.Label(window,"v"..W.version,0,0,"GameFontDisableSmall");version:ClearAllPoints();version:SetPoint("BOTTOMRIGHT",-24,14)
    window.shellChrome={mark,window.title,close,version}
    window:SetScript("OnShow",function() W.RefreshWindowArtwork(window);W.RefreshOptions();W.ShowUpdatePopup(window) end)
    window:SetScript("OnHide",function() C.HideMenu();W.HideUpdatePopup() end)
    table.insert(UISpecialFrames,"WendigoGamingOptionsWindow")
end
function W.HideOptions() if window then window:Hide() end end
function W.OpenOptions(module,category,section)
    if W.CombatUIBlocked() then return false end
    if not W.settings then return end
    W.HideBlacklistWindow();if W.HideWorkOrdersWindow then W.HideWorkOrdersWindow() end
    if not window then CreateOptionsWindow() end
    panel.ShowCategory(type(module)=="string" and module or "general",category,section)
    W.AttachModuleWindow("options",window)
    window:Show()
end
function W.RegisterOptionsMenu()
    if not W.settings then return false end
    if W.settingsCategory then return true end
    if not Settings or type(Settings.RegisterCanvasLayoutCategory)~="function" or type(Settings.RegisterAddOnCategory)~="function" then return false end
    local native=CreateFrame("Frame","WendigoGamingSettingsPanel",UIParent)
    W.TrackCombatFrame(native)
    native:SetSize(650,490);native:Hide();BuildOptions(native,650)
    local category=Settings.RegisterCanvasLayoutCategory(native,"Wendigo Gaming");Settings.RegisterAddOnCategory(category);W.settingsCategory=category
    return true
end
if not W.RegisterOptionsMenu() then
    local loader=CreateFrame("Frame");loader:RegisterEvent("ADDON_LOADED");loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent",function(self) if W.RegisterOptionsMenu() then self:UnregisterAllEvents() end end)
end
