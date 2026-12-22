local _,W=...
local C=W.UIComponents
local wizard,entered,shown,pending,refreshing
local scenes={"blacklist","work_orders","work_orders","options"}

local function State()
    local db=WendigoGamingDB












    return db.onboarding
end

function W.InitOnboarding()
    local db=WendigoGamingDB
    if type(db.onboarding)~="table" or type(db.onboarding.completed)~="boolean" then
        db.onboarding={completed=false,step=1}
        db.recipeSharingEnabled=false
    end
    local step=db.onboarding.step
    if type(step)~="number" or step%1~=0 or step<1 or step>#scenes then db.onboarding.step=1 end
    if db.onboarding.completed and W.settings.autoRecipeSync then db.recipeSharingEnabled=true end
end
local function Text(parent,value,x,y,width)
    local label=C.Label(parent,value,x,y,"GameFontHighlightSmall")
    label:SetWidth(width);label:SetJustifyH("LEFT");label:SetWordWrap(true);return label
end
local function Complete()
    local state=State()
    state.completed=true;state.completedAt=GetServerTime()
    local account=WendigoGamingDB.onboarding
    if not account.completed then account.completed=true;account.completedAt=state.completedAt end
    if wizard then wizard:Hide() end
    W.OpenModule("home")
end
local function Build()
    wizard=CreateFrame("Frame","WendigoGamingOnboarding",UIParent,"BackdropTemplate")
    wizard:Hide();wizard:SetSize(620,560);wizard:SetPoint("CENTER");wizard:SetFrameStrata("DIALOG")
    wizard:EnableMouse(true);wizard:SetClampedToScreen(true);wizard:SetMovable(true);wizard:RegisterForDrag("LeftButton")
    wizard:SetScript("OnDragStart",function(self) if not W.settings.windowLocked then self:StartMoving() end end)
    wizard:SetScript("OnDragStop",wizard.StopMovingOrSizing)
    C.Backdrop(wizard,.015,.015,.022,1);W.CreateWindowArtwork(wizard,500,.13)
    W.TrackAddonWindow(wizard)
    local header=C.StoryBand(wizard,"dashboard",13,-12,594,64,.22)
    wizard.header=header
    local title=C.StoryText(header,"Wendigo Gaming",14,-10,402,"title")
    W.PopupHeader(wizard,title,70,header)
    wizard.progress=C.StoryText(header,"",15,-39,402,"meta")
    C.Button(header,"X",24,558,-10,function() wizard:Hide() end)
    wizard:HookScript("OnHide",function(self) self:StopMovingOrSizing();C.HideMenu() end)
    wizard.pages={};wizard.checks={};wizard.recipeStageActivated=false
    for i=1,#scenes do
        local page=CreateFrame("Frame",nil,wizard);page:SetAllPoints(wizard);page:EnableMouse(false);page:Hide();wizard.pages[i]=page
    end
    local function Toggle(page,label,key,y,module,x)
        local control=C.Toggle(page,label,key,x or 24,y)
        local tips={blacklistEnabled="Enable guild and personal blacklist features. You can change this later in Options.",
            highlight="Mark blacklisted opposite-faction nameplates.",lfgHighlight="Show blacklist warnings in the same-faction LFG list.",
            alerts="Show nearby blacklist warnings on screen and in local chat.",workOrdersEnabled="Enable profession requests and their notifications.",
            woNotify="Notify you about new orders matching your profession and recipe preferences.",woNotifySound="Play the chosen notification sound for matching orders.",
            woNotifyChanges="Show local chat updates when one of your orders changes.",woToast="Show an on-screen notification you can click to open the order.",
            guildIcon="Open Wendigo from Guild & Communities.",minimapIcon="Drag this launcher around the minimap. Right-click to open Options.",
            hideInCombat="Hide windows and pause interaction during combat. Alerts remain active.",
            checkForUpdates="Let me know when a guild member has a newer release."}
        C.Tooltip(control,label,tips[key])
        wizard.checks[#wizard.checks+1]={control=control,key=key,module=module}
        return control
    end
    local blacklist=wizard.pages[1]
    C.Label(blacklist,"Blacklist",24,-92,"GameFontNormalLarge")
    Text(blacklist,"Choose how Wendigo warns you about blacklisted players and guilds.",24,-124,570)
    Toggle(blacklist,"Enable Blacklist","blacklistEnabled",-168)
    C.Divider(blacklist,24,-207,570,1)
    Toggle(blacklist,"Highlight nameplates","highlight",-220,"blacklist")
    Toggle(blacklist,"Highlight LFG","lfgHighlight",-268,"blacklist")
    Toggle(blacklist,"Nearby alerts","alerts",-316,"blacklist")
    Text(blacklist,"Personal entries stay private. The guild list is shared with all members.",24,-370,570)
    local work=wizard.pages[2]
    C.Label(work,"Work Orders",24,-92,"GameFontNormalLarge")
    Text(work,"Choose how you hear about profession requests from your guild.",24,-124,570)
    Toggle(work,"Enable Work Orders","workOrdersEnabled",-164)
    C.Divider(work,24,-199,570,1)
    C.Label(work,"New order alerts",24,-218,"GameFontNormalLarge")
    Toggle(work,"Notify about new orders","woNotify",-254,"work_orders")
    Toggle(work,"Play a sound","woNotifySound",-294,"work_orders",42)
    Toggle(work,"Clickable notification","woToast",-294,"work_orders",318)
    C.Divider(work,24,-342,570,1)
    C.Label(work,"Your orders",24,-362,"GameFontNormalLarge")
    Toggle(work,"Chat updates","woNotifyChanges",-398,"work_orders")
    Text(work,"Get a chat message when the status of one of your orders changes.",24,-437,570)
    local recipes=wizard.pages[3]
    C.Label(recipes,"Load your recipes",24,-92,"GameFontNormalLarge")
    Text(recipes,"Click each profession to open it and load its recipes. You can move this setup window aside.",24,-122,570)
    wizard.professions={}
    for i=1,#W.WorkProfessions do
        wizard.professions[i]=C.ProfessionButton(recipes,278,24+((i-1)%2)*288,-158-math.floor((i-1)/2)*38,function(ok,message)
            if not ok then C.Feedback(wizard.recipeNotice,message,"error") else wizard.recipeNotice:SetText("") end
        end)
    end
    wizard.empty=Text(recipes,"No professions found. You can finish and load recipes later.",24,-176,570)
    wizard.sharing=Text(recipes,"",24,-396,570)
    wizard.autoSync=C.Toggle(recipes,"Enable automatic recipe syncing","autoRecipeSync",24,-446)
    C.Tooltip(wizard.autoSync,"Automatic recipe syncing","Share loaded and newly learned recipes with your guild automatically. Turn this off to keep future changes local and use Sync all in Options > General to share once. Previously shared recipes remain visible to your guild.")
    wizard.recipeNotice=Text(recipes,"",28,-478,564)
    local prefs=wizard.pages[4]
    C.Label(prefs,"Raids & PvP",24,-94,"GameFontNormalLarge")
    Text(prefs,"Check Home for upcoming events. Times are shown in your local time zone.",24,-123,570)
    local function Format(label,key,x)
        Text(prefs,label,x,-158,276)
        return W.LootUI.Choice(prefs,276,x,-177,function() return W.optionChoices[key] end,
            function() return W.settings[key] end,function(id) W.SetOption(key,id) end)
    end
    wizard.datePicker=Format("Date format","raidDateFormat",24)
    wizard.timePicker=Format("Time format","timeFormat",318)
    wizard.clock=Text(prefs,"",24,-217,570)
    C.Divider(prefs,24,-246,570,1)
    C.Label(prefs,"PvP signups",24,-261,"GameFontNormalLarge")
    wizard.signup=C.PvPDefaults(prefs,24,-293,570)
    Text(prefs,"Your role tells the host how you plan to play. You can change it for each event.",24,-353,570)
    C.Divider(prefs,24,-381,570,1)
    C.Label(prefs,"Windows & shortcuts",24,-396,"GameFontNormalLarge")
    Toggle(prefs,"Hide in combat","hideInCombat",-427)
    Toggle(prefs,"Check for updates","checkForUpdates",-427,nil,318)
    Toggle(prefs,"Guild & Communities icon","guildIcon",-462)
    Toggle(prefs,"Minimap icon","minimapIcon",-462,nil,318)
    wizard.back=C.Button(wizard,"Back",114,24,-512,function()
        local state=State()
        state.step=state.step==4 and not W.ModuleEnabled("work_orders") and 2 or math.max(1,state.step-1)
        W.RefreshOnboarding()
    end)
    wizard.later=C.Button(wizard,"Set up later",150,152,-512,function() wizard:Hide() end)
    C.Tooltip(wizard.later,"Continue setup later","Keep your choices and resume on your next login or reload. Use /wg setup to restart setup at any time.")
    wizard.next=C.Button(wizard,"Next",192,404,-512,function()
        local state=State()
        if state.step==#scenes then
            W.PvP.SetSignupDefaults(wizard.signup.class,wizard.signup.role)
            Complete();return
        end
        state.step=state.step==2 and not W.ModuleEnabled("work_orders") and 4 or state.step+1
        W.RefreshOnboarding()
    end,true)
    table.insert(UISpecialFrames,"WendigoGamingOnboarding")
end
function W.RefreshOnboarding(opening)
    if not wizard or (opening~=true and not wizard:IsShown()) or type(wizard.pages)~="table" or refreshing then return end
    refreshing=true
    local state=State()
    local withRecipes=W.ModuleEnabled("work_orders")
    if not withRecipes and state.step==3 then state.step=4 end
    local step=state.step
    if step==3 and not wizard.recipeStageActivated then
        wizard.recipeStageActivated=true
        W.EnableAutomaticRecipeSync()
    end
    for i,page in ipairs(wizard.pages) do page:SetShown(i==step) end
    local index=step==4 and not withRecipes and 3 or step
    wizard.header:SetScene(scenes[step])
    wizard.progress:SetText("Setup   ·   Step "..index.." of "..(withRecipes and 4 or 3))
    wizard.back:SetEnabled(step>1)
    wizard.next:SetText(step==#scenes and "Finish & Open Home" or "Next")
    for _,entry in ipairs(wizard.checks) do
        entry.control:SetChecked(W.settings[entry.key])
        local enabled=not entry.module or W.ModuleEnabled(entry.module)
        if entry.key=="woNotifySound" or entry.key=="woToast" then enabled=enabled and W.settings.woNotify end
        entry.control:SetEnabled(enabled)
        entry.control.label:SetTextColor(unpack(enabled and W.Theme.bone or W.Theme.muted))
    end
    if step==4 then
        wizard.datePicker:Refresh();wizard.timePicker:Refresh()
        local now=GetServerTime()
        wizard.clock:SetText("Local time   ·   "..W.RaidLocalDay(now,true).."   "..W.DisplayDate("%H:%M",now))
    end
    if step~=3 then refreshing=false;return end
    local professions=W.LocalRecipeSummary()
    for i,row in ipairs(wizard.professions) do row:Display(professions[i]) end
    wizard.empty:SetShown(#professions==0)
    local top=-176-38*math.max(1,math.ceil(#professions/2))
    wizard.autoSync:ClearAllPoints();wizard.autoSync:SetPoint("TOPLEFT",24,top)
    wizard.sharing:ClearAllPoints();wizard.sharing:SetPoint("TOPLEFT",28,top-32)
    wizard.recipeNotice:ClearAllPoints();wizard.recipeNotice:SetPoint("TOPLEFT",28,top-68)
    local sent=W.RecipeSyncStatus();local syncing=W.RecipeSyncPending()
    wizard.sharing:SetText((not W.data or not W.roster[W.player]) and "Join a guild to share recipes. You can finish and sync later."
        or syncing and "Sharing recipes with your guild..." or W.recipeSyncError
        or not W.settings.autoRecipeSync and "Automatic syncing is off. To share once, choose Include my loaded recipes once under Options > General, then Sync all."
        or sent and ("Last recipe sync: "..W.DisplayDate("%H:%M %d/%m/%y",sent))
        or "Automatic recipe syncing is enabled. Load your recipes to share them with your guild.")
    wizard.autoSync:SetChecked(W.settings.autoRecipeSync)
    wizard.autoSync:SetEnabled(W.ModuleEnabled("work_orders"))
    refreshing=false
end
function W.OpenOnboarding(restart)
    if not W.settings or W.CombatUIBlocked() then return false end
    if restart then
        local state=State();state.completed=false;state.step=1
    end
    if not wizard then Build() end
    wizard.recipeStageActivated=false
    wizard.signup:Load()
    shown=true;W.RefreshOnboarding(true);wizard:Show();return true
end
local function MaybeShow()
    if not entered or shown or pending or not WendigoGamingDB or not WendigoGamingDB.onboarding or State().completed then return end
    if W.CombatUIBlocked() then return end
    pending=true
    C_Timer.After(1,function() pending=false;if not shown and not State().completed then W.OpenOnboarding() end end)
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD");events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_ENTERING_WORLD" then entered=true;MaybeShow()
    else C_Timer.After(0,MaybeShow) end
end)
