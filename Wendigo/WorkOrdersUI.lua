local _, W = ...
local C, T = W.UIComponents, W.Theme
local window, creator, details, picker, toast, browser
local activeTab, offset, guildKey = "all", 0, nil
local professionFilter, knownOnlyFilter, orderSort, historySort = 0, false, "urgency", "recent"
local openSorts={{"urgency","Sort: Urgency"},{"tip","Sort: Highest tip"},{"newest","Sort: Newest"}}
local historySorts={{"recent","Sort: Recent activity"},openSorts[1],openSorts[2],openSorts[3]}
local function SelectedSort()
    return activeTab=="history" and historySort or orderSort
end
local rowCount, rowHeight = 7, 64
local filterTop=C.bannerContentTop
local contentTop,contentHeight=filterTop+25+12,rowCount*rowHeight
local footerTop=contentTop+contentHeight+8
local RefreshDetails, RefreshRecipeBrowser, OpenRecipeBrowser, UpdateAudience
local function Caption(value)
    return value:sub(1,1):upper()..value:sub(2)
end
local function HidePicker() if picker then picker:Hide() end end
local function Paragraph(parent, text, x, y, width, height)
    local label = C.Label(parent,text,x,y,"GameFontHighlightSmall")
    label:SetSize(width,height); label:SetJustifyH("LEFT"); label:SetJustifyV("TOP")
    return label
end
local function Shell(name, title, width, height, parent)
    local frame = CreateFrame("Frame",name,parent or UIParent,"BackdropTemplate")
    frame:Hide(); frame:SetSize(width,height); frame:SetPoint("CENTER")
    frame:SetFrameStrata(parent and "DIALOG" or "HIGH")
    frame:SetClampedToScreen(true); frame:EnableMouse(true); frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) if not W.settings.windowLocked then self:StartMoving() end end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    C.Backdrop(frame,0.018,0.018,0.022,0.98)
    W.CreateWindowArtwork(frame,math.min(width,height),0.16)
    frame:HookScript("OnShow",function() W.RefreshWindowArtwork(frame) end)
    if parent then frame:SetFrameLevel(parent:GetFrameLevel()+20) end
    local heading,mark
    if name=="WendigoGamingWorkOrdersWindow" then
        heading=C.Label(frame,title,54,-22,"GameFontNormalLarge")
        mark=C.ModuleMark(frame,"work_orders",24,-22,22)
    elseif name=="WendigoGamingCreateWorkOrder" then
        frame.header=C.SectionBar(frame,title,12,-10,width-66,42)
        frame.header.popupSurface=true
        W.RefreshThemeFrame(frame.header)
        heading=frame.header.title
        W.TrackFont(heading,nil,"control")
        W.ThemeColor(heading,"SetTextColor","bone")
        W.PopupHeader(frame,heading,46)
    else
        frame.banner=C.StoryBand(frame,"work_orders",12,-10,width-66,42,.26)
        heading=C.StoryText(frame.banner,title,12,-12,width-110)
        W.PopupHeader(frame,heading,46,frame.banner)
    end
    frame:SetScript("OnMouseDown",HidePicker)
    local close=C.Button(frame,"X",25,width-44,-18,function() frame:Hide() end)
    frame.shellChrome={heading,close};if mark then table.insert(frame.shellChrome,mark) end
    table.insert(UISpecialFrames,name)
    frame:HookScript("OnShow",function()
        C_Timer.After(0,function() if frame:IsShown() then W.RefreshWindowArtwork(frame) end end)
    end)
    frame:SetScript("OnHide",HidePicker)
    return frame
