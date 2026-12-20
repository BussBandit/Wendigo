local _,W=...
local C=W.UIComponents
local wizard,entered,shown,pending,refreshing

function W.InitOnboarding()
    local db=WendigoGamingDB
    if type(db.onboarding)~="table" or type(db.onboarding.completed)~="boolean" then
        db.onboarding={completed=false,step=1}
        db.recipeSharingEnabled=false
    end
    local step=db.onboarding.step
    if type(step)~="number" or step%1~=0 or step<1 or step>3 then db.onboarding.step=1 end
    if db.onboarding.completed and W.settings.autoRecipeSync then db.recipeSharingEnabled=true end
end
local function Text(parent,value,x,y,width)
    local label=C.Label(parent,value,x,y,"GameFontHighlightSmall")
    label:SetWidth(width);label:SetJustifyH("LEFT");label:SetWordWrap(true);return label
end
local function Complete()
    local state=WendigoGamingDB.onboarding
    state.completed=true;state.completedAt=GetServerTime()
    if wizard then wizard:Hide() end
end
local function Build()
    wizard=CreateFrame("Frame","WendigoGamingOnboarding",UIParent,"BackdropTemplate")
    wizard:Hide();wizard:SetSize(620,560);wizard:SetPoint("CENTER");wizard:SetFrameStrata("DIALOG")
    wizard:EnableMouse(true);wizard:SetClampedToScreen(true);wizard:SetMovable(true);wizard:RegisterForDrag("LeftButton")
    wizard:SetScript("OnDragStart",function(self) if not W.settings.windowLocked then self:StartMoving() end end)
    wizard:SetScript("OnDragStop",wizard.StopMovingOrSizing)
    C.Backdrop(wizard,.015,.015,.022,1);W.CreateWindowArtwork(wizard,500,.13)
    W.TrackAddonWindow(wizard)
    C.ModuleMark(wizard,"dashboard",22,-22,22)
    C.Label(wizard,"WENDIGO GAMING | SETUP",54,-22,"GameFontNormalLarge")
    C.Button(wizard,"X",24,578,-16,function() wizard:Hide() end)
    wizard.progress=Text(wizard,"",24,-56,560)
    wizard.pages={};wizard.checks={};wizard.recipeStageActivated=false
    for i=1,3 do
        local page=CreateFrame("Frame",nil,wizard);page:SetAllPoints(wizard);page:EnableMouse(false);page:Hide();wizard.pages[i]=page
    end
    local function Toggle(page,label,key,y,module)
        local control=C.Toggle(page,label,key,28,y)
        local tips={blacklistEnabled="Enable guild and personal blacklist features. You can change this later in Options.",
            highlight="Mark blacklisted opposite-faction nameplates.",lfgHighlight="Show blacklist warnings in the same-faction LFG list.",
            alerts="Show nearby blacklist warnings on screen and in local chat.",workOrdersEnabled="Enable profession requests and their notifications.",
            woNotify="Notify you about new orders matching your profession and recipe preferences.",woNotifySound="Play the chosen notification sound for matching orders.",
            woNotifyChanges="Show local chat updates when one of your orders changes.",woToast="Show an on-screen notification you can click to open the order."}
        C.Tooltip(control,label,tips[key])
        wizard.checks[#wizard.checks+1]={control=control,key=key,module=module}
        return control
    end
    local blacklist=wizard.pages[1]
    C.Label(blacklist,"Blacklist",24,-92,"GameFontNormalLarge")
    Text(blacklist,"Choose how Wendigo warns you about blacklisted players and guilds.",24,-124,570)
    Toggle(blacklist,"Enabled","blacklistEnabled",-172)
    Toggle(blacklist,"Highlight nameplates","highlight",-220,"blacklist")
    Toggle(blacklist,"Highlight LFG","lfgHighlight",-268,"blacklist")
    Toggle(blacklist,"Alerts","alerts",-316,"blacklist")
    local work=wizard.pages[2]
    C.Label(work,"Work Orders",24,-92,"GameFontNormalLarge")
    Text(work,"Choose how you hear about profession requests from your guild.",24,-124,570)
    Toggle(work,"Enabled","workOrdersEnabled",-164)
    Toggle(work,"Notify about new orders","woNotify",-208,"work_orders")
    Toggle(work,"Play a sound","woNotifySound",-252,"work_orders")
    Toggle(work,"Chat updates","woNotifyChanges",-296,"work_orders")
    Toggle(work,"Clickable notification","woToast",-340,"work_orders")
    local recipes=wizard.pages[3]
    C.Label(recipes,"Load your recipes",24,-92,"GameFontNormalLarge")
    Text(recipes,"Click each profession to open it and load its recipes. You can move this setup window aside.",24,-122,570)
    wizard.professions={}
    for i=1,#W.WorkProfessions do
        local row=C.Button(recipes,"",278,24+((i-1)%2)*288,-158-math.floor((i-1)/2)*38,function(self)
            local ok,message=W.OpenWorkProfession(self.professionID)
            if not ok then C.Feedback(wizard.recipeNotice,message,"error") else wizard.recipeNotice:SetText("") end
        end)
        row.isThemeMenuItem=true;W.RefreshThemeFrame(row)
        row:SetHeight(36);row.label:Hide()
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(28,28);row.icon:SetPoint("LEFT",6,0)
        row.name=Text(row,"",42,-3,228);row.count=Text(row,"",42,-19,228)
        C.Tooltip(row,"Open profession","Open this profession to load its learned recipes. When automatic recipe syncing is enabled, new recipes are shared with your guild.")
        wizard.professions[i]=row
    end
    wizard.empty=Text(recipes,"No professions found. You can finish and load recipes later.",24,-176,570)
    wizard.sharing=Text(recipes,"",24,-396,570)
    wizard.autoSync=C.Toggle(recipes,"Enable automatic recipe syncing","autoRecipeSync",24,-446)
    C.Tooltip(wizard.autoSync,"Automatic recipe syncing","Share loaded and newly learned recipes with your guild automatically. Turn this off to keep future changes local and use Sync recipes in Options for manual sharing. Previously shared recipes remain visible to your guild.")
    wizard.recipeNotice=Text(recipes,"",28,-478,564)
    wizard.back=C.Button(wizard,"Back",114,24,-512,function()
        local state=WendigoGamingDB.onboarding;state.step=math.max(1,state.step-1);W.RefreshOnboarding()
    end)
    wizard.later=C.Button(wizard,"Set up later",150,152,-512,function() wizard:Hide() end)
    C.Tooltip(wizard.later,"Continue setup later","Keep your choices and resume on your next login or reload. Use /wg setup to restart setup at any time.")
    wizard.next=C.Button(wizard,"Next",132,464,-512,function()
        local state=WendigoGamingDB.onboarding
        if state.step==3 or state.step==2 and not W.ModuleEnabled("work_orders") then Complete()
        else state.step=state.step+1;W.RefreshOnboarding() end
    end,true)
    table.insert(UISpecialFrames,"WendigoGamingOnboarding")
end
function W.RefreshOnboarding()
    if not wizard or type(wizard.pages)~="table" or refreshing then return end
    refreshing=true
    local state=WendigoGamingDB.onboarding
    if not W.ModuleEnabled("work_orders") and state.step==3 then state.step=2 end
    local step=state.step
    local height=step==3 and 560 or 460
    wizard:SetHeight(height)
    local artSize=math.min(500,wizard:GetWidth()-2,height-2)
    wizard.artwork:SetSize(artSize,artSize)
    if step==3 and not wizard.recipeStageActivated then
        wizard.recipeStageActivated=true
        W.EnableAutomaticRecipeSync()
    end
    for _,entry in ipairs({{wizard.back,24},{wizard.later,152},{wizard.next,464}}) do
        entry[1]:ClearAllPoints();entry[1]:SetPoint("TOPLEFT",entry[2],-height+48)
    end
    for i,page in ipairs(wizard.pages) do page:SetShown(i==step) end
    wizard.progress:SetText("Step "..step.." of "..(W.ModuleEnabled("work_orders") and 3 or 2))
    wizard.back:SetEnabled(step>1)
    wizard.next:SetText((step==3 or step==2 and not W.ModuleEnabled("work_orders")) and "Finish" or "Next")
    for _,entry in ipairs(wizard.checks) do
        entry.control:SetChecked(W.settings[entry.key])
        local enabled=not entry.module or W.ModuleEnabled(entry.module)
        entry.control:SetEnabled(enabled)
        entry.control.label:SetTextColor(unpack(enabled and W.Theme.bone or W.Theme.muted))
    end
    local professions=W.LocalRecipeSummary()
    for i,row in ipairs(wizard.professions) do
        local profession=professions[i];row:SetShown(profession~=nil)
        if profession then
            row.professionID=profession.id
            row:SetEnabled(W.ModuleEnabled("work_orders"))
            row.icon:SetTexture(W.WorkProfessionIcon(profession.id));row.name:SetText(profession.name)
            row.count:SetText(profession.scanned and (profession.count..(profession.count==1 and " recipe loaded" or " recipes loaded")) or "Open this profession")
            local loaded=profession.scanned and profession.count>0
            local learnedColor=W.IsBlizzlikeTheme() and {.12,.34,.08} or W.AppearanceColors.emerald
            row.name:SetTextColor(unpack(loaded and learnedColor or W.Theme.bone))
            row.count:SetTextColor(unpack(loaded and learnedColor or W.Theme.muted))
        end
    end
    wizard.empty:SetShown(#professions==0)
    local sent=W.RecipeSyncStatus();local syncing=W.RecipeSyncPending()
    wizard.sharing:SetText((not W.data or not W.roster[W.player]) and "Join a guild to share recipes. You can finish and sync later."
        or syncing and "Sharing recipes with your guild..." or W.recipeSyncError
        or not W.settings.autoRecipeSync and "Automatic syncing is off. Use Sync recipes in Options > Work Orders > Recipes for manual sharing."
        or sent and ("Last recipe sync: "..date("%H:%M %d/%m/%y",sent))
        or "Automatic recipe syncing is enabled. Load your recipes to share them with your guild.")
    wizard.autoSync:SetChecked(W.settings.autoRecipeSync)
    wizard.autoSync:SetEnabled(W.ModuleEnabled("work_orders"))
    refreshing=false
end
function W.OpenOnboarding(restart)
    if not W.settings or W.CombatUIBlocked() then return false end
    if restart then
        WendigoGamingDB.onboarding.completed=false;WendigoGamingDB.onboarding.step=1
    end
    if not wizard then Build() end
    wizard.recipeStageActivated=false
    shown=true;W.RefreshOnboarding();wizard:Show();return true
end
local function MaybeShow()
    if not entered or shown or pending or not WendigoGamingDB or not WendigoGamingDB.onboarding or WendigoGamingDB.onboarding.completed then return end
    if W.CombatUIBlocked() then return end
    pending=true
    C_Timer.After(1,function() pending=false;if not shown and not WendigoGamingDB.onboarding.completed then W.OpenOnboarding() end end)
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD");events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_ENTERING_WORLD" then entered=true;MaybeShow()
    else C_Timer.After(0,MaybeShow) end
end)