end
local function Options(profession, all)
    local list = {}
    if all then list[#list+1] = {0,"All professions"} end
    for _, r in ipairs(W.WorkProfessions) do list[#list+1] = {r[1],r[2]} end
    return list
end
local function RecipeTotal(n)
    return n..(n==1 and " recipe" or " recipes")
end
local function Pick(anchor, choices, selected, callback)
    picker=C.Pick(anchor,choices,selected,callback)
end
local function Choice(parent, label, choices, value, width, x, y, changed)
    local button
    button = C.Button(parent,"",width,x,y,function()
        Pick(button,choices,button.value,function(key,text) button.value=key; button:SetText(text); if changed then changed(key) end end)
    end)
    function button:SetChoice(key)
        self.value=key
        for _, r in ipairs(choices) do if r[1]==key then self:SetText(r[2]); return end end
    end
    function button:SetChoices(list,key) choices=list; self:SetChoice(key) end
    button:SetChoice(value)
    C.Dropdown(button)
    return button
end
local function Check(parent,text,x,y,changed)
    local button = CreateFrame("CheckButton",nil,parent,"BackdropTemplate")
    button:SetSize(18,18); button:SetPoint("TOPLEFT",x,y)
    C.Backdrop(button,0.025,0.025,0.03,1)
    local fill=button:CreateTexture(nil,"OVERLAY"); fill:SetPoint("TOPLEFT",4,-4); fill:SetPoint("BOTTOMRIGHT",-4,4); W.ThemeColor(fill,"SetColorTexture","crimson"); button:SetCheckedTexture(fill)
    local label=C.Label(button,text,26,-3,"GameFontHighlightSmall")
    button.label=label
    local width=label:GetStringWidth();width=type(width)=="number" and width or #text*6
    button:SetHitRectInsets(-4,-width-30,-5,-5)
    button:SetScript("OnClick",function(self) if changed then changed(self:GetChecked()==true) end end)
    W.TrackThemeWidget(button,"check",{checked=fill})
    return button
end
local function Action(id,action,guild)
    local ok,err=W.ActOnWorkOrder(id,action,guild)
    if not ok then W.Print(err) end
    if ok and window and activeTab=="craftable" and action=="accept" then
        activeTab,offset="accepted",0;W.ShowWorkOrderDetails(id)
    end
    if window then C.Feedback(window.notice,ok and "Order updated." or err,ok and "success" or "error") end
    return ok,err
end
local function Icon(parent, size, x, y)
    local icon=parent:CreateTexture(nil,"ARTWORK")
    icon:SetSize(size,size); icon:SetPoint("TOPLEFT",x,y); icon:SetTexCoord(0.07,0.93,0.07,0.93)
    return icon
end
local function Online(member)
    local presence=W.guildPresence and W.guildPresence[member]
    return presence and presence.online
end
local function RecipeTooltip(owner,recipe,outside)
    if type(recipe)~="table" then return end
    if outside then C.DockTooltip(GameTooltip,owner,outside)
    else GameTooltip:SetOwner(owner,"ANCHOR_RIGHT") end
    GameTooltip:ClearLines()
    if (recipe.itemID or 0)>0 then pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..recipe.itemID)
    elseif (recipe.recipeID or 0)>0 then pcall(GameTooltip.SetSpellByID,GameTooltip,recipe.recipeID) end
    if GameTooltip:NumLines()==0 then GameTooltip:AddLine(recipe.title,0.91,0.88,0.82,true) end
    if recipe.category then GameTooltip:AddLine(recipe.category,0.7,0.7,0.7,true) end
    GameTooltip:AddLine("Can craft:",0.91,0.88,0.82)
    local crafters=outside==browser and recipe.crafters or W.WorkRecipeCrafters(recipe)
    for _,crafter in ipairs(crafters) do
        local online=Online(crafter.member) and "  ·  Online" or ""
        GameTooltip:AddLine(W.DisplayName(crafter.member)..online.."  ·  recorded "..C.DateText(crafter.scannedAt),0.8,0.8,0.8,true)
    end
    if #crafters==0 then GameTooltip:AddLine("No current guild recipe report",0.65,0.65,0.65) end
    GameTooltip:Show()
end
local function BindRecipeIcon(icon,parent,getRecipe,click,outside)
    local hover=CreateFrame("Frame",nil,parent)
    hover:SetAllPoints(icon);hover:EnableMouse(true)
    hover:SetScript("OnEnter",function(self) RecipeTooltip(self,getRecipe(),outside) end)
    hover:SetScript("OnLeave",function() GameTooltip:Hide() end)
    hover:SetScript("OnHide",function() GameTooltip:Hide() end)
    if click then hover:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" then click() end end) end
    return hover
end
local function MoneyText(copper)
    return W.WorkMoneyIcons(copper)
end
local function SetRecipe(recipe)
    creator.selectedRecipe=recipe or false
    creator.recipes:SetText(recipe and recipe.title or "Select a craft or enchant...")
    creator.title:SetText(recipe and recipe.title or "Select a craft or enchant...")
    creator.recipeIcon:SetTexture(recipe and W.WorkRecipeIcon(recipe) or W.WorkProfessionIcon(creator.profession.value))
    if UpdateAudience and creator.audience then UpdateAudience() end
end
UpdateAudience=function(selected)
    local choices,people={{"","Whole guild"}},{}
    local eligible={}
    if creator.selectedRecipe then
        for _,crafter in ipairs(W.WorkRecipeCrafters(creator.selectedRecipe)) do
            if crafter.member~=W.player and W.roster[crafter.member] then eligible[crafter.member]=true;people[#people+1]=crafter.member end
        end
    end
    table.sort(people,function(a,b) return W.DisplayName(a)<W.DisplayName(b) end)
    for _,member in ipairs(people) do choices[#choices+1]={member,"Only "..W.DisplayName(member).." and me"} end
    selected=selected or creator.audience.value
    creator.audience:SetChoices(choices,selected)
    creator.audience.eligibleMembers=eligible
    creator.audience.invalidRecipient=selected~="" and not eligible[selected]
    if creator.audience.invalidRecipient then creator.audience:SetText("Select another known crafter") end
end
local function Scroller(parent,name,x,top,bottom,changed)
    local scroll=CreateFrame("Slider",name,parent,"UIPanelScrollBarTemplate")
    scroll:SetPoint("TOPRIGHT",x,top); scroll:SetPoint("BOTTOMRIGHT",x,bottom); scroll:SetWidth(16)
    scroll:SetOrientation("VERTICAL"); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true)
    scroll:SetScript("OnValueChanged",function(self,value) if not self.syncing then changed(math.floor(value+0.5)) end end)
    return scroll
end
local function ScrollRange(scroll,offset,total,visible)
    scroll.syncing=true; scroll:SetMinMaxValues(0,math.max(0,total-visible)); scroll:SetValue(offset); scroll.syncing=false
    scroll:SetShown(total>visible)
end

local function Dock(frame,x)
    frame.embedded=true;frame:SetMovable(false);frame:SetClampedToScreen(false)
    frame:SetScript("OnDragStart",nil);frame:SetScript("OnDragStop",nil)
    frame:SetFrameStrata("HIGH");frame:SetFrameLevel(window:GetFrameLevel()+5)
    frame:ClearAllPoints();frame:SetPoint("TOPLEFT",window,"TOPLEFT",x,-contentTop)
    W.RefreshThemeFrame(frame);if frame==creator then W.RefreshWindowArtwork(frame) end
end
local function RefreshProfessions(initial)
    local counts=W.GuildWorkRecipeCounts()
    local field=creator.profession
    if initial or creator.recipeCounts~=counts then
        creator.recipeCounts=counts
        local first
        for _,option in ipairs(creator.professionOptions) do
            local n=counts[option[1]] or 0
            option.detail=RecipeTotal(n)
            if not first and n>0 then first=option[1] end
        end
        if initial then
            creator.autoProfession=initial==0 and not first
            field:SetChoice(initial~=0 and initial or first or W.WorkProfessions[1][1])
        elseif creator.autoProfession and first and not creator.selectedRecipe and not (browser and browser:IsShown()) then
            creator.autoProfession=false
            field:SetChoice(first);SetRecipe()
        end
        if picker and picker:IsShown() and picker.anchor==field then picker.refresh() end
    end
    creator.professionTotal:SetText(RecipeTotal(counts[field.value] or 0))
end
local function MakeCreator()
    creator=Shell("WendigoGamingCreateWorkOrder","CREATE WORK ORDER",510,446,window)
    creator.inlineDialog=true;Dock(creator,316)
    C.Label(creator,"Profession",18,-66)
    creator.professionOptions=Options()
    creator.profession=Choice(creator,"",creator.professionOptions,171,474,18,-82,function()
        creator.autoProfession=false
        RefreshProfessions()
        SetRecipe()
        if browser then browser:Hide() end
    end)
    creator.professionTotal=C.Label(creator.profession,"",0,0,"GameFontHighlightSmall")
    creator.professionTotal:ClearAllPoints();creator.professionTotal:SetPoint("RIGHT",-32,0)
    C.Label(creator,"Craft / enchant needed",18,-116)
    creator.recipes=C.Button(creator,"Select a craft or enchant...",474,18,-132,function() OpenRecipeBrowser() end)
    creator.recipes:SetHeight(36)
    creator.title=creator.recipes.label; creator.title:ClearAllPoints(); creator.title:SetPoint("LEFT",46,0)
    creator.title:SetWidth(414); creator.title:SetJustifyH("LEFT");creator.title:SetWordWrap(false)
    creator.recipeIcon=Icon(creator.recipes,26,7,-5)
    creator.recipeIconHover=BindRecipeIcon(creator.recipeIcon,creator.recipes,function() return creator.selectedRecipe end,function() OpenRecipeBrowser() end,window)
    C.Tooltip(creator.recipes,"Choose a recipe","Browse categories of recipes known by guild members. Hover a recipe icon to see who can craft it.")
    C.Tooltip(creator.profession,"Profession","Counts show unique recipes shared by guild members. Choose a profession to browse its recipes.")
    C.Label(creator,"Tip (total for this order)",18,-178)
    creator.money={}
    for i,field in ipairs({{"gold","Gold",18,85,6},{"silver","Silver",132,48,2},{"copper","Copper",209,48,2}}) do
        local box=C.Input(creator,field[4],field[3],-194,field[5]); box:SetNumeric(true)
        creator.money[i]=box; creator[field[1]]=box
        local coin=Icon(creator,16,field[3]+field[4]+5,-199)
        coin:SetTexCoord(0,1,0,1); coin:SetTexture("Interface\\MoneyFrame\\UI-" .. field[2] .. "Icon")
        creator[field[1] .. "Icon"]=coin
        C.Tooltip(box,field[2],"Total tip for the entire order. Silver and copper must be 0-99; payment is arranged in game.")
        box:SetScript("OnTabPressed",function()
            box:ClearFocus(); creator.money[(i%3)+1]:SetFocus()
        end)
    end
    creator.materials=Check(creator,"Have materials",340,-249)
    C.Tooltip(creator.materials,"Materials","Check this if you will supply the materials. Arrange the trade and crafting with your crafter in game.")
    C.Label(creator,"Urgency",300,-178)
    creator.urgency=Choice(creator,"",{{"low","Low"},{"normal","Normal"},{"high","High"},{"urgent","Urgent"}},"normal",192,300,-194)
    C.Label(creator,"Visible to",18,-229)
    creator.audience=Choice(creator,"",{{"","Whole guild"}},"",296,18,-245)
    C.Tooltip(creator.audience,"Order visibility","Whole guild is visible to everyone. Private recipients are limited to other guild members recorded as knowing this recipe.")
    creator.quantityLabel=C.Label(creator,"Quantity: 1",18,-280)
    creator.quantity=CreateFrame("Slider",nil,creator)
    creator.quantity:SetSize(250,18); creator.quantity:SetPoint("TOPLEFT",24,-300); creator.quantity:SetOrientation("HORIZONTAL")
    creator.quantity:SetMinMaxValues(1,200); creator.quantity:SetValueStep(1); creator.quantity:SetObeyStepOnDrag(true)
    local track=creator.quantity:CreateTexture(nil,"BACKGROUND"); track:SetPoint("LEFT");track:SetPoint("RIGHT");track:SetHeight(4);track:SetColorTexture(0.14,0.14,0.16,1)
    local thumb=creator.quantity:CreateTexture(nil,"OVERLAY"); thumb:SetSize(14,20); W.ThemeColor(thumb,"SetColorTexture","crimson"); creator.quantity:SetThumbTexture(thumb)
    W.TrackThemeWidget(creator.quantity,"slider",{track=track,thumb=thumb,trackHeight=4,width=14,height=20,trackColor={.14,.14,.16}})
    creator.quantity:SetScript("OnValueChanged",function(self,value) creator.quantityLabel:SetText("Quantity: " .. math.floor(value+0.5)) end)
    creator.quantity:EnableMouseWheel(true); creator.quantity:SetScript("OnMouseWheel",function(self,d) self:SetValue(self:GetValue()+d) end)
    C.Label(creator,"Expires after",300,-280)
    creator.expiry=Choice(creator,"",{{1,"1 day"},{3,"3 days"},{7,"7 days"}},3,192,300,-296)
    C.Label(creator,"Notes (optional)",18,-330)
    creator.notes=C.Input(creator,474,18,-346,240)
    C.Tooltip(creator.notes,"Notes","Add materials, availability or other details, up to 240 characters.")
    C.Tooltip(creator.quantity,"Quantity","Number of crafts or enchants requested. The tip is for the entire order.")
    C.Tooltip(creator.expiry,"Order expiry","An uncompleted order expires after this many days.")
    C.Tooltip(creator.urgency,"Urgency","Help crafters prioritise the request. Urgency does not reserve a crafter.")
    creator.error=Paragraph(creator,"",18,-373,474,28)
    local actionsY=-403
    creator.publish=C.Button(creator,"Publish order",146,346,actionsY,function()
        local tip=W.WorkMoneyToCopper(creator.gold:GetText(),creator.silver:GetText(),creator.copper:GetText())
        if not tip then creator.error:SetText("Use whole numbers. Silver and copper must be 0-99; total tip cannot exceed 100,000 gold."); return end
        if not creator.selectedRecipe then creator.error:SetText("Select a recipe from the lookup menu first."); return end
        if #W.WorkRecipeCrafters(creator.selectedRecipe)==0 then creator.error:SetText("No current guild member has a recorded copy of this recipe. Refresh the lookup."); return end
        UpdateAudience()
        if creator.audience.invalidRecipient then creator.error:SetText("The selected member no longer has this recipe recorded. Choose another crafter or explicitly choose Whole guild.");return end
        local recipeID,itemID=creator.selectedRecipe.recipeID,creator.selectedRecipe.itemID
        local kind=creator.profession.value==333 and (creator.selectedRecipe.itemID or 0)==0 and "enchant" or "craft"
        local input={professionID=creator.profession.value,kind=kind,title=creator.selectedRecipe.title,notes=creator.notes:GetText(),
            recipeID=recipeID,itemID=itemID,tipCopper=tip,quantity=math.floor(creator.quantity:GetValue()+0.5),materials=creator.materials:GetChecked()==true,
            urgency=creator.urgency.value,durationDays=creator.expiry.value,recipient=creator.audience.value}
        local ok,result=W.CreateWorkOrder(input,creator.guildKey)
        if ok then creator:Hide(); C.Feedback(window.notice,"Order published.","success"); W.ShowWorkOrderDetails(result)
        else creator.error:SetText(result) end
    end,true)
    C.Tooltip(creator.publish,"Publish order","Share this request with its selected audience. Contact your crafter to arrange materials, crafting and payment.")
    creator.cancel=C.Button(creator,"Cancel",104,18,actionsY,function() creator:Hide() end)
    creator:SetScript("OnHide",function()
        HidePicker(); if browser then browser:Hide() end
        creator.notes:ClearFocus(); for _, box in ipairs(creator.money) do box:ClearFocus() end
        if window:IsVisible() then W.RefreshWorkOrdersUI() end
    end)
end
local function BrowserValid(profession,guild)
    return creator and creator:IsShown() and creator.guildKey==guild and W.guildKey==guild and creator.profession.value==profession
end
local function MakeRecipeBrowser()
    browser=Shell("WendigoGamingWorkRecipeBrowser","RECIPE LOOKUP",760,572,creator)
    browser.profession=C.Label(browser,"",24,-78)
    browser.count=C.Label(browser,"",260,-78,"GameFontHighlightSmall")
    browser.count:SetSize(476,24); browser.count:SetJustifyH("LEFT"); browser.count:SetWordWrap(false)
    local categories=CreateFrame("Frame",nil,browser,"BackdropTemplate")
    categories:SetPoint("TOPLEFT",24,-110); categories:SetSize(210,358); C.Backdrop(categories,0,0,0,0.85)
    local recipes=CreateFrame("Frame",nil,browser,"BackdropTemplate")
    recipes:SetPoint("TOPLEFT",248,-110); recipes:SetSize(488,358); C.Backdrop(recipes,0,0,0,0.85)
    browser.categoryRows, browser.recipeRows={},{}
    for i=1,11 do
        local row=C.Button(categories,"",184,3,-3-(i-1)*32,function() end); row:SetHeight(30)
        row.isThemeMenuItem=true;W.RefreshThemeFrame(row)
        row.icon=Icon(row,22,4,-4); row.label:ClearAllPoints(); row.label:SetPoint("LEFT",32,0)
        row.label:SetWidth(146); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
        browser.categoryRows[i]=row
    end
    for i=1,8 do
        local row=C.Button(recipes,"",460,3,-3-(i-1)*44,function() end); row:SetHeight(42)
        row.isThemeMenuItem=true;W.RefreshThemeFrame(row)
        row.icon=Icon(row,34,4,-4); row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT",48,-6)
        row.label:SetWidth(398); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
        row.meta=C.DirectoryLabel(row,"",48,-24,288,"GameFontDisableSmall")
        row.online=C.DirectoryLabel(row,"",342,-24,104,"GameFontHighlightSmall")
        row.online:SetJustifyH("RIGHT")
        row.iconHover=BindRecipeIcon(row.icon,row,function() return row.recipe end,function()
            if type(row.recipe)=="table" and BrowserValid(browser.professionID,browser.guildKey) then SetRecipe(row.recipe);browser:Hide() end
        end,browser)
        local enter,leave=row:GetScript("OnEnter"),row:GetScript("OnLeave")
        row:SetScript("OnEnter",function(self)
            enter(self)
            RecipeTooltip(self,self.recipe,browser)
        end)
        row:SetScript("OnLeave",function(self) leave(self);GameTooltip:Hide() end)
        browser.recipeRows[i]=row
    end
    browser.categoryScroll=Scroller(categories,"WendigoGamingWorkCategoryScroll",-3,-18,18,function(value) browser.categoryOffset=value; RefreshRecipeBrowser() end)
    browser.recipeScroll=Scroller(recipes,"WendigoGamingWorkRecipeScroll",-3,-18,18,function(value) browser.recipeOffset=value; RefreshRecipeBrowser() end)
    categories:EnableMouseWheel(true); categories:SetScript("OnMouseWheel",function(_,delta) browser.categoryOffset=browser.categoryOffset-delta; RefreshRecipeBrowser() end)
    recipes:EnableMouseWheel(true); recipes:SetScript("OnMouseWheel",function(_,delta) browser.recipeOffset=browser.recipeOffset-delta; RefreshRecipeBrowser() end)
    browser.empty=Paragraph(recipes,"",24,-130,428,100)
    C.Button(browser,"Back",110,626,-528,function() browser:Hide() end)
    browser:SetScript("OnHide",function() HidePicker(); GameTooltip:Hide() end)
end
RefreshRecipeBrowser=function(reload)
    if not browser or not browser:IsShown() then return end
    if not BrowserValid(browser.professionID,browser.guildKey) then browser:Hide(); return end
    if reload then browser.categories=W.WorkRecipeCategories(browser.professionID) end
    local selected=browser.categories[1]
    for _,category in ipairs(browser.categories) do if category.name==browser.selectedCategory then selected=category; break end end
    browser.selectedCategory=selected.name
    browser.categoryOffset=math.max(0,math.min(browser.categoryOffset,math.max(0,#browser.categories-11)))
    browser.recipeOffset=math.max(0,math.min(browser.recipeOffset,math.max(0,#selected.recipes-8)))
    ScrollRange(browser.categoryScroll,browser.categoryOffset,#browser.categories,11)
    ScrollRange(browser.recipeScroll,browser.recipeOffset,#selected.recipes,8)
    browser.profession:SetText(W.WorkProfessionName(browser.professionID))
    browser.count:SetText(selected.name.."  ·  "..RecipeTotal(#selected.recipes))
    browser.empty:SetText(#selected.recipes==0 and "No guild crafters have shared recipes for this profession yet.\n\nAsk guild members to open their profession windows, then sync." or "")
    for i,row in ipairs(browser.categoryRows) do
        local category=browser.categories[browser.categoryOffset+i]
        row:SetShown(category~=nil)
        if category then
            row:SetText(category.name); row.icon:SetTexture(category.icon); C.SelectButton(row,category.name==selected.name)
            C.Tooltip(row,category.name,RecipeTotal(#category.recipes),nil,browser)
            row:SetScript("OnClick",function()
                browser.selectedCategory=category.name; browser.recipeOffset=0; RefreshRecipeBrowser()
            end)
        end
    end
    local expectedProfession,expectedGuild=browser.professionID,browser.guildKey
    for i,row in ipairs(browser.recipeRows) do
        local recipe=selected.recipes[browser.recipeOffset+i]; row.recipe=recipe or false; row:SetShown(recipe~=nil)
        if recipe then
            row:SetText(recipe.title); row.icon:SetTexture(recipe.icon)
            row.meta:SetText(recipe.category)
            local n=0
            for _,crafter in ipairs(recipe.crafters) do if Online(crafter.member) then n=n+1 end end
            row.online:SetText(n.." online")
            W.ThemeColor(row.online,"SetTextColor",n>0 and "bone" or "muted")
            row:SetScript("OnClick",function()
                if not browser:IsShown() or not BrowserValid(expectedProfession,expectedGuild) then return end
                SetRecipe(recipe); browser:Hide()
            end)
        end
    end
end
OpenRecipeBrowser=function()
    HidePicker(); if not browser then MakeRecipeBrowser() end
    browser.guildKey,browser.professionID=creator.guildKey,creator.profession.value
    browser.categoryOffset,browser.recipeOffset,browser.selectedCategory=0,0,"All recipes"
    browser.categories=W.WorkRecipeCategories(browser.professionID)
    browser:Show(); RefreshRecipeBrowser()
end
function W.ShowCreateWorkOrder(source,professionID)
    if W.CombatUIBlocked() or not W.ModuleEnabled("work_orders") then return false end
    if not window or not window:IsVisible() then W.OpenWorkOrdersWindow() end
    if not W.data or not W.roster[W.player] then W.Print("Join a guild and wait for your roster before creating an order."); return end
    if details then details:Hide() end
    if not creator then MakeCreator() end
    creator.guildKey=W.guildKey
    RefreshProfessions(source and source.professionID or professionID or professionFilter)
    creator.notes:SetText(source and source.notes or "")
    local tip=source and source.tipCopper or 0
    creator.gold:SetText(tostring(math.floor(tip/10000))); creator.silver:SetText(tostring(math.floor(tip/100)%100)); creator.copper:SetText(tostring(tip%100))
    SetRecipe(source)
    creator.quantity:SetValue(source and source.quantity or 1); creator.materials:SetChecked(source and source.materials or false)
    creator.urgency:SetChoice(source and source.urgency or "normal"); creator.expiry:SetChoice(3)
    C.Feedback(creator.error,"","error")
    UpdateAudience(source and source.recipient~=W.player and source.recipient or "")
    creator:Show();W.RefreshWorkOrdersUI()
end

local function MakeDetails()
    details=CreateFrame("Frame","WendigoGamingWorkOrderDetails",window)
    details:Hide();details:SetSize(434,contentHeight);Dock(details,392)
    details.header=C.SectionBar(details,"",6,0,428,54)
    details.icon=Icon(details.header,36,10,-9)
    details.iconHover=BindRecipeIcon(details.icon,details.header,function() return W.data and W.data.workOrders[details.orderID] end,nil,window)
    details.title=details.header.title
    details.title:ClearAllPoints();details.title:SetPoint("TOPLEFT",58,-8);details.title:SetWidth(358)
    W.TrackFont(details.title,nil,"control")
    W.ThemeColor(details.title,"SetTextColor","bone")
    details.owner=C.DirectoryLabel(details.header,"",58,-30,358,"GameFontHighlightSmall")
    details.header:EnableMouse(true)
    C.Tooltip(details.header,function() return details.title:GetText() end,function() return details.owner:GetText() end)
    details.fields={};details.captions={};details.info=false
    details.infoText=Paragraph(details,"",12,-66,414,274);details.infoText:SetWordWrap(true);details.infoText:Hide()
    for i,key in ipairs({"Status","Profession","Tip (total)","Materials","Urgency","Visible to","Expires"}) do
        local y=-67-(i-1)*28
        details.captions[i]=C.Label(details,key,12,y,"GameFontHighlightSmall")
        local value=C.DirectoryLabel(details,"",124,y,304)
        value:SetJustifyH("RIGHT");details.fields[i]=value
        details.captions[i+7]=C.Divider(details,12,y-20,416,1)
    end
    details.recipe=C.DirectoryLabel(details,"",12,-266,416,"GameFontHighlightSmall")
    details.body=Paragraph(details,"",12,-286,416,58);details.body:SetWordWrap(true)
    details.more=C.Button(details,"Order info",108,320,-348,function()
        details.info=not details.info;RefreshDetails()
    end)
    details.notice=Paragraph(details,"",12,-348,302,32)
    details.actions={}
    for i=1,5 do
        details.actions[i]=C.Button(details,"",134,12+((i-1)%3)*141,-383-math.floor((i-1)/3)*32,function() end)
    end
end
RefreshDetails=function()
    if not details or not details:IsShown() then return end
    local r=W.data and W.data.workOrders[details.orderID]
    if details.guildKey~=W.guildKey or not W.WorkOrderVisible(r) then details:Hide(); return end
    if details.infoID~=r.id then details.info=false;details.infoID=r.id end
    for _,v in ipairs(details.captions) do v:SetShown(not details.info) end
    for _,v in ipairs(details.fields) do v:SetShown(not details.info) end
    details.body:SetShown(not details.info)
    details.infoText:SetShown(details.info)
    details.more:SetText(details.info and "Back" or "Order info")
    local status,member=W.WorkOrderView(r)
    local expectedID,expectedGuild=r.id,details.guildKey
    local crafters={};for _,crafter in ipairs(W.WorkRecipeCrafters(r)) do crafters[#crafters+1]=W.DisplayName(crafter.member) end
    details.title:SetText(r.title .. "  x" .. r.quantity)
    details.icon:SetTexture(W.WorkRecipeIcon(r))
    details.owner:SetText("Requested by "..W.DisplayName(r.owner))
    local closed=status=="completed" or status=="cancelled"
    details.captions[7]:SetText(closed and Caption(status) or status=="expired" and "Expired" or "Expires")
    for i,value in ipairs({
        Caption(status)..(member and ("  /  "..W.DisplayName(member)) or ""),
        W.WorkProfessionName(r.professionID).."  /  "..(r.kind=="enchant" and "Enchant" or "Item craft"),
        MoneyText(r.tipCopper),r.materials and "Provided by requester" or "Crafter supplies",
        Caption(r.urgency),r.recipient and r.recipient~="" and (W.DisplayName(r.recipient).." and requester") or "Whole guild",
        C.DateText(closed and r.updatedAt or r.expiresAt)
    }) do details.fields[i]:SetText(value) end
    local learned=W.KnowsWorkRecipe(r)
    details.recipe:SetShown(not details.info)
    details.recipe:SetText(learned and "Recipe learned" or "Recipe not found in your profession records")
    W.ThemeColor(details.recipe,"SetTextColor",learned and "bone" or "crimson")
    details.body:SetText(r.notes~="" and r.notes or "No additional notes.")
    details.infoText:SetText(r.title.."\nCreated: "..C.DateText(r.createdAt).."\nLast update: "..C.DateText(r.updatedAt)
        .."\nGuild crafters: "..(#crafters>0 and table.concat(crafters,", ") or "No current guild recipe report").."\n\n"..r.notes)
    C.Tooltip(details.more,"Order information",function() return details.infoText:GetText() end)
    C.Feedback(details.notice,"",nil)
    local actions={}
    local function Add(label,action,confirm) actions[#actions+1]={label,action,confirm} end
    if W.CanAcceptWorkOrder(r) then Add("Accept order","accept") end
    if member==W.player and W.WorkOrderActive(r) then
        if status=="accepted" then Add("Mark ready","ready") end
        Add("Release order","release",true)
    end
    if r.owner==W.player and W.WorkOrderActive(r) then
        if status=="ready" then Add("Confirm received","complete",true) end
        if member then Add("Reopen order","reopen",true) end
        Add("Cancel order","cancel",true)
    end
    Add("Repeat order","repeat")
    for i,button in ipairs(details.actions) do
        local item=actions[i]; button:SetShown(item~=nil)
        if item then
            local confirmations={cancel="Confirm cancel",release="Confirm release",reopen="Confirm reopen",complete="Confirm received"}
            button:SetText(details.confirm==item[2] and confirmations[item[2]] or item[1])
            C.Destructive(button,item[2]=="cancel")
            C.Emphasize(button,details.confirm==item[2] or item[2]=="accept")
            C.Tooltip(button,item[1],item[2]=="accept" and "Reserve this order for yourself. Contact the requester before crafting; materials and payment are arranged in game." or
                item[2]=="ready" and "Tell the requester their order is ready for collection." or item[2]=="complete" and "Confirm you received the completed order." or
                item[2]=="cancel" and "Cancel your active request for its audience." or item[2]=="release" and "Give up your claim so another crafter can accept." or
                item[2]=="reopen" and "Remove the current claim and make your order available again." or "Create another request using these details.")
            button:SetScript("OnClick",function()
                if expectedGuild~=W.guildKey or details.orderID~=expectedID or details.guildKey~=expectedGuild then return end
                if item[2]=="repeat" then W.ShowCreateWorkOrder(r); return end
                if item[3] and details.confirm~=item[2] then details.confirm=item[2]; RefreshDetails(); return end
                details.confirm=nil
                local ok,err=Action(expectedID,item[2],expectedGuild); RefreshDetails()
                if not ok then C.Feedback(details.notice,err or "That action is no longer available.","error") end
            end)
        end
    end
    if details.confirm then
        local prompts={cancel="Cancel this order?",release="Release your claim on this order?",reopen="Make this order available again?",complete="Have you received the completed order?"}
        C.Feedback(details.notice,prompts[details.confirm],"error")
    end
end
function W.ShowWorkOrderDetails(id)
    if not W.ModuleEnabled("work_orders") then return false end
    if W.CombatUIBlocked() then return false end
    if not window or not window:IsVisible() then W.OpenWorkOrdersWindow(true) end
    if not W.data or not W.WorkOrderVisible(W.data.workOrders[id]) then return end
    if creator then creator:Hide() end
    if not details then MakeDetails() end
    local order=W.data.workOrders[id]
    local list=W.FilterWorkOrders(activeTab,window.search:GetText(),professionFilter,activeTab~="craftable" and knownOnlyFilter,SelectedSort())
    local function Index(records)
        for i,record in ipairs(records) do if record.id==id then return i end end
    end
    local index=Index(list)
    if not index then
        activeTab=W.WorkOrderActive(order) and "all" or "history"
        professionFilter,knownOnlyFilter=0,false
        window.profession:SetChoice(0);window.eligible:SetChecked(false);window.search:SetText("")
        index=Index(W.FilterWorkOrders(activeTab,"",0,false,SelectedSort()))
    end
    if index and (index<=offset or index>offset+rowCount) then offset=index-1 end
    details.orderID,details.guildKey,details.confirm=id,W.guildKey,nil
    W.RefreshWorkOrdersUI()

end

function W.RefreshWorkOrdersSyncLabel()
    if not window then return end
    local stamp=W.data and W.data.lastSync
    window.lastSyncLabel:SetText(stamp and ("Last sync: " .. W.DisplayDate("%H:%M %d/%m/%y",stamp)) or "Last sync: Never")
end
local tabOrder={"all","craftable","mine","accepted","history"}
local orderViews={
    all={"All Orders","INV_Scroll_03","New guild orders and requests sent to you will appear here."},
    craftable={"I can craft","Trade_BlackSmithing","This list shows open requests for recipes you know."},
    mine={"My Orders","INV_Misc_Note_01","Request a craft or enchant and track its progress here."},
    accepted={"Accepted","INV_Misc_Bag_10","Accept an order to track it here until the requester confirms delivery."},
    history={"History","INV_Misc_Book_09","Completed, cancelled and expired orders appear here for up to 30 days."},
}
local function BuildOrderBanner()
    local banner=C.ModuleBanner(window,"work_orders","WORK ORDERS")
    window.banner=banner
    window.count=C.StoryText(banner,"",218,-34,180,"meta")
    window.tabs={}
    for _,key in ipairs(tabOrder) do
        window.tabs[key]=banner:AddTab(key,orderViews[key][1],orderViews[key][2],function()
            activeTab,offset=key,0
            HidePicker()
            W.RefreshWorkOrdersUI()
        end)
    end
    window.create=C.Button(banner,"Create work order",200,0,0,function() W.ShowCreateWorkOrder() end,true)
    banner:LayoutTabs(window.create)
end
function W.RefreshWorkOrdersUI()
    if not window or not window:IsShown() then return end
    if guildKey~=W.guildKey then
        guildKey,offset=W.guildKey,0
        if creator then creator:Hide() end; if details then details:Hide() end; HidePicker()
    end
    if creator and creator:IsShown() then RefreshProfessions();UpdateAudience() end
    window.identity:SetText(W.DisplayName(W.player) .. " | " .. (W.GuildRank() or "Guild roster pending"))
    local view=orderViews[activeTab]
    window.banner:SelectTab(activeTab)
    local owned=W.GetWorkProfessions()
    local list=W.FilterWorkOrders(activeTab,window.search:GetText(),professionFilter,activeTab~="craftable" and knownOnlyFilter,SelectedSort(),owned)
    offset=math.max(0,math.min(offset,math.max(0,#list-rowCount)))
    window.scroll.syncing=true; window.scroll:SetMinMaxValues(0,math.max(0,#list-rowCount)); window.scroll:SetValue(offset); window.scroll.syncing=false
    window.scroll:SetShown(#list>rowCount)
    local filtered=professionFilter~=0 or (activeTab~="craftable" and knownOnlyFilter) or window.search:GetText()~=""
    window.count:SetText(#list>rowCount and string.format("%d–%d of %d orders",offset+1,offset+rowCount,#list)
        or #list==1 and "1 order" or #list.." orders")
    local creating=creator and creator:IsShown()
    local match
    if not creating then
        for _,record in ipairs(list) do if details and details.orderID==record.id and details.guildKey==W.guildKey then match=record;break end end
        match=match or list[offset+1]
        if match then
            if not details then MakeDetails() end
            if details.orderID~=match.id then details.confirm=nil end
            details.orderID,details.guildKey=match.id,W.guildKey;details:Show()
        elseif details then details:Hide() end
    end
    local craftable=activeTab=="craftable"
    window.eligible:SetChecked(craftable or knownOnlyFilter)
    window.eligible:SetShown(not craftable)
    window.eligible.label:SetShown(not craftable)
    if window.filterTab~=activeTab then
        window.filterTab=activeTab
        local extra=craftable and 194 or 0
        window.search:SetWidth(218+extra)
        window.profession:ClearAllPoints();window.profession:SetPoint("TOPLEFT",254+extra,-filterTop)
        window.sort:ClearAllPoints();window.sort:SetPoint("TOPLEFT",450+extra,-filterTop)
        window.sort:SetChoices(activeTab=="history" and historySorts or openSorts,SelectedSort())
    end
    window.create:SetEnabled(not creating and W.data~=nil)
    window.emptyMark:SetShown(#list==0)
    window.orderList:SetWidth(creating and 276 or 352)
    window.separator:ClearAllPoints();window.separator:SetPoint("TOPLEFT",creating and 310 or 386,-contentTop)
    window.separator:SetShown(creating or match~=nil)
    window.count:SetShown(#list>0)
    window.clearFilters:SetShown(filtered and (creating or match~=nil))
    window.notice:SetWidth(filtered and 500 or 620)
    window.empty:SetShown(#list==0)
    window.emptyDetail:SetShown(#list==0 and not creating)
    window.needsRecipes=activeTab=="craftable" and #list==0 and not filtered and not creating and W.NeedsRecipeSetup(owned)
    if #list==0 then
        local title=not W.data and "Join a guild to see orders" or filtered and "No matching orders"
            or window.needsRecipes and "Load recipes to see orders you can craft"
            or activeTab=="history" and "No past orders" or activeTab=="craftable" and "No open orders match your recipes" or activeTab=="accepted" and "No accepted orders" or activeTab=="mine" and "No active orders" or "No open orders"
        window.empty:SetText(title)
        window.emptyMark:ClearAllPoints()
        window.emptyMark:SetPoint("TOP",creating and window.orderList or window,"TOP",0,creating and -94 or -322)
        window.empty:ClearAllPoints()
        window.empty:SetPoint("TOP",window.emptyMark,"BOTTOM",0,-16)
        window.empty:SetWidth(creating and 264 or 600)
        window.emptyDetail:SetText(not W.data and "Guild membership is required to request or accept work."
            or filtered and "Try a different profession or clear your search and filters."
            or window.needsRecipes and "Open your profession windows to load your recipes."
            or view[3])
    end
    window.emptyAction:SetShown(not creating and #list==0 and W.data~=nil and (filtered or activeTab~="all"))
    local newOrder=not filtered and activeTab=="mine"
    window.emptyAction:SetText(filtered and "Clear filters" or window.needsRecipes and "Load recipes" or newOrder and "Create work order" or "View all orders")
    C.Emphasize(window.emptyAction,newOrder or window.needsRecipes)
    for i,row in ipairs(window.rows) do
        local r=list[offset+i]; row.record=r or false; row.guildKey=W.guildKey; row:SetShown(r~=nil)
        if r then
            local status=Caption(W.WorkOrderView(r))
            C.DirectoryRow(row,match and match.id==r.id,row.icon)
            row:SetWidth(creating and 252 or 328)
            row.title:SetWidth(creating and 202 or 276)
            row.meta:SetWidth(creating and 202 or 144)
            row.title:SetText(r.title .. " x" .. r.quantity)
            row.icon:SetTexture(W.WorkRecipeIcon(r))
            row.meta:SetText(W.DisplayName(r.owner))
            local recent=activeTab=="history" and historySort=="recent"
            row.tip:SetText(MoneyText(r.tipCopper)); row.status:SetText(status .. "  ·  " .. (recent and C.DateText(W.WorkOrderClosedAt(r)) or Caption(r.urgency)))
            local ink=not recent and r.urgency=="urgent" and "crimson" or "bone"
            if row.ink~=ink then row.ink=ink;W.ThemeColor(row.status,"SetTextColor",ink) end
            local can=W.CanAcceptWorkOrder(r,owned)
            local showCancel=activeTab=="mine" and r.owner==W.player
            row.action:SetShown(not creating and (showCancel or can))
            row.status:SetShown(not creating)
            row.status:SetWidth((showCancel or can) and 184 or 270)
            row.tip:SetShown(not creating)
            C.Tooltip(row,r.title,W.WorkProfessionName(r.professionID).." | "..status.." | "..Caption(r.urgency).." | "..MoneyText(r.tipCopper),nil,window)
            row.action:SetText(showCancel and "Cancel" or "Accept")
            C.Destructive(row.action,showCancel)
            C.Tooltip(row.action,showCancel and "Cancel order" or "Accept order",showCancel and "Review and confirm cancellation of your request." or "Reserve this order for yourself. Contact the requester to arrange materials and payment.")
            local expectedGuild=W.guildKey
            row.action:SetScript("OnClick",function()
                if expectedGuild~=W.guildKey or row.record~=r then return end
                if can and not showCancel then Action(r.id,"accept",expectedGuild)
                else W.ShowWorkOrderDetails(r.id); details.confirm="cancel"; RefreshDetails(); C.Feedback(details.notice,"Cancel this order?","error") end
            end)
        end
    end
    C.RefreshHelp()
    W.RefreshWorkOrdersSyncLabel(); RefreshDetails(); RefreshRecipeBrowser(true)
end
local function QuickOrders(mode)
    if not W.OpenWorkOrdersWindow(true) then return end
    if creator then creator:Hide() end
    activeTab=mode;offset=0;W.RefreshWorkOrdersUI()
end
W.OpenCraftableOrders=function() QuickOrders("craftable") end
local function OrderMenu(row)
    local r,guild=row.record,row.guildKey
    local function Current()
        return guild==W.guildKey and W.data and W.data.workOrders[r.id]==r and W.WorkOrderVisible(r)
    end
    local actions={{function() if Current() then W.ShowWorkOrderDetails(r.id) end end,"Request details"}}
    if W.CanAcceptWorkOrder(r) then
        actions[#actions+1]={function() if Current() then Action(r.id,"accept",guild) end end,"Accept order"}
    end
    local _,member=W.WorkOrderView(r)
    if W.WorkOrderActive(r) and member==W.player then
        actions[#actions+1]={function()
            if Current() then W.ShowWorkOrderDetails(r.id);details.confirm="release";RefreshDetails() end
        end,"Release order..."}
    end
    actions[#actions+1]={W.OpenCraftableOrders,"I can craft"}
    W.OpenPlayerActions(row,actions)
end
local function MakeWindow()
    window=Shell("WendigoGamingWorkOrdersWindow","WENDIGO GAMING | WORK ORDERS",850,700)
    window.identity=C.Label(window,"",24,-66,"GameFontHighlightSmall")
    table.insert(window.shellChrome,window.identity)
    BuildOrderBanner()
    window.search=C.Input(window,218,24,-filterTop,120)
    window.search:SetScript("OnTextChanged",function() offset=0; W.RefreshWorkOrdersUI() end)
    C.Search(window.search,"Search orders...","Search the request, requester or profession. Clear the field to show all matches.")
    window.profession=Choice(window,"",Options(nil,true),0,184,254,-filterTop,function(value) professionFilter=value; offset=0; W.RefreshWorkOrdersUI() end)
    window.sort=Choice(window,"",openSorts,orderSort,182,450,-filterTop,function(value)
        if activeTab=="history" then historySort=value else orderSort=value end
        offset=0; W.RefreshWorkOrdersUI()
    end)
    window.eligible=Check(window,"Only known recipes",648,-filterTop-4,function(value) knownOnlyFilter=value; offset=0; W.RefreshWorkOrdersUI() end)
    C.Tooltip(window.profession,"Filter by profession","Show all professions or one profession.")
    C.Tooltip(window.sort,"Sort orders",function()
        return activeTab=="history" and "Recent activity shows the most recently completed, cancelled or expired requests first. Newest uses the date requested."
            or "Order results by urgency, total tip or newest request."
    end)
    C.Tooltip(window.eligible,"Only known recipes","Show orders for recipes this character has learned. Open your profession windows to update your recipe knowledge. This filter also works in My Orders and History.")
    local list=CreateFrame("Frame",nil,window,"BackdropTemplate")
    window.orderList=list;list:SetPoint("TOPLEFT",24,-contentTop);list:SetSize(352,contentHeight)
    window.separator=C.Divider(window,386,-contentTop,1,contentHeight)
    local function ClearFilters()
        professionFilter,knownOnlyFilter,offset=0,false,0
        window.profession:SetChoice(0);window.eligible:SetChecked(false);window.search:SetText("")
        W.RefreshWorkOrdersUI()
    end
    window.clearFilters=C.Button(window,"Clear filters",120,706,-footerTop,ClearFilters)
    window.rows={}
    for i=1,rowCount do
        local row=CreateFrame("Button",nil,list,"BackdropTemplate")
        row:SetPoint("TOPLEFT",0,-(i-1)*rowHeight);row:SetSize(328,rowHeight-2)
        C.TableShade(row,i)
        row.icon=Icon(row,30,8,-11)
        row.iconHover=BindRecipeIcon(row.icon,row,function() return row.record end,function()
            if not (creator and creator:IsShown()) and row.record and row.guildKey==W.guildKey then W.ShowWorkOrderDetails(row.record.id) end
        end,window)
        row.title=C.Label(row,"",46,-7,"GameFontNormal"); row.title:SetWidth(292); row.title:SetJustifyH("LEFT"); row.title:SetWordWrap(false)
        row.meta=C.Label(row,"",46,-25,"GameFontDisableSmall"); row.meta:SetWidth(292); row.meta:SetJustifyH("LEFT"); row.meta:SetWordWrap(false)
        row.tip=C.Label(row,"",192,-24,"GameFontHighlightSmall"); row.tip:SetWidth(130); row.tip:SetJustifyH("RIGHT")
        row.status=C.DirectoryLabel(row,"",46,-43,184,"GameFontHighlightSmall")
        row.action=C.Button(row,"Accept",78,244,-37,function() end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,button)
            if creator and creator:IsShown() or not self.record or self.guildKey~=W.guildKey then return end
            if button=="RightButton" then OrderMenu(self) else W.ShowWorkOrderDetails(self.record.id) end
        end)
        window.rows[i]=row
    end
    window.emptyMark=C.EmptyMark(window,"work_orders")
    window.empty=C.Label(window,"",0,0,"GameFontNormalLarge")
    window.empty:SetJustifyH("CENTER")
    window.emptyDetail=C.Label(window,"",0,0,"GameFontHighlightSmall")
    window.emptyDetail:ClearAllPoints();window.emptyDetail:SetPoint("TOP",window.empty,"BOTTOM",0,-12)
    window.emptyDetail:SetWidth(600);window.emptyDetail:SetJustifyH("CENTER")
    window.emptyAction=C.Button(window,"View all orders",176,0,0,function()
        if window.needsRecipes then W.OpenOptions("work_orders","Recipes")
        elseif professionFilter~=0 or (activeTab~="craftable" and knownOnlyFilter) or window.search:GetText()~="" then ClearFilters()
        elseif activeTab=="mine" then W.ShowCreateWorkOrder()
        else activeTab="all";offset=0;ClearFilters() end
    end)
    window.emptyAction:ClearAllPoints();window.emptyAction:SetPoint("TOP",window.emptyDetail,"BOTTOM",0,-18)
    window.scroll=CreateFrame("Slider","WendigoGamingWorkOrderScrollBar",list,"UIPanelScrollBarTemplate")
    window.scroll:SetPoint("TOPRIGHT",-5,-44); window.scroll:SetPoint("BOTTOMRIGHT",-5,18); window.scroll:SetWidth(16)
    window.scroll:SetOrientation("VERTICAL"); window.scroll:SetValueStep(1); window.scroll:SetObeyStepOnDrag(true)
    window.scroll:SetScript("OnValueChanged",function(self,value) if not self.syncing then offset=math.floor(value+0.5); W.RefreshWorkOrdersUI() end end)
    list:EnableMouseWheel(true); list:SetScript("OnMouseWheel",function(_,delta) offset=offset-delta; W.RefreshWorkOrdersUI() end)
    window.notice=Paragraph(window,"",24,-footerTop-4,798,22)
    window.lastSyncLabel=C.Label(window,"",24,-674,"GameFontDisableSmall")
    window.versionLabel=C.Label(window,"v" .. W.version,0,0,"GameFontDisableSmall")
    window.versionLabel:ClearAllPoints(); window.versionLabel:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-24,14)
    window.versionLabel:SetJustifyH("RIGHT")
    table.insert(window.shellChrome,window.versionLabel);table.insert(window.shellChrome,window.lastSyncLabel)
    window:SetScript("OnShow",function() W.RefreshWorkOrdersUI(); W.ShowUpdatePopup(window) end)
    window:SetScript("OnHide",function()
        HidePicker(); if creator then creator:Hide() end; if details then details:Hide() end
        window.search:ClearFocus(); W.HideUpdatePopup()
    end)
end
function W.HideWorkOrdersWindow() if window then window:Hide() end end
function W.OpenWorkOrdersWindow(reset)
    if W.CombatUIBlocked() or not W.ModuleEnabled("work_orders") then return false end
    W.HideOptions()
    W.HideBlacklistWindow()
    if not W.roster[W.player] then W.RefreshRoster() end
    if not window then MakeWindow() end
    if reset==true then
        activeTab,offset,professionFilter,knownOnlyFilter="all",0,0,false
        window.profession:SetChoice(0);window.eligible:SetChecked(false);window.search:SetText("")
    end
    local open=window:IsVisible()
    W.AttachModuleWindow("work_orders",window)
    window:Show()
    if open then W.RefreshWorkOrdersUI() end
    return true
end
function W.RefreshWorkToastAppearance()
    if not toast then return end
    local order=W.data and W.data.workOrders[toast.orderID]
    if not order or toast.guildKey~=W.guildKey then toast:Hide();return end
    W.LayoutWorkNotification(toast,order)
    toast.iconHover:SetShown(W.settings.woDisplayRecipe)
    toast:SetScale(W.settings.woAlertScale)
    toast:ClearAllPoints()
    local position=W.settings.woAlertPosition
    toast:SetPoint(position=="center" and "CENTER" or position=="bottom" and "BOTTOM" or "TOP",UIParent,position=="center" and "CENTER" or position=="bottom" and "BOTTOM" or "TOP",0,position=="center" and 0 or position=="bottom" and 150 or -150)
    if type(toast.startedAt)=="number" then toast.expires=toast.startedAt+W.settings.woAlertDuration end
    if type(toast.expires)=="number" then W.SetNotificationProgress(toast,toast.expires-GetTime(),W.settings.woAlertDuration) end
end
function W.ShowWorkOrderToast(id)
    if W.CombatUIBlocked() or not W.ModuleEnabled("work_orders") then return end
    local r=W.data and W.data.workOrders[id]; if not r or not W.WorkOrderVisible(r) then return end
    if not toast then
        toast=W.CreateWorkNotification(UIParent,"WendigoGamingWorkOrderToast")
        W.TrackCombatFrame(toast,false)
        toast:SetFrameStrata("HIGH");toast:SetClampedToScreen(true)
        toast:RegisterForClicks("LeftButtonUp","RightButtonUp")
        toast:SetScript("OnClick",function(self,button)
            self:Hide(); if button~="RightButton" and self.guildKey==W.guildKey then W.ShowWorkOrderDetails(self.orderID) end
        end)
        toast:SetScript("OnUpdate",function(self,elapsed)
            if self.guildKey~=W.guildKey or not W.data or not W.data.workOrders[self.orderID] then self:Hide();return end
            if W.IsPointerOverFrame(self) then
                self.startedAt=self.startedAt+elapsed;self.expires=self.expires+elapsed
            end
            if GetTime()>=self.expires then self:Hide();return end
            W.SetNotificationProgress(self,self.expires-GetTime(),W.settings.woAlertDuration)
        end)
        toast.iconHover=BindRecipeIcon(toast.icon,toast,function() return W.data and W.data.workOrders[toast.orderID] end,function()
            toast:Hide();if toast.guildKey==W.guildKey then W.ShowWorkOrderDetails(toast.orderID) end
        end)
        C.Tooltip(toast,"New work order","Left click to view. Right click to dismiss. The timer pauses while hovered.")
    end
    toast.startedAt=GetTime()
    toast.orderID,toast.guildKey,toast.expires=id,W.guildKey,GetTime()+W.settings.woAlertDuration
    W.RefreshWorkToastAppearance()
    toast.iconHover:SetShown(W.settings.woDisplayRecipe)
    toast:Show()
end
function W.HideWorkOrderToast() if toast then toast:Hide() end end
