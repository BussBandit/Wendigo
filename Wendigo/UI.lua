local _, W = ...
local window, searchBox, status, addButton
local editor, columnName, columnReason, columnActor, sharedSelector
local sharedKind="player"
local sortName, sortKills, sortDeaths
local previousButton, nextButton
local dashboardPanel
local historyTab, historyPanel
local rowMenu, entryEditor, matchPopup
local RefreshMatchPopup
local lastSyncLabel
local updatePopup
local listScroller, listScrollBar, listGuildKey
local listOffset = 0
local listWidgets, optionPanels = {}, setmetatable({}, { __mode = "k" })
local listBackground
local headerRule, tooltip
local rows, page, activeTab = {}, 1, "dashboard"
local pageSize, rowHeight = 17, 25
local PANEL_OPACITY = 0.8
local WHITE = "Interface\\Buttons\\WHITE8X8"
local T = {
    bone = { 0.91, 0.88, 0.82 }, muted = { 0.70, 0.69, 0.72 },
    iron = { 0.22, 0.22, 0.25 }, crimson = { 0.68, 0.055, 0.10 },
    surface = { 0.055, 0.055, 0.065 },
}
W.Theme = T
function W.SetWendigoIcon(icon)
    icon:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE","LINEAR")
    icon:SetTexCoord(385/2048,865/2048,350/2048,830/2048)
end
local themeRegions,themeButtons,themeFrames=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
local PaintThemeBackdrop
local accents={wendigo={.94,.48,.52},frost={.30,.65,.90},verdant={.22,.65,.40},gold={.85,.60,.18},blizzlike={.48,.105,.045}}
function W.ThemeColor(region,method,role,alpha)
    themeRegions[region]={method=method,role=role,alpha=alpha}
    local color=method=="SetTextColor" and W.ThemeTextColor and W.ThemeTextColor(region,role) or T[role];region[method](region,color[1],color[2],color[3],alpha or 1)
end
function W.ApplyTheme()
    local color=accents[W.settings and W.settings.globalTheme] or accents[W.optionDefaults.globalTheme]
    for i=1,3 do T.crimson[i]=color[i] end
    if W.ApplyBlizzardPalette then W.ApplyBlizzardPalette() end
    for region,record in pairs(themeRegions) do
        local rgb=record.method=="SetTextColor" and W.ThemeTextColor and W.ThemeTextColor(region,record.role) or T[record.role];region[record.method](region,rgb[1],rgb[2],rgb[3],record.alpha or 1)
    end
    for frame,record in pairs(themeFrames) do if frame.ignoreGlobalTheme~=true then PaintThemeBackdrop(frame,record) end end
    for button,paint in pairs(themeButtons) do paint(button) end
    if W.ApplyBlizzardThemeWidgets then W.ApplyBlizzardThemeWidgets() end
    if W.ApplyWindowAppearance then W.ApplyWindowAppearance() end
    W.ApplyFonts()
end
local addonWindows=setmetatable({},{__mode="k"})
local function ReadableObject(frame)
    return W.IsPublic(frame) and (type(frame)=="table" or type(frame)=="userdata")
end
function W.IsPointerOverFrame(frame)
    if not ReadableObject(frame) then return false end
    if type(frame.IsMouseOver)=="function" then
        local ok,over=pcall(frame.IsMouseOver,frame)
        if ok and W.IsPublic(over) and (over==true or over==1) then return true end
    end
    if type(MouseIsOver)=="function" then
        local ok,over=pcall(MouseIsOver,frame)
        if ok and W.IsPublic(over) and (over==true or over==1) then return true end
    end
    return false
end
local function OwnedFocus(focused)
    for _=1,100 do
        if not ReadableObject(focused) then return false end
        if addonWindows[focused] then return focused:IsVisible() end
        if type(focused.GetParent)~="function" then return false end
        local ok,parent=pcall(focused.GetParent,focused)
        if not ok or parent==focused then return false end
        focused=parent
    end
    return false
end
local function WindowFocus()
    local visible=false
    for frame in pairs(addonWindows) do
        if frame:IsVisible() then
            visible=true
            if W.IsPointerOverFrame(frame) then return true end
        end
    end
    if not visible then return false end
    if type(GetMouseFoci)=="function" then
        local ok,foci=pcall(GetMouseFoci)
        if ok and W.IsPublic(foci) and type(foci)=="table" then
            for _,focus in ipairs(foci) do if OwnedFocus(focus) then return true end end
        end
    elseif type(GetMouseFocus)=="function" then
        local ok,focus=pcall(GetMouseFocus)
        if ok and OwnedFocus(focus) then return true end
    end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focused=pcall(GetCurrentKeyBoardFocus)
        if ok and OwnedFocus(focused) then return true end
    end
    return false
end
local lastWindowAlpha
local function WindowAlpha(force)
    local s=W.settings or W.optionDefaults
    local alpha=s.windowFocusedOpacity==s.windowUnfocusedOpacity and s.windowFocusedOpacity
        or (WindowFocus() and s.windowFocusedOpacity or s.windowUnfocusedOpacity)
    if force~=true and lastWindowAlpha==alpha then return end
    lastWindowAlpha=alpha
    for frame in pairs(addonWindows) do
        if frame.embedded==true then frame:SetAlpha(1)
        elseif frame:GetParent()==UIParent or addonWindows[frame]=="detached" then frame:SetAlpha(alpha) end
    end
end
function W.ApplyWindowPreferences()
    local s=W.settings or W.optionDefaults
    local screenWidth=type(UIParent.GetWidth)=="function" and UIParent:GetWidth()
    local screenHeight=type(UIParent.GetHeight)=="function" and UIParent:GetHeight()
    for frame in pairs(addonWindows) do
        if frame.embedded==true then frame:SetScale(1)
        elseif (frame:GetParent()==UIParent or addonWindows[frame]=="detached") and frame.lootPopupResizing~=true then
            local width,height=frame:GetWidth(),frame:GetHeight()
            local fit=math.min(s.windowScale,type(screenWidth)=="number" and type(width)=="number" and width>0 and (screenWidth-24)/width or s.windowScale,
                type(screenHeight)=="number" and type(height)=="number" and height>0 and (screenHeight-24)/height or s.windowScale)
            frame:SetScale(math.max(.1,fit));frame:SetMovable(not s.windowLocked)
        end
    end
    if W.RefreshModuleIcons then W.RefreshModuleIcons() end
    if W.RestoreLootPopupPositions then W.RestoreLootPopupPositions() end
    WindowAlpha(true)
end
function W.TrackAddonWindow(frame,detached)
    if addonWindows[frame] then return end
    frame.isThemeWindow=true
    addonWindows[frame]=detached and "detached" or true
    if W.TrackCombatFrame then W.TrackCombatFrame(frame) end
    frame:HookScript("OnShow",W.ApplyWindowPreferences)
    W.ApplyWindowPreferences()
    if W.RefreshThemeFrame then W.RefreshThemeFrame(frame) end
end
function W.CenterAddonWindows()
    for frame in pairs(addonWindows) do
        if frame:GetParent()==UIParent then frame:ClearAllPoints();frame:SetPoint("CENTER") end
    end
    if W.ResetLootPopupPositions then W.ResetLootPopupPositions() end
end
C_Timer.NewTicker(.1,WindowAlpha)
local AttachTooltip, ButtonIcon

PaintThemeBackdrop=function(frame,record)
    if W.ClearBlizzardBackdrop then W.ClearBlizzardBackdrop(frame) end
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    if frame.embedded==true and not (frame.inlineDialog==true and W.IsBlizzlikeTheme()) then frame:SetBackdropColor(0,0,0,0);frame:SetBackdropBorderColor(0,0,0,0);return end
    if frame.ignoreGlobalTheme~=true and W.StyleBlizzardBackdrop and W.StyleBlizzardBackdrop(frame,record) then return end
    if frame.flatSurface==true then frame:SetBackdropColor(0,0,0,0);frame:SetBackdropBorderColor(0,0,0,0);return end
    if frame.isThemeWindow==true then frame:SetBackdropColor(.089,.089,.104,record.alpha)
    else frame:SetBackdropColor(record.r,record.g,record.b,record.alpha) end
    frame:SetBackdropBorderColor(unpack(T.iron))
end
local function Backdrop(frame, r, g, b, alpha)
    local record={r=r,g=g,b=b,alpha=alpha or 1};themeFrames[frame]=record;PaintThemeBackdrop(frame,record)
end
function W.RefreshThemeFrame(frame)
    if themeFrames[frame] then PaintThemeBackdrop(frame,themeFrames[frame]) end
    if themeButtons[frame] then themeButtons[frame](frame) end
end

local function Rule(parent, layer, x, y, width, height, color, alpha)
    local line = parent:CreateTexture(nil, layer)
    line:SetPoint("TOPLEFT", x, y)
    line:SetSize(width, height)
    local role;for name,rgb in pairs(T) do if rgb==color then role=name end end
    if role then W.ThemeColor(line,"SetColorTexture",role,alpha) else line:SetColorTexture(color[1],color[2],color[3],alpha or 1) end
    return line
end

local buttonHeight=25
local function PaintButton(button)
    if W.PaintBlizzardButton and W.PaintBlizzardButton(button) then return end
    local enabled = button:IsEnabled()
    local selected = button.selected
    local primary = button.primary
    local hover = button.hover and enabled
    if button.isRaidLink==true then
        button:SetBackdropColor(0,0,0,0);button:SetBackdropBorderColor(0,0,0,0)
        button.accent:SetColorTexture(1,.74,.32,selected and 1 or hover and .8 or .3)
        button.accent:SetHeight(selected and 3 or 1);button.accent:Show()
        button.label:SetTextColor(1,hover and 1 or .91,hover and .9 or .67)
        return
    end
    local tab=button.isModuleTab==true
    if tab then
        local base=button.tabY or -82
        button:ClearAllPoints();button:SetPoint("TOPLEFT",button.tabX,selected and base+6 or base)
        button:SetHeight(selected and 35 or 29)
        button.seam:SetShown(selected)
        button.seam:SetColorTexture(T.crimson[1],T.crimson[2],T.crimson[3],1)
        button.accent:Hide()
    else
        if button.isNavigationTab==true then
            button:ClearAllPoints();button:SetPoint("TOPLEFT",button.tabX,button.tabY+1)
            button:SetHeight(buttonHeight);button.seam:Hide()
        end
        button.accent:SetShown(selected and button.isJournalSubcategory~=true)
    end
    local quiet=button.isModuleTab==true or button.isJournalSubcategory==true or button.isThemeMenuItem==true
    local emphasis=selected or hover
    local shade=hover and .18 or .135
    if button.destructive==true and enabled then
        button:SetBackdropColor(hover and .46 or .29,.055,.065,1)
        button:SetBackdropBorderColor(hover and .98 or .68,.18,.17,1)
        button.label:SetTextColor(1,.86,.79)
    elseif primary and enabled and not selected and button.sortHeader~=true then
        local r,g,b=unpack(T.crimson)
        local tint=button.themePressed and .06 or hover and .19 or .09
        button:SetBackdropColor(.105+r*tint,.105+g*tint,.12+b*tint,1)
        local edge=hover and .84 or .42
        button:SetBackdropBorderColor(.09+r*edge,.09+g*edge,.1+b*edge,1)
        button.label:SetTextColor(unpack(T.bone))
    else
        if quiet and not emphasis then button:SetBackdropColor(0,0,0,0)
        elseif selected then button:SetBackdropColor(.1+T.crimson[1]*.11,.095+T.crimson[2]*.11,.11+T.crimson[3]*.11,1)
        else button:SetBackdropColor(shade,shade,shade+.02,.98) end
        if quiet then button:SetBackdropBorderColor(0,0,0,0)
        else button:SetBackdropBorderColor(unpack(hover and T.crimson or T.iron)) end
        button.label:SetTextColor(unpack((selected or enabled and (not quiet or hover)) and T.bone or T.muted))
    end
end

local function SelectButton(button, selected, canReselect)
    button.selected = selected
    button:SetEnabled(not selected or canReselect==true)
    PaintButton(button)
end
local function DateText(timestamp)
    if not timestamp then return "Unknown (older entry)" end
    local ok, formatted = pcall(W.DisplayDate, "%d %b %Y %H:%M", timestamp)
    return ok and formatted or "Unavailable"
end
local function Reanchor(widget, x, y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", x, y)
end

local function Button(parent, text, width, x, y, action, primary, navigation)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, buttonHeight)
    button:SetPoint("TOPLEFT", x, y)
    button.primary, button.selected, button.hover = primary == true, false, false
    button.destructive = text=="Delete" or text=="Remove"
    button.themePressed=false;button.themeButton=true
    themeButtons[button]=PaintButton
    Backdrop(button, unpack(T.surface))
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    W.TrackFont(button.label,"GameFontHighlightSmall","control")
    button.label:SetPoint("CENTER")
    button.label:SetJustifyH("CENTER");button.label:SetJustifyV("MIDDLE");button.label:SetWordWrap(false)
    button:SetFontString(button.label)
    button:SetText(text)
    button.accent = button:CreateTexture(nil, "OVERLAY")
    button.accent:SetPoint("BOTTOMLEFT", 1, 1)
    button.accent:SetPoint("BOTTOMRIGHT", -1, 1)
    button.accent:SetHeight(2)
    W.ThemeColor(button.accent,"SetColorTexture","crimson")
    button:SetScript("OnClick", action)
    button:SetScript("OnEnter", function(self) self.hover = true; PaintButton(self) end)
    button:SetScript("OnLeave", function(self) self.hover = false; PaintButton(self) end)
    button:SetScript("OnEnable", PaintButton)
    button:SetScript("OnDisable", PaintButton)
    button:HookScript("OnMouseDown",function(self,mouse) if mouse=="LeftButton" then self.themePressed=true;PaintButton(self) end end)
    button:HookScript("OnMouseUp",function(self) self.themePressed=false;PaintButton(self) end)
    button:HookScript("OnHide",function(self) self.themePressed=false;self.hover=false;PaintButton(self) end)
    PaintButton(button)
    if AttachTooltip then
        local actions={Options={"options","Personal settings for this module."},Modules={"modules","Choose another Wendigo Gaming module."},
            ["Create work order"]={"work_orders","Create a guild or private crafting request."},
            ["Add player"]={"add","Add a player to the shared blacklist."},
            ["Add guild"]={"add","Add a guild to the shared blacklist."}}
        local action=actions[text]
        if action then
            if not navigation then ButtonIcon(button,action[1]) end
            AttachTooltip(button,function(self) return self:GetText() end,action[2])
        end
        if text=="X" or text=="x" then AttachTooltip(button,"Close","Close this window. You can also press Escape.") end
    end
    return button
end

local function Label(parent, text, x, y, template)
    local label = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    W.TrackFont(label,template,type(text)=="string" and text:match("^WENDIGO GAMING") and "heading" or nil)
    label:SetPoint("TOPLEFT", x, y)
    label:SetText(text)
    W.ThemeColor(label,"SetTextColor",(template == "GameFontDisableSmall" or template == "GameFontHighlightSmall") and "muted" or "bone")
    if W.TrackThemeWidget and (not template or template=="GameFontNormal" or template=="GameFontNormalLarge") then W.TrackThemeWidget(label,"heading") end
    return label
end

local function Input(parent, width, x, y, max)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width, 25)
    box:SetPoint("TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    W.TrackFont(box,"ChatFontNormal")
    W.ThemeColor(box,"SetTextColor","bone")
    box:SetTextInsets(8, 8, 0, 0)
    Backdrop(box, 0.015, 0.015, 0.02, 0.95)
    box:SetMaxLetters(max)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(T.crimson)) end)
    box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(T.iron)) end)
    return box
end

local function Toggle(parent, text, key, x, y)
    local check = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    check.optionKey = key
    check:SetSize(18, 18)
    check:SetPoint("TOPLEFT", x + 4, y - 4)
    Backdrop(check, 0.025, 0.025, 0.03, 1)
    local checked = check:CreateTexture(nil, "OVERLAY")
    checked:SetPoint("TOPLEFT", 4, -4)
    checked:SetPoint("BOTTOMRIGHT", -4, 4)
    W.ThemeColor(checked,"SetColorTexture","crimson")
    check:SetCheckedTexture(checked)
    local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    W.TrackFont(label,"GameFontHighlightSmall")
    label:SetPoint("LEFT", check, "RIGHT", 8, 0)
    label:SetText(text)
    W.ThemeColor(label,"SetTextColor","bone")
    check.label=label
    local width=label:GetStringWidth()
    width=type(width)=="number" and width or #text*6
    check:SetHitRectInsets(-4,-width-12,-5,-5)
    check:SetScript("OnShow", function(self) self:SetChecked(W.settings and W.settings[key] or false) end)
    check:SetScript("OnClick", function(self)
        W.SetOption(key, self:GetChecked() == true)
    end)
    check:SetScript("OnEnter", function() W.ThemeColor(label,"SetTextColor","crimson") end)
    check:SetScript("OnLeave", function() W.ThemeColor(label,"SetTextColor","bone") end)
    if W.TrackThemeWidget then W.TrackThemeWidget(check,"check",{checked=checked,switch=true}) end
    return check
end

local function Choice(parent, text, key, x, y, width)
    Label(parent, text, x, y)
    local control
    control=Button(parent,"",width or 250,x,y-23,function()
        W.UIComponents.Pick(control,W.optionChoices[key],W.settings[key],function(value) W.SetOption(key,value) end)
    end)
    control.optionKey, control.optionType = key, "choice"
    W.UIComponents.Dropdown(control)
    local valueLabel=control.label
    function control:RefreshValue()
        W.SetFontPreview(self.label,W.IsFontOption(key) and W.settings[key] or nil)
        for _, choice in ipairs(W.optionChoices[key]) do
            if choice[1] == W.settings[key] then self:SetText(choice[2]); return end
        end
        local value=W.settings[key]
        if type(value)=="string" and value:sub(1,7)=="shared:" then
            local registry=key=="alertSound" and W.SharedSounds or W.FontFaces
            local available=registry[value]
            self:SetText(value:sub(8)..(available and " (Shared)" or " (Unavailable)"))
        end
    end
    function control:Step(direction)
        local choices = W.optionChoices[key]
        for index, choice in ipairs(choices) do
            if choice[1] == W.settings[key] then
                W.SetOption(key, choices[(index - 1 + direction) % #choices + 1][1])
                return
            end
        end
    end
    control:EnableMouseWheel(false)
    if type(control.SetPropagateMouseWheel)=="function" then control:SetPropagateMouseWheel(true) end
    control.valueLabel = valueLabel
    return control
end

local function Slider(parent, text, key, x, y, width)
    local range = W.optionRanges[key]
    width=width or 250
    Label(parent, text, x, y)
    local fieldWidth=range.suffix==" seconds" and 122 or 78
    local valueLabel=Input(parent,fieldWidth,x+width-fieldWidth,y+5,24)
    valueLabel:SetTextInsets(4,4,0,0)
    valueLabel:SetSize(fieldWidth,22);valueLabel:SetJustifyH("RIGHT")
    local slider = CreateFrame("Slider", nil, parent)
    slider.optionKey, slider.optionType, slider.syncing = key, "slider", false
    slider.valueLabel = valueLabel
    slider:SetSize(width-12, 18)
    slider:SetPoint("TOPLEFT", x + 6, y - 25)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(range.min * range.factor, range.max * range.factor)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    track:SetColorTexture(unpack(T.iron))
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(14, 20)
    W.ThemeColor(thumb,"SetColorTexture","crimson")
    slider:SetThumbTexture(thumb)
    if W.TrackThemeWidget then W.TrackThemeWidget(slider,"slider",{track=track,thumb=thumb,trackHeight=4,width=14,height=20,trackColor=T.iron}) end
    local function Format(value) return math.floor(value + 0.5) .. range.suffix end
    Label(parent, Format(range.min * range.factor), x, y - 48, "GameFontHighlightSmall")
    local maximum = Label(parent, Format(range.max * range.factor), x + width-80, y - 48, "GameFontHighlightSmall")
    maximum:SetWidth(80)
    maximum:SetJustifyH("RIGHT")
    function slider:RefreshValue()
        local value=key=="windowScale" and type(self.pendingValue)=="number" and self.pendingValue or W.settings[key]*range.factor
        self.syncing = true
        self:SetValue(value)
        self.syncing = false
        if not valueLabel:HasFocus() then valueLabel:SetText(Format(value)) end
    end
    local function Commit(self)
        local raw=self:GetText():gsub("%%",""):gsub("%s*px%s*$",""):gsub("%s*seconds%s*$","")
        local number=tonumber(raw:match("^%s*([+-]?%d*%.?%d+)%s*$"))
        if not number or number~=number then
            self.invalid=true;self:SetBackdropBorderColor(1,0.2,0.2,1)
            if not self:HasFocus() then self:SetText(Format(W.settings[key]*range.factor)) end
            return false
        end
        number=math.max(range.min*range.factor,math.min(range.max*range.factor,math.floor(number+0.5)))
        slider.pendingValue=nil
        self.invalid=false;W.SetOption(key,number/range.factor);self:SetText(Format(number));return true
    end
    valueLabel:SetScript("OnEditFocusGained",function(self)
        self.invalid=false;self:SetBackdropBorderColor(unpack(T.crimson))
        self:SetText(tostring(math.floor(W.settings[key]*range.factor+0.5)));self:HighlightText()
    end)
    valueLabel:SetScript("OnEditFocusLost",function(self)
        if self.cancelled~=true then Commit(self) end
        if self.invalid~=true then self:SetBackdropBorderColor(unpack(T.iron)) end
    end)
    valueLabel:SetScript("OnEnterPressed",function(self)
        if Commit(self) then self.cancelled=true;self:ClearFocus();self.cancelled=false end
    end)
    valueLabel:SetScript("OnEscapePressed",function(self)
        self.cancelled=true;self:ClearFocus();self.cancelled=false;self.invalid=false
        self:SetText(Format(W.settings[key]*range.factor));self:SetBackdropBorderColor(unpack(T.iron))
    end)
    valueLabel:EnableMouseWheel(false)
    if type(valueLabel.SetPropagateMouseWheel)=="function" then valueLabel:SetPropagateMouseWheel(true) end
    W.UIComponents.Tooltip(valueLabel,"Edit "..text,function(self)
        return (self.invalid==true and "Enter a number. " or "").."Type a value and press Enter or click away to save. Escape cancels. Range: "..Format(range.min*range.factor).." to "..Format(range.max*range.factor).."."
    end)
    slider:SetScript("OnValueChanged", function(self, value)
        if self.syncing then return end
        valueLabel.invalid=false;valueLabel:SetBackdropBorderColor(unpack(T.iron))
        if valueLabel:HasFocus() then valueLabel.cancelled=true;valueLabel:ClearFocus();valueLabel.cancelled=false end
        local rounded = math.floor(value + 0.5)
        if key=="windowScale" then
            self.pendingValue=rounded;valueLabel:SetText(Format(rounded))
        else W.SetOption(key, rounded / range.factor) end
    end)
    if key=="windowScale" then
        slider:SetScript("OnMouseUp",function(self,button)
            if button~="LeftButton" or type(self.pendingValue)~="number" then return end
            local value=self.pendingValue;self.pendingValue=nil
            W.SetOption(key,value/range.factor)
        end)
        slider:SetScript("OnHide",function(self)
            self.pendingValue=nil;self:RefreshValue()
        end)
    end
    slider:EnableMouseWheel(false)
    if type(slider.SetPropagateMouseWheel)=="function" then slider:SetPropagateMouseWheel(true) end
    return slider
end

local helpTooltip
local MEDIA="Interface\\AddOns\\Wendigo\\Media\\"
local function DockTooltip(tip,owner,outside)
    local x,y=outside:GetCenter()
    local _,ownerY=owner:GetCenter()
    local width=UIParent.GetWidth and UIParent:GetWidth()
    local left=type(x)=="number" and type(width)=="number" and x*outside:GetEffectiveScale()>width*UIParent:GetEffectiveScale()/2
    local dy=0
    if type(y)=="number" and type(ownerY)=="number" then
        dy=(ownerY*owner:GetEffectiveScale()-y*outside:GetEffectiveScale())/tip:GetEffectiveScale()
    end
    tip:SetOwner(owner,"ANCHOR_NONE")
    tip:ClearAllPoints()
    tip:SetPoint(left and "RIGHT" or "LEFT",outside,left and "LEFT" or "RIGHT",left and -8 or 8,dy)
end
local function ShowHelp(owner)
    local info=owner.uxTip
    if type(info)~="table" then return end
    local title=type(info.title)=="function" and info.title(owner) or info.title
    local body=type(info.body)=="function" and info.body(owner) or info.body
    if not title or title=="" then return end
    if not helpTooltip then
        helpTooltip=CreateFrame("GameTooltip","WendigoGamingHelpTooltip",UIParent,"GameTooltipTemplate,BackdropTemplate")
        if helpTooltip.NineSlice then helpTooltip.NineSlice:Hide() end
        Backdrop(helpTooltip,0.025,0.025,0.03,0.98)
    end
    helpTooltip.uxOwner=owner
    if info.outside then
        DockTooltip(helpTooltip,owner,info.outside)
    else helpTooltip:SetOwner(owner,info.anchor or "ANCHOR_RIGHT") end
    helpTooltip:SetText(title,unpack(W.ThemeTextColor(helpTooltip,"bone")))
    if body and body~="" then helpTooltip:AddLine(body,0.78,0.77,0.73,true) end
    W.StyleTooltipFonts(helpTooltip);helpTooltip:Show()
end
AttachTooltip=function(widget,title,body,anchor,outside)
    widget.uxTip={title=title,body=body,anchor=anchor,outside=outside}
    if widget.uxTipBound~=true then
        widget.uxTipBound=true
        if type(widget.SetMotionScriptsWhileDisabled)=="function" then widget:SetMotionScriptsWhileDisabled(true) end
        widget:HookScript("OnEnter",ShowHelp)
        local function Hide(self)
            if helpTooltip and helpTooltip.uxOwner==self then helpTooltip:Hide();helpTooltip.uxOwner=false end
        end
        widget:HookScript("OnLeave",Hide);widget:HookScript("OnHide",Hide)
    end
    return widget
end
local ModuleMark
do
     
    local columns={dashboard=0,home=0,work_orders=1,blacklist=2,loot=3,options=4,general=4,popout=5,pvp=0}
    local raidColumns={raids=0,reply_going=1,reply_declined=2,reply_pending=3,reply_tentative=4,calendar=5}
    local moduleSizes={12,16,20,24,32}
    local pvpSizes={12,16,20,24,32,48,64,96}
    local marks=setmetatable({},{__mode="k"})
    local function PixelScale()
        if GetPhysicalScreenSize and UIParent.GetHeight then
            local _,height=GetPhysicalScreenSize()
            local units=UIParent:GetHeight()*UIParent:GetEffectiveScale()
            if height and height>0 and units>0 then return height/units end
        end
        return 1
    end
    local function FitIcon(icon,mark,scale)
        scale=scale*icon:GetParent():GetEffectiveScale()
        if scale<=0 or mark.scale==scale then return end
        mark.scale=scale
        local pixels=math.max(1,math.floor(mark.size*scale+.5))
        local side=pixels/scale
        if mark.status=="unavailable" then
            icon:SetSize(math.max(2,pixels-4)/scale,math.max(1,math.floor(pixels/8))/scale)
            return
        end
        icon:SetSize(side,side)
        local sizes=mark.sizes
        local x,y=8+40*mark.column,2
        for i,s in ipairs(sizes) do
            if y+s>128 then x,y=x+sizes[i-1]+8,2 end
            if not sizes[i+1] or pixels<(s+sizes[i+1])/2 then
                icon:SetTexCoord(x/256,(x+s)/256,y/128,(y+s)/128)
                return
            end
            y=y+s+4
        end
    end
    local replyColors={
        going={{.05,.34,.15},{.39,.93,.56}},declined={{.65,.09,.06},{1,.39,.34}},
        tentative={{.60,.31,.025},{1,.78,.25}},pending={{.37,.28,.20},{.78,.77,.82}},
        unavailable={{.42,.34,.26},{.64,.63,.62}}}
    function W.UpdateReplyIcon(icon,status,onDarkButton)
        local mark=marks[icon]
        if status=="" then status="pending" end
        if not replyColors[status] then
            if mark.status then icon:Hide();mark.status=nil end
            return
        end
        local light=not onDarkButton and W.IsBlizzlikeTheme()
        if mark.status==status and mark.light==light then return end
        mark.status,mark.light=status,light
        if status=="unavailable" then
            icon:SetColorTexture(1,1,1,1)
            mark.dash=true
        elseif mark.dash then
            icon:SetTexture(MEDIA.."RaidIcons.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE","LINEAR")
            mark.dash=nil
        end
        mark.column=raidColumns["reply_"..status] or raidColumns.reply_pending;mark.scale=nil
        FitIcon(icon,mark,PixelScale())
        icon:SetAlpha(status=="pending" and .76 or 1)
         
        themeRegions[icon]=nil
        icon:SetVertexColor(unpack(replyColors[status][light and 1 or 2]))
        icon:Show()
    end
    function W.RefreshModuleIcons()
        local scale=PixelScale()
        for icon,mark in pairs(marks) do FitIcon(icon,mark,scale) end
    end
    local events=CreateFrame("Frame")
    events:RegisterEvent("UI_SCALE_CHANGED");events:RegisterEvent("DISPLAY_SIZE_CHANGED")
    events:SetScript("OnEvent",W.RefreshModuleIcons)
    ModuleMark=function(parent,id,x,y,size)
        size=size or 22
        local icon=parent:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("CENTER",parent,"TOPLEFT",x+size/2,y-size/2)
        local sheet=raidColumns[id] and "RaidIcons.tga" or id=="pvp" and "PvPIcons.tga" or "ModuleIcons.tga"
        icon:SetTexture(MEDIA..sheet,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE","LINEAR")
        if icon.SetSnapToPixelGrid then icon:SetSnapToPixelGrid(true) end
        marks[icon]={size=size,column=raidColumns[id] or columns[id] or columns.options,sizes=id=="pvp" and pvpSizes or moduleSizes}
        FitIcon(icon,marks[icon],PixelScale())
        if parent.ignoreThemeText==true then icon:SetVertexColor(1,.82,.49)
        else W.ThemeColor(icon,"SetVertexColor","bone") end
        return icon
    end
end
ButtonIcon=function(button,id,centerPair)
    if type(button.uxIcon)=="table" or type(button.uxIcon)=="userdata" then return button.uxIcon end
    local frame=CreateFrame("Frame",nil,button);frame:EnableMouse(false)
    local size=(button.isNavigationTab==true or button.isOptionsTab==true) and 20 or 16
    frame:SetSize(size,size)
    if centerPair then
         
        local gap=6
        button.label:ClearAllPoints();button.label:SetPoint("CENTER",button,"CENTER",(size+gap)/2,0)
        button.label:SetJustifyH("CENTER");button.label:SetWordWrap(false)
        frame:SetPoint("RIGHT",button.label,"LEFT",-gap,0)
    elseif button:GetText()=="" or not button:GetText() then
        frame:SetPoint("CENTER",button,"CENTER",0,0)
    else
        frame:SetPoint("LEFT",8,0)
        button.label:ClearAllPoints();button.label:SetPoint("CENTER",10,0)
    end
    if id=="add" or id=="modules" then
        local shapes=id=="add" and {{1,7,14,2},{7,1,2,14}} or {{1,1,5,5},{9,1,5,5},{1,9,5,5},{9,9,5,5}}
        for _,r in ipairs(shapes) do
            local p=frame:CreateTexture(nil,"ARTWORK");p:SetPoint("TOPLEFT",r[1],-r[2]);p:SetSize(r[3],r[4]);p:SetColorTexture(unpack(T.bone))
            W.TrackThemeWidget(p,"glyph",{button=button})
        end
    else frame.icon=ModuleMark(frame,id,0,0,size);W.TrackThemeWidget(frame.icon,"icon",{button=button}) end
    button.uxIcon=frame
    return frame
end
local function Help(parent,title,body,x,y)
    local button=Button(parent,"?",20,x,y,function() end)
    button:SetSize(20,20);button.isHelp=true
    AttachTooltip(button,title,body);return button
end
local function Dropdown(button)
    local arrow=button:CreateTexture(nil,"ARTWORK");arrow:SetPoint("RIGHT",-5,0);arrow:SetSize(18,18)
    arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up");arrow:SetTexCoord(0.2,0.8,0.2,0.8)
    button.dropdownArrow=arrow
    button.isThemeDropdown=true
    button.label:ClearAllPoints();button.label:SetPoint("LEFT",9,0)
    button.label:SetWidth(math.max(20,(button:GetWidth() or 150)-34));button.label:SetJustifyH("LEFT");button.label:SetWordWrap(false)
    W.RefreshThemeFrame(button)
    return button
end
local function Search(box,placeholder,body)
    box:SetTextInsets(8,28,0,0)
    box.placeholder=box:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    W.TrackFont(box.placeholder,"GameFontHighlightSmall")
    box.placeholder:SetPoint("LEFT",8,0);W.ThemeColor(box.placeholder,"SetTextColor","muted")
    box.placeholder:SetWidth(math.max(20,(box:GetWidth() or 160)-36));box.placeholder:SetJustifyH("LEFT");box.placeholder:SetWordWrap(false)
    box.clearSearch=Button(box,"x",18,0,0,function() box:SetText("");box:SetFocus() end)
    box.clearSearch:ClearAllPoints();box.clearSearch:SetPoint("RIGHT",-3,0);box.clearSearch:SetSize(18,18)
    AttachTooltip(box.clearSearch,"Clear search","Show all matching entries again.")
    function box:RefreshSearch()
        local text=type(placeholder)=="function" and placeholder() or placeholder
        self.placeholder:SetText(text);self.placeholder:SetShown(self:GetText()=="" and not self:HasFocus())
        self.clearSearch:SetShown(self:GetText()~="")
    end
    box:HookScript("OnTextChanged",box.RefreshSearch);box:HookScript("OnEditFocusGained",box.RefreshSearch)
    box:HookScript("OnEditFocusLost",box.RefreshSearch);box:HookScript("OnShow",box.RefreshSearch)
    AttachTooltip(box,"Search",body or "Filter the list by name or reason.")
    box:RefreshSearch();return box
end
local function Feedback(label,text,kind)
    label:SetText(text or "");label.feedbackKind=kind
    if kind=="error" then if W.IsBlizzlikeTheme() then label:SetTextColor(.67,.10,.045) else label:SetTextColor(1,0.42,0.38) end
    elseif kind=="success" then if W.IsBlizzlikeTheme() then label:SetTextColor(.16,.35,.075) else label:SetTextColor(0.73,0.87,0.68) end
    else label:SetTextColor(unpack(T.bone)) end
end
local function RefreshHelp()
    if helpTooltip and helpTooltip.uxOwner and helpTooltip.uxOwner~=false then
        local owner=helpTooltip.uxOwner
        if owner:IsVisible() then ShowHelp(owner) else helpTooltip:Hide();helpTooltip.uxOwner=false end
    end
end
local choiceMenu
local function HideMenu() if choiceMenu then choiceMenu:Hide() end end
local function SortIndicator(button,title,active,ascending)
    if type(button.sortArrow)~="table" and type(button.sortArrow)~="userdata" then
        button.sortArrow=button:CreateTexture(nil,"ARTWORK")
        button.sortArrow:SetTexture(MEDIA.."SortArrow.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE","LINEAR")
        button.sortArrow:SetSize(12,9)
        W.ThemeColor(button.sortArrow,"SetVertexColor","bone")
    end
    button.sortArrow:SetTexCoord(0,1,ascending and 1 or 0,ascending and 0 or 1);button.sortArrow:SetShown(active)
    button.sortHeader=true;button.sortAscending=ascending==true;button:SetText(title)
    local label=button.label
    label:ClearAllPoints();label:SetPoint("LEFT",8,0);label:SetJustifyH("LEFT")
    local available=math.max(20,button:GetWidth()-(active and 31 or 16))
    local textWidth=label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth()
    label:SetWidth(math.min(available,math.ceil(textWidth and textWidth>0 and textWidth or #title*7)+1))
    button.sortArrow:ClearAllPoints();button.sortArrow:SetPoint("LEFT",label,"RIGHT",5,0)
    button.primary,button.selected=active==true,false;button:SetEnabled(true);PaintButton(button)
end
local function Pick(anchor,choices,selected,callback,refresh)
    if not refresh and choiceMenu and choiceMenu:IsShown() and choiceMenu.anchor==anchor then choiceMenu:Hide();return choiceMenu end
    if not choiceMenu then
        choiceMenu=CreateFrame("Frame","WendigoGamingChoiceMenu",UIParent,"BackdropTemplate")
        choiceMenu:SetFrameStrata("TOOLTIP");choiceMenu:EnableMouse(true);choiceMenu.rows={}
        Backdrop(choiceMenu,0.025,0.025,0.03,1)
        W.TrackAddonWindow(choiceMenu)
        W.TrackCombatFrame(choiceMenu,false)
        choiceMenu.scroll=CreateFrame("Slider",nil,choiceMenu,"UIPanelScrollBarTemplate")
        choiceMenu.scroll:SetPoint("TOPRIGHT",-3,-18);choiceMenu.scroll:SetPoint("BOTTOMRIGHT",-3,18);choiceMenu.scroll:SetWidth(16)
        choiceMenu.scroll:SetOrientation("VERTICAL");choiceMenu.scroll:SetValueStep(1);choiceMenu.scroll:SetObeyStepOnDrag(true)
        choiceMenu.scroll:SetScript("OnValueChanged",function(_,value)
            if choiceMenu.syncing then return end
            choiceMenu.offset=math.floor(value+0.5);choiceMenu.refresh()
        end)
        choiceMenu:SetScript("OnUpdate",function()
            if not choiceMenu.anchor:IsVisible() then HideMenu();return end
            if type(IsMouseButtonDown)=="function" and IsMouseButtonDown("LeftButton")
                and not W.IsPointerOverFrame(choiceMenu) and not W.IsPointerOverFrame(choiceMenu.anchor) then HideMenu() end
        end)
        table.insert(UISpecialFrames,"WendigoGamingChoiceMenu")
    end
    local menu=choiceMenu
    local height=math.min(#choices,10)*26+8
    menu.anchor=anchor;menu:SetParent(UIParent);menu:ClearAllPoints()
    menu:SetClampedToScreen(true);menu:SetSize(math.max(anchor:GetWidth(),190),height);menu.offset=0
    local above=anchor.openAbove==true
    local top,bottom=anchor:GetTop(),anchor:GetBottom()
    if type(top)=="number" and type(bottom)=="number" and UIParent:GetHeight()>0 then
        local up=UIParent:GetHeight()*UIParent:GetEffectiveScale()-top*anchor:GetEffectiveScale()
        local down=bottom*anchor:GetEffectiveScale()
        local need=(height+3)*menu:GetEffectiveScale()
        if above and up<need then above=up>down elseif not above and down<need then above=up>down end
    end
    if above then menu:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,3)
    else menu:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-3) end
    function menu.refresh()
        menu.syncing=true;menu.scroll:SetMinMaxValues(0,math.max(0,#choices-10));menu.scroll:SetValue(menu.offset);menu.syncing=false
        menu.scroll:SetShown(#choices>10)
        for _,row in ipairs(menu.rows) do row:Hide() end
        for i=1,math.min(10,#choices) do
            local choice=choices[menu.offset+i]
            local row=menu.rows[i]
            if not row then row=Button(menu,"",184,4,-4-(i-1)*26,function() end);row.isThemeMenuItem=true;row.choiceDetail=false;menu.rows[i]=row end
            local width=math.max(anchor:GetWidth()-8,182)-(#choices>10 and 20 or 0)
            row:SetWidth(width);row:SetText(choice[2]);row.selected=choice[1]==selected;PaintButton(row)
            W.SetFontPreview(row.label,W.IsFontOption(anchor.optionKey) and choice[1] or nil)
            row.label:ClearAllPoints();row.label:SetPoint("LEFT",8,0);row.label:SetWidth(width-16);row.label:SetJustifyH("LEFT");row.label:SetWordWrap(false)
            if choice.detail then
                if not row.choiceDetail then
                    row.choiceDetail=Label(row,"",0,0,"GameFontHighlightSmall")
                    row.choiceDetail:ClearAllPoints();row.choiceDetail:SetPoint("RIGHT",-10,0)
                    row.choiceDetail:SetJustifyH("RIGHT")
                end
                row.label:SetWidth(math.max(24,width-134))
                row.choiceDetail:SetText(choice.detail);row.choiceDetail:Show()
            elseif row.choiceDetail then row.choiceDetail:Hide() end
            local detail=choice.rank and (choice.rank..(choice.class and choice.class~="" and " | "..choice.class or "")) or nil
            AttachTooltip(row,choice[2],detail)
            row:SetScript("OnClick",function() menu:Hide();callback(choice[1],choice[2]) end);row:Show()
        end
    end
    menu:EnableMouseWheel(true);menu:SetScript("OnMouseWheel",function(_,delta)
        menu.offset=math.max(0,math.min(math.max(0,#choices-10),menu.offset-delta));menu.refresh()
    end)
    menu.refresh();menu:Show();return menu
end
function W.OpenPlayerActions(anchor,actions)
    if W.CombatUIBlocked() or #actions==0 then return end
    local menu=Pick(anchor,actions,nil,function(action) action() end,true)
    if type(GetCursorPosition)~="function" then return end
    local x,y=GetCursorPosition()
    if not W.IsPublic(x) or not W.IsPublic(y) then return end
    local scale=menu:GetEffectiveScale()
    if type(scale)=="number" and scale>0 and type(x)=="number" and type(y)=="number" then
        menu:ClearAllPoints();menu:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale,y/scale)
    end
end
local guildMemberInputs=setmetatable({},{__mode="k"})
local function HideMemberMenu(box)
    if choiceMenu and choiceMenu.anchor==box then HideMenu() end
end
local function SelectGuildMember(box,name)
    local state=box.guildMemberLookup;local member=W.roster[name]
    if not member or state.filter and not state.filter(name,member) then state:Refresh();return false end
    local label=W.DisplayName(name);state.setting=true;box:SetText(label);state.setting=false
    box.selectedMember=name;state.selectedLabel=label;state.guild=W.guildKey
    box:SetCursorPosition(#label);HideMemberMenu(box);box:ClearFocus();return true
end
local function GuildMemberInput(box,filter)
    local state=guildMemberInputs[box]
    if state then state.filter=filter;return box end
    state={box=box,filter=filter,matches={}};guildMemberInputs[box]=state;box.guildMemberLookup=state;box.selectedMember=false
    function state:Refresh()
        if not box:IsVisible() or not box:HasFocus() then HideMemberMenu(box);return end
        self.matches=W.GuildMemberMatches(box:GetText(),self.filter)
        if #self.matches==0 then HideMemberMenu(box);return end
        Pick(box,self.matches,self.matches[1][1],function(name) SelectGuildMember(box,name) end,true)
    end
    box:HookScript("OnTextChanged",function(self,user)
        if state.setting then return end
        self.selectedMember=false;state.selectedLabel=nil
        if user then state:Refresh() else HideMemberMenu(self) end
    end)
    box:HookScript("OnEditFocusGained",function() state:Refresh() end)
    box:HookScript("OnEditFocusLost",function()
        if choiceMenu and choiceMenu.anchor==box and W.IsPointerOverFrame(choiceMenu) then return end
        HideMemberMenu(box)
    end)
    box:HookScript("OnHide",function() HideMemberMenu(box) end)
    box:HookScript("OnEscapePressed",function() HideMemberMenu(box) end)
    local function Complete()
        if not choiceMenu or choiceMenu.anchor~=box or not choiceMenu:IsShown() then return end
        local first=W.GuildMemberMatches(box:GetText(),state.filter)[(choiceMenu.offset or 0)+1]
        if first then SelectGuildMember(box,first[1]) end
    end
    box:HookScript("OnEnterPressed",Complete);box:HookScript("OnTabPressed",Complete)
    return box
end
local function GuildMemberValue(box)
    local state=guildMemberInputs[box];if not state then return W.ResolveGuildMemberName(box:GetText()) end
    local name=box.selectedMember;local member=type(name)=="string" and W.roster[name]
    if member and state.guild==W.guildKey and state.selectedLabel==box:GetText() and (not state.filter or state.filter(name,member)) then return name end
    return W.ResolveGuildMemberName(box:GetText(),state.filter)
end
function W.RefreshGuildMemberInputs()
    for box,state in pairs(guildMemberInputs) do
        local name=box.selectedMember;local member=type(name)=="string" and W.roster[name]
        if not member or state.guild~=W.guildKey or state.filter and not state.filter(name,member) then box.selectedMember=false;state.selectedLabel=nil end
        if box:HasFocus() and box:IsVisible() then state:Refresh() else HideMemberMenu(box) end
    end
end
W.UIComponents = {Backdrop=Backdrop, Button=Button, buttonHeight=buttonHeight, Label=Label, Input=Input, Toggle=Toggle, SelectButton=SelectButton, DateText=DateText, Choice=Choice, Slider=Slider,
    Tooltip=AttachTooltip,DockTooltip=DockTooltip,Help=Help,ButtonIcon=ButtonIcon,ModuleMark=ModuleMark,Dropdown=Dropdown,Search=Search,Feedback=Feedback,RefreshHelp=RefreshHelp,
    Pick=Pick,HideMenu=HideMenu,GuildMemberInput=GuildMemberInput,GuildMemberValue=GuildMemberValue,
    SortIndicator=SortIndicator,Emphasize=function(button,primary) button.primary=primary==true;PaintButton(button) end}
 
function W.UIComponents.DismissHelp()
    if helpTooltip then helpTooltip.uxOwner=false;helpTooltip:Hide() end
end
function W.UIComponents.QuietAction(button)
    button.quietAction=true
    button.isThemeMenuItem=true
    PaintButton(button)
end
function W.UIComponents.Destructive(button,enabled)
    button.destructive=enabled~=false
    if button.destructive and button.quietAction==true then
        button.quietAction=false
        button.isThemeMenuItem=false
    end
    PaintButton(button)
    return button
end
function W.UIComponents.DirectoryRow(row,selected,icon)
    if row.directoryReady~=true then
        row.directoryReady=true
        row.selection=row:CreateTexture(nil,"BACKGROUND",nil,5)
        row.selection:SetAllPoints()
        W.ThemeColor(row.selection,"SetColorTexture","crimson",row.lootSelection==true and .26 or .14)
        row.stripe=Rule(row,"ARTWORK",0,0,row.lootSelection==true and 5 or 3,1,T.crimson)
        row.stripe:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT",0,0)
        local hover=row:CreateTexture(nil,"BACKGROUND",nil,7)
        hover:SetAllPoints();W.ThemeColor(hover,"SetColorTexture","muted",.11);hover:Hide()
        row:HookScript("OnEnter",function() hover:Show() end)
        row:HookScript("OnLeave",function() hover:Hide() end)
        row:HookScript("OnHide",function() hover:Hide() end)
        W.TrackThemeWidget(row,"directory",{hover=hover,icon=icon})
    end
    row.selection:SetShown(selected==true);row.stripe:SetShown(selected==true)
end
function W.UIComponents.EmptyMark(parent,module)
    local mark=CreateFrame("Frame",nil,parent)
    mark:SetSize(124,32);mark:EnableMouse(false)
    ModuleMark(mark,module,46,0,32):SetAlpha(.58)
    for _,x in ipairs({0,90}) do Rule(mark,"ARTWORK",x,-16,34,1,T.muted,.5) end
    return mark
end
function W.UIComponents.Divider(parent,x,y,width,height)
    return Rule(parent,"ARTWORK",x,y,width,height,T.iron,.78)
end
function W.UIComponents.DirectoryLabel(parent,text,x,y,width,template)
    local l=Label(parent,text,x,y,template or "GameFontNormal")
    l:SetWidth(width);l:SetJustifyH("LEFT");l:SetWordWrap(false)
    return l
end
function W.UIComponents.ProfessionButton(parent,width,x,y,feedback)
    local C=W.UIComponents
    local row=C.Button(parent,"",width,x,y,function(self)
        if self.professionID then feedback(W.OpenWorkProfession(self.professionID)) end
    end)
    row.isThemeMenuItem=true;W.RefreshThemeFrame(row)
    row:SetHeight(36);row.label:Hide()
    row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(28,28);row.icon:SetPoint("LEFT",6,0)
    row.name=C.DirectoryLabel(row,"",42,-3,width-72,"GameFontHighlightSmall")
    row.count=C.DirectoryLabel(row,"",42,-19,width-72,"GameFontHighlightSmall")
    row.openIcon=ModuleMark(row,"popout",width-22,-11,14)
    row.openIcon:SetAlpha(.7)
    C.Tooltip(row,"Open profession","Open this profession to load learned recipes. With automatic syncing on, new recipes are shared with your guild.")
    function row:Display(profession)
        self.professionID=profession and profession.id or false
        self:SetShown(profession~=nil)
        if not profession then return end
        self:SetEnabled(W.ModuleEnabled("work_orders"))
        self.icon:SetTexture(W.WorkProfessionIcon(profession.id));self.name:SetText(profession.name)
        self.count:SetText(profession.scanned and (profession.count..(profession.count==1 and " recipe loaded" or " recipes loaded")) or "Open this profession")
        local loaded=profession.scanned and profession.count>0
        local learnedColor=W.IsBlizzlikeTheme() and {.12,.34,.08} or W.AppearanceColors.emerald
        self.name:SetTextColor(unpack(loaded and learnedColor or W.ThemeTextColor(self.name,"bone")))
        self.count:SetTextColor(unpack(loaded and learnedColor or W.ThemeTextColor(self.count,"muted")))
    end
    row:Hide()
    return row
end
function W.TrackOptionsPanel(panel,controls) optionPanels[panel]=controls end

local function RefreshControls(controls,key)
    for _,control in ipairs(controls) do
        if not key or control.optionKey==key then
            if control.optionType=="choice" or control.optionType=="slider" then control:RefreshValue()
            else control:SetChecked(W.settings[control.optionKey]) end
        end
    end
end

function W.RefreshOptionControls(key)
    for _,controls in pairs(optionPanels) do RefreshControls(controls,key) end
end

function W.RefreshOptions()
    if not W.settings then return end
    if W.RefreshLootOptions then W.RefreshLootOptions(true) end
    if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions() end
    if W.RefreshGuildSyncOptions then W.RefreshGuildSyncOptions() end
    for _, controls in pairs(optionPanels) do
        RefreshControls(controls)
        if controls.nameplatePreview then W.StyleNameplateBorder(controls.nameplatePreview.border, controls.nameplatePreview,false) end
        for _,preview in ipairs(controls.appearancePreviews or {}) do
            W.StyleAppearance(preview.frame,preview.prefix,preview.frame.text)
        end
        if controls.refreshLooks then controls.refreshLooks() end
        if controls.refreshNotifications then controls.refreshNotifications() end
        for _,stage in ipairs(controls.visualPreviews or {}) do if stage:IsVisible() then stage:Refresh() end end
        for _,card in ipairs(controls.presetCards or {}) do
            SelectButton(card.button,W.AppearancePresetMatches(card.preset,card.target()))
        end
    end
    RefreshHelp()
end

function W.UIComponents.BlacklistEditor(parent,id,personal,save)
    local frame=CreateFrame("Frame",id,parent,"BackdropTemplate")
    frame:Hide();frame:SetSize(540,260);frame:SetPoint("CENTER",window,"CENTER")
    frame:SetFrameStrata("DIALOG");frame:SetFrameLevel(window:GetFrameLevel()+40)
    frame:EnableMouse(true);Backdrop(frame,.025,.025,.03,1);W.TrackAddonWindow(frame)
    frame.title=Label(frame,"",18,-18,"GameFontNormalLarge")
    W.PopupHeader(frame,frame.title)
    frame.nameLabel=Label(frame,"",18,-58)
    frame.nameBox=Input(frame,504,18,-78,160)
    Label(frame,"Reason (up to 160 characters)",18,-118)
    frame.reasonBox=Input(frame,504,18,-138,160)
    frame.error=W.UIComponents.DirectoryLabel(frame,"",18,-172,504,"GameFontHighlightSmall")
    frame.error:SetWordWrap(true)
    local function Focus(box) frame.nameBox:ClearFocus();frame.reasonBox:ClearFocus();box:SetFocus() end
    frame.nameBox:SetScript("OnTabPressed",function() Focus(frame.reasonBox) end)
    frame.reasonBox:SetScript("OnTabPressed",function() Focus(frame.nameBox) end)
    frame.nameBox:SetScript("OnEnterPressed",function() Focus(frame.reasonBox) end)
    frame:SetScript("OnHide",function() frame.nameBox:ClearFocus();frame.reasonBox:ClearFocus() end)
    function frame:Valid()
        if not self:IsVisible() or W.CombatUIBlocked() or not W.ModuleEnabled("blacklist") then return false end
        if personal then return self.member==W.player end
        return self.guildKey==W.guildKey and self.member==W.player and self.kind==activeTab and W.CanEdit()
            and (not self.original or W.CanManageDashboard() and W.Find(self.original,self.kind)~=nil)
    end
    function frame:Fill(name,reason)
        self.key=name or false
        self.display=name and W.DisplayName(name,self.kind) or ""
        self.nameBox:SetText(self.display);self.reasonBox:SetText(reason or "")
        Feedback(self.error,"","normal")
    end
    frame.saveButton=Button(frame,"",172,18,-215,function()
        if not frame:Valid() then frame:Hide();return end
        local name=frame.nameBox:GetText()
        if name==frame.display and frame.key then name=frame.key end
        local ok,message=save(frame,name,frame.reasonBox:GetText())
        if ok then frame:Hide() else Feedback(frame.error,message or "Could not save this entry.","error") end
    end,true)
    frame.clear=Button(frame,"Clear fields",110,202,-215,function()
        frame:Fill();Focus(frame.nameBox)
    end)
    Button(frame,"Cancel",104,418,-215,function() frame:Hide() end)
    frame.useTarget=Button(frame,"Use target",110,412,-78,function()
        if not frame:Valid() or frame.original then return end
        local player=UnitIsPlayer("target")
        local name
        if W.IsPublic(player) and player then
            if frame.kind=="guild" then name=W.UnitGuild("target") else name=W.UnitName("target") end
        end
        if not name then Feedback(frame.error,"Target a player with a visible "..(frame.kind=="guild" and "guild." or "name."),"error");return end
        local record=(personal and W.FindPersonal or W.Find)(name,frame.kind)
        frame:Fill(name,record and record.reason);Focus(frame.reasonBox)
    end)
    AttachTooltip(frame.nameBox,"Blacklist name",function()
        if frame.original and not personal then return "Recorded kills and deaths stay with the original name." end
        return frame.kind=="guild" and "Enter the guild name." or "Enter the player's first and last name."
    end)
    AttachTooltip(frame.reasonBox,"Reason",personal and "Only you can see this reason." or "Guild members can see this reason.")
    AttachTooltip(frame.useTarget,"Use target",function()
        return frame.kind=="guild" and "Use your target's guild." or "Use your target's player name."
    end)
    function frame:Open(kind,name,record,editing)
        self.kind,self.original,self.guildKey,self.member=kind,editing and name or false,W.guildKey,W.player
        self.title:SetText((personal and "Personal blacklist" or "Guild blacklist").."   /   "..(editing and "Edit " or "Add ")..kind)
        self.nameLabel:SetText(kind=="guild" and "Guild name" or "Player name (First Last)")
        self.nameBox:SetWidth(editing and 504 or 382)
        self.saveButton:SetText(personal and "Save personal entry" or editing and "Save changes" or "Save guild entry")
        self.useTarget:SetShown(not editing);self.clear:SetShown(not editing)
        self:Fill(name,record and record.reason)
        self:Show();Focus(name and self.reasonBox or self.nameBox)
    end
    table.insert(UISpecialFrames,id)
    return frame
end

local function SelectTab(kind)
    if kind=="killed" then kind="dashboard" end
    if kind=="player" or kind=="guild" then sharedKind=kind end
    HideMenu()
    if kind == "history" and not W.CanManageDashboard() then return end
    if rowMenu then rowMenu:Hide() end
    if entryEditor then entryEditor:Hide() end
    if matchPopup then matchPopup:Hide() end
    if kind == "dashboard" and dashboardPanel then dashboardPanel.recentOffset = 0 end
    activeTab, page, listOffset = kind, 1, 0
    searchBox:SetText("")
    W.RefreshUI()
end

RefreshMatchPopup = function()
    if not matchPopup or not matchPopup:IsShown() then return end
    local popup = matchPopup
    if popup.guildKey ~= W.guildKey or not W.Find(popup.targetName, popup.targetKind) then popup:Hide(); return end
    local list = W.MatchLeaderboard(popup.targetName, popup.targetKind, popup.period)
    popup.offset = math.max(0, math.min(popup.offset, math.max(0, #list - #popup.rows)))
    popup.updating = true
    popup.scroll:SetMinMaxValues(0, math.max(0, #list - #popup.rows))
    popup.scroll:SetValue(popup.offset)
    popup.scroll:SetShown(#list > #popup.rows)
    popup.updating = false
    for index, choice in ipairs(W.optionChoices.dashboardPeriod) do SelectButton(popup.filters[index], choice[1] == popup.period) end
    local kills, deaths = 0, 0
    for _, record in ipairs(list) do kills = kills + record.kills; deaths = deaths + record.deaths end
    popup.summary:SetText(string.format("%d members | %d kills / %d deaths", #list, kills, deaths))
    for index, row in ipairs(popup.rows) do
        local record = list[popup.offset + index]
        row.record = record
        row:SetShown(record ~= nil)
        if record then
            row.name:SetText(W.DisplayName(record.name))
            row.kills:SetText(record.kills); row.deaths:SetText(record.deaths)
        end
    end
    popup.empty:SetShown(#list == 0)
end

local function OpenMatchLeaderboard(name, kind)
    if not W.Find(name, kind) then return end
    tooltip:Hide()
    if not matchPopup then
        local popup = CreateFrame("Frame", "WendigoGamingMatchLeaderboard", window, "BackdropTemplate")
        W.TrackAddonWindow(popup)
        matchPopup = popup
        popup:SetSize(700, 550); popup:SetPoint("CENTER")
        popup:SetFrameLevel(window:GetFrameLevel() + 30); popup:EnableMouse(true)
        Backdrop(popup, 0.025, 0.025, 0.03, 0.99)
        W.ThemeColor(popup,"SetBackdropBorderColor","crimson")
        popup.title = Label(popup, "", 20, -18, "GameFontNormalLarge")
        W.PopupHeader(popup,popup.title)
        popup.title:SetWidth(620); popup.title:SetWordWrap(false)
        Button(popup, "x", 24, 664, -10, function() popup:Hide() end)
        popup.filters = {}
        for index, choice in ipairs(W.optionChoices.dashboardPeriod) do
            local period = choice[1]
            popup.filters[index] = Button(popup, choice[2], 120, 20 + (index - 1) * 132, -56, function()
                popup.period, popup.offset = period, 0; RefreshMatchPopup()
            end)
        end
        popup.summary = Label(popup, "", 20, -94, "GameFontHighlightSmall")
        Label(popup, "GUILD MEMBER", 26, -124)
        Label(popup, "KILLS", 452, -124); Label(popup, "DEATHS", 552, -124)
        Rule(popup, "ARTWORK", 20, -145, 660, 1, T.crimson)
        popup.rows = {}
        popup:EnableMouseWheel(true)
        popup:SetScript("OnMouseWheel", function(_, delta) popup.scroll:SetValue(popup.offset - delta * 3) end)
        for index = 1, 12 do
            local row = CreateFrame("Frame", nil, popup)
            row:SetSize(630, 27); row:SetPoint("TOPLEFT", 20, -149 - (index - 1) * 27)
            local bg = row:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.045 or 0.015)
            row.name = Label(row, "", 6, -7, "GameFontHighlightSmall")
            row.name:SetWidth(405); row.name:SetWordWrap(false); row.name:SetJustifyH("LEFT")
            row.name:SetTextColor(unpack(T.bone))
            row.kills = Label(row, "", 432, -7, "GameFontHighlightSmall")
            row.deaths = Label(row, "", 532, -7, "GameFontHighlightSmall")
            popup.rows[index] = row
        end
        popup.scroll = CreateFrame("Slider", nil, popup, "BackdropTemplate")
        popup.scroll:SetSize(14, 320); popup.scroll:SetPoint("TOPRIGHT", -20, -149)
        popup.scroll:SetOrientation("VERTICAL"); popup.scroll:SetValueStep(1); popup.scroll:SetObeyStepOnDrag(true)
        Backdrop(popup.scroll, 0.04, 0.04, 0.045, 1)
        local thumb = popup.scroll:CreateTexture(nil, "OVERLAY"); thumb:SetSize(12, 24); W.ThemeColor(thumb,"SetColorTexture","crimson")
        popup.scroll:SetThumbTexture(thumb)
        if W.TrackThemeWidget then W.TrackThemeWidget(popup.scroll,"scroll",{thumb=thumb,width=12,height=24}) end
        popup.scroll:SetScript("OnValueChanged", function(_, value)
            if not popup.updating then popup.offset = math.floor(value + 0.5); RefreshMatchPopup() end
        end)
        popup.empty = Label(popup, "No recorded kills or deaths for this period.", 26, -167, "GameFontHighlightSmall")
        table.insert(UISpecialFrames, "WendigoGamingMatchLeaderboard")
        popup:Hide()
    end
    matchPopup.targetName, matchPopup.targetKind, matchPopup.guildKey = name, kind, W.guildKey
    matchPopup.period, matchPopup.offset = W.settings.dashboardPeriod or "all", 0
    matchPopup.title:SetText(W.DisplayName(name, kind) .. " | Leaderboard")
    matchPopup:Show(); RefreshMatchPopup()
end

local function SaveGuildEntry(form,name,reason)
    local key
    if form.kind=="guild" then key=W.NormalizeGuild(name) else key=W.Normalize(name) end
    if not key then return false,form.kind=="guild" and "Enter a valid guild name." or "Enter a valid player name (First Last)." end
    local ok
    if form.original then
        if key~=form.original and W.Find(key,form.kind) then return false,"That name is already on the guild blacklist." end
        ok=W.UpdateEntry(form.original,key,reason,form.kind)
    else
        ok=W.Edit(key,reason,false,form.kind)
    end
    if not ok then return false,"Could not save the guild entry. Check your rank and the blacklist limit." end
    window.directory.guild,window.directory.kind,window.directory.target=W.guildKey,form.kind,key
    window.directory.reveal=true
    searchBox:SetText("");W.RefreshUI()
    return true
end

local function OpenEntryEditor(name,kind,adding)
    if kind~="guild" and kind~="player" then return end
    if not W.CanEdit() or activeTab~=kind or not window:IsShown() or W.CombatUIBlocked() then return end
    local record=name and W.Find(name,kind)
    if not adding and not (record and W.CanManageDashboard()) then return end
    if not entryEditor then
        entryEditor=W.UIComponents.BlacklistEditor(window,"WendigoGamingEntryEditor",false,SaveGuildEntry)
    end
    HideMenu();tooltip:Hide();searchBox:ClearFocus()
    entryEditor:Open(kind,name,record,not adding)
end

local function OpenRowMenu(name, kind)
    if not W.Find(name, kind) then return end
    if not W.CanManageDashboard() then OpenMatchLeaderboard(name, kind); return end
    tooltip:Hide()
    if not rowMenu then
        local overlay = CreateFrame("Frame", "WendigoGamingRowMenu", UIParent)
        W.TrackCombatFrame(overlay,false)
        rowMenu = overlay
        overlay:SetAllPoints(UIParent); overlay:SetFrameStrata("DIALOG"); overlay:SetFrameLevel(window:GetFrameLevel() + 50)
        overlay:EnableMouse(true); overlay:SetScript("OnMouseDown", function() overlay:Hide() end)
        local menu = CreateFrame("Frame", nil, overlay, "BackdropTemplate")
        overlay.menu = menu
        menu:SetSize(216, 148); menu:SetClampedToScreen(true); menu:EnableMouse(true)
        W.TrackAddonWindow(menu,true)
        W.TrackCombatFrame(menu,false)
        Backdrop(menu, 0.025, 0.025, 0.03, 0.99); W.ThemeColor(menu,"SetBackdropBorderColor","crimson")
        overlay.buttons = {}
        for index, label in ipairs({ "Delete", "Edit", "Create bounty", "Leaderboard" }) do
            overlay.buttons[index] = Button(menu, label, 200, 8, -8 - (index - 1) * 34, function()
                local target, targetKind, guild = overlay.targetName, overlay.targetKind, overlay.guildKey
                overlay:Hide()
                if guild ~= W.guildKey or not W.CanManageDashboard() or not W.Find(target, targetKind) then return end
                if index == 1 then W.Edit(target, "", true, targetKind)
                elseif index == 2 then OpenEntryEditor(target, targetKind)
                elseif index == 3 then if targetKind=="player" then W.ShowBountyCreator(target) end
                else OpenMatchLeaderboard(target, targetKind) end
            end)
        end
        table.insert(UISpecialFrames, "WendigoGamingRowMenu")
        overlay:Hide()
    end
    if entryEditor then entryEditor:Hide() end
    if matchPopup then matchPopup:Hide() end
    rowMenu.buttons[3]:SetEnabled(kind=="player")
    rowMenu.targetName, rowMenu.targetKind, rowMenu.guildKey = name, kind, W.guildKey
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    rowMenu.menu:ClearAllPoints(); rowMenu.menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    rowMenu:Show()
end

local function BuildEntryDirectory()
    local C=W.UIComponents
    local pane=CreateFrame("Frame",nil,window)
    local height=pageSize*rowHeight+29
    pane:SetPoint("TOPLEFT",382,-C.bannerContentTop-37);pane:SetSize(444,height);pane:Hide()
    pane.divider=C.Divider(pane,0,0,1,height)
    pane.name=C.SectionBar(pane,"",16,0,428,42).title
    W.TrackFont(pane.name,nil,"control")
    W.ThemeColor(pane.name,"SetTextColor","bone")
    pane.reason=C.DirectoryLabel(pane,"",18,-56,402)
    pane.reason:SetHeight(60);pane.reason:SetWordWrap(true);pane.reason:SetJustifyV("TOP")
    pane.author=C.DirectoryLabel(pane,"",18,-120,412,"GameFontHighlightSmall")
    pane.ratio=C.DirectoryLabel(pane,"",18,-144,410)
    pane.reward=C.DirectoryLabel(pane,"",18,-170,412,"GameFontHighlightSmall")
    C.Divider(pane,18,-194,416,1)
    C.Label(pane,"Guild leaderboard",18,-207)
    C.Label(pane,"Kills",302,-207,"GameFontHighlightSmall")
    C.Label(pane,"Deaths",370,-207,"GameFontHighlightSmall")
    pane.rows={}
    for i=1,5 do
        local y=-234-(i-1)*25
        pane.rows[i]={C.DirectoryLabel(pane,"",18,y,260),Label(pane,"",306,y),Label(pane,"",378,y)}
    end
    local function Current()
        if pane.guild==W.guildKey and pane.kind==activeTab and pane.target then return W.Find(pane.target,pane.kind) end
    end
    pane.full=Button(pane,"Full leaderboard",160,18,-375,function()
        local r=Current();if r then OpenMatchLeaderboard(r.name,pane.kind) end
    end)
    pane.edit=Button(pane,"Edit entry",112,190,-375,function()
        local r=Current();if r and W.CanManageDashboard() then OpenEntryEditor(r.name,pane.kind) end
    end)
    pane.more=Button(pane,"Actions",110,314,-375,function()
        local r=Current();if r then OpenRowMenu(r.name,pane.kind) end
    end)
    pane.bounty=Button(pane,"Set bounty",160,18,-412,function()
        local r=Current();if r and pane.kind=="player" then W.ShowBountyCreator(r.name) end
    end,true)
    function pane:Refresh(records,offset)
        local entry=records[offset+1]
        if self.guild==W.guildKey and self.kind==activeTab then
            for _,r in ipairs(records) do if r.name==self.target then entry=r;break end end
        end
        self:SetShown(entry~=nil)
        if not entry then self.target=false;return end
        self.guild,self.kind,self.target=W.guildKey,activeTab,entry.name
        self.name:SetText(W.DisplayName(entry.name,activeTab))
        self.reason:SetText(entry.reason~="" and entry.reason or "No reason recorded")
        local source=entry.createdBy and "Added by "..W.DisplayName(entry.createdBy) or entry.createdAt and "Added"
        self.author:SetText(source and (source..(entry.createdAt and "  /  "..DateText(entry.createdAt) or "")) or "Original details unavailable")
        self.ratio:SetText("Guild kills / deaths     "..W.RatioText(entry.name,activeTab))
        local reward=0
        if activeTab=="player" then
            for _,b in ipairs(W.BountyList()) do
                if b.target==entry.name and W.BountyView(b).state=="active" then reward=reward+b.reward end
            end
        end
        self.reward:SetText(reward>0 and "Active rewards    "..W.WorkMoneyIcons(reward) or "Last edited by "..W.DisplayName(entry.actor)..(entry.updatedAt and "  /  "..DateText(entry.updatedAt) or ""))
        local list=W.MatchLeaderboard(entry.name,activeTab,"all")
        for i,row in ipairs(self.rows) do
            local member=list[i]
            row[1]:SetText(member and W.DisplayName(member.name) or i==1 and "No encounters yet." or "")
            row[2]:SetText(member and member.kills or "");row[3]:SetText(member and member.deaths or "")
        end
        self.edit:SetShown(W.CanManageDashboard());self.more:SetShown(W.CanManageDashboard())
        self.bounty:SetShown(activeTab=="player")
    end
    window.directory=pane
end

local function BuildDashboard()
    local panel = CreateFrame("Frame", "WendigoGamingDashboard", window)
    dashboardPanel = panel
    panel:SetPoint("TOPLEFT", 24, -W.UIComponents.bannerContentTop)
    panel:SetSize(802,516)
    local function Card(y, height, x, width)
        local card = CreateFrame("Frame", nil, panel, "BackdropTemplate")
        card:SetSize(width or 802, height)
        card:SetPoint("TOPLEFT", x or 0, y)
        Backdrop(card, 0, 0, 0, PANEL_OPACITY)
        return card
    end
    W.BountyUI.BuildOverview(panel)
    local leaders = Card(-45, 193, 0, 390)
    local heading=W.UIComponents.SectionBar(leaders,"TOP BLACKLIST KILLS",1,-1,388,33)
    Button(heading, "Full leaderboard", 160, 218, -4, function() SelectTab("leaderboard") end)
    panel.periodTabs = {}
    for index, choice in ipairs(W.optionChoices.dashboardPeriod) do
        local period, caption = choice[1], choice[2]
        local button = Button(leaders, caption, 112, 16 + (index - 1) * 120, -38, function()
            W.settings.dashboardPeriod = period
            W.RefreshUI()
        end)
        button.isJournalTab=true
        button:SetScript("OnEnter", function(self)
            self.hover = true; PaintButton(self)
            tooltip:SetOwner(self, "ANCHOR_RIGHT")
            tooltip:SetText(caption, unpack(W.ThemeTextColor(tooltip,"bone")))
            if period == "all" then tooltip:AddLine("All recorded guild-member blacklist kills and deaths.", 1, 1, 1, true)
            else
                tooltip:AddLine(period == "week" and "Monday 00:00 UTC through the current week." or "The first day of the calendar month at 00:00 UTC onward.", 1, 1, 1, true)
                tooltip:AddLine("Older undated totals cannot be assigned to a week or month.", 0.7, 0.7, 0.7, true)
            end
            W.StyleTooltipFonts(tooltip);tooltip:Show()
        end)
        button:SetScript("OnLeave", function(self) self.hover = false; PaintButton(self); tooltip:Hide() end)
        panel.periodTabs[period] = button
    end
    Label(leaders, "GUILD MEMBER", 16, -68, "GameFontHighlightSmall")
    local killsHeading = Label(leaders, "KILLS", 236, -68, "GameFontHighlightSmall")
    killsHeading:SetWidth(60); killsHeading:SetJustifyH("RIGHT")
    local deathsHeading = Label(leaders, "DEATHS", 306, -68, "GameFontHighlightSmall")
    deathsHeading:SetWidth(60); deathsHeading:SetJustifyH("RIGHT")
    panel.leaderRows = {}
    for index = 1, 5 do
        local row = CreateFrame("Frame", nil, leaders)
        row:SetPoint("TOPLEFT", 16, -89 - (index - 1) * 19)
        row:SetSize(358, 18)
        W.UIComponents.TableShade(row,index)
        row.name = Label(row, "", 0, -2, "GameFontHighlightSmall")
        row.name:SetWidth(214); row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
        row.name:SetTextColor(unpack(T.bone))
        row.kills = Label(row, "", 220, -2)
        row.kills:SetWidth(60); row.kills:SetJustifyH("RIGHT")
        row.deaths = Label(row, "", 290, -2)
        row.deaths:SetWidth(60); row.deaths:SetJustifyH("RIGHT")
        panel.leaderRows[index] = row
    end
    panel.empty = Label(leaders, "No guild members loaded.", 16, -92, "GameFontHighlightSmall")
    local recent = Card(-45, 193, 404, 398)
    panel.leaders,panel.recent=leaders,recent
    function panel:LayoutOverview(leaderCount,recentCount)
        local height=self.bounties:GetHeight()
        local paired=self.pairedHeight
        if leaderCount then paired=math.max(117,98+math.min(5,leaderCount)*19,67+math.min(3,recentCount)*42)
        elseif type(paired)~="number" then return end
        if self.bountyHeight==height and self.pairedHeight==paired then return end
        self.bountyHeight,self.pairedHeight=height,paired
        leaders:SetHeight(paired);recent:SetHeight(paired)
        local y=-height-10
        leaders:ClearAllPoints();leaders:SetPoint("TOPLEFT",0,y)
        recent:ClearAllPoints();recent:SetPoint("TOPLEFT",404,y)
        local top=height+paired+20
        W.PersonalUI.ResizeAttackers(top,self:GetHeight()-top)
    end
    W.UIComponents.SectionBar(recent,"RECENT KILLS",1,-1,396,33)
    panel.recentHint = Label(recent, "", 16, -38, "GameFontHighlightSmall")
    panel.recentOffset = 0
    local function ScrollRecent(_, delta)
        local maximum = math.max(0, #W.RecentKillList() - 3)
        panel.recentOffset = math.max(0, math.min(maximum, panel.recentOffset - delta))
        W.RefreshUI()
    end
    recent:EnableMouseWheel(true)
    recent:SetScript("OnMouseWheel", ScrollRecent)
    panel.recentRows = {}
    for index = 1, 3 do
        local row = CreateFrame("Frame", nil, recent)
        row:SetSize(366, 40)
        W.UIComponents.TableShade(row,index)
        row:SetPoint("TOPLEFT", 16, -58 - (index - 1) * 42)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", ScrollRecent)
        row.victim = Label(row, "", 0, -1)
        row.victim:SetWidth(366); row.victim:SetJustifyH("LEFT"); row.victim:SetWordWrap(false)
        row.member = Label(row, "", 0, -20, "GameFontHighlightSmall")
        row.member:SetWidth(160); row.member:SetJustifyH("LEFT"); row.member:SetWordWrap(false)
        row.when = Label(row, "", 170, -20, "GameFontHighlightSmall")
        row.when:SetWidth(196); row.when:SetJustifyH("RIGHT")
        row:SetScript("OnEnter", function(self)
            local kill = self.kill
            if not kill then return end
            tooltip:SetOwner(self, "ANCHOR_RIGHT")
            tooltip:SetText(W.DisplayName(kill.victim), unpack(W.ThemeTextColor(tooltip,"bone")))
            tooltip:AddLine("Guild member: " .. W.DisplayName(kill.member), 1, 1, 1)
            tooltip:AddLine("Date and time: " .. DateText(kill.timestamp), 1, 1, 1)
            if W.IsEventCorrected(kill.member, "kills", kill.sequence) then
                tooltip:AddLine("Excluded from K/D by a stat correction from Buss Bandito.", 1, 0.65, 0.15, true)
            end
            if kill.guild ~= "" then tooltip:AddLine("Opponent guild: " .. W.DisplayName(kill.guild, "guild"), 1, 1, 1, true) end
            tooltip:AddLine(kill.source == "honor" and "Honorable-kill credit (may be shared)" or "Confirmed killing blow", 0.7, 0.7, 0.7, true)
            W.StyleTooltipFonts(tooltip);tooltip:Show()
        end)
        row:SetScript("OnLeave", function() tooltip:Hide() end)
        panel.recentRows[index] = row
    end
    panel.recentEmpty = Label(recent, "No recent blacklist kills recorded yet.", 16, -74, "GameFontHighlightSmall")
    local boundary = W.PeriodStart("week") .. ":" .. W.PeriodStart("month")
    C_Timer.NewTicker(30, function()
        if not window:IsShown() then return end
        local current = W.PeriodStart("week") .. ":" .. W.PeriodStart("month")
        if current ~= boundary then boundary = current; W.PrunePeriodStats(); W.PrunePeriodMatches(); W.RefreshUI() end
    end)
    panel:Hide()
end

local function VisibleLeaders(members)
    if not W.settings.hideInactivePlayers then return members end
    local active={}
    for _,member in ipairs(members) do
        if member.kills>0 or member.deaths>0 then active[#active+1]=member end
    end
    return active
end

local function RefreshDashboard()
    local period = W.settings.dashboardPeriod or "all"
    for key, button in pairs(dashboardPanel.periodTabs) do SelectButton(button, key == period) end
    local leaders = VisibleLeaders(W.PeriodLeaderboard(period))
    dashboardPanel.empty:SetText(W.data and "No activity for this period." or "No guild members loaded.")
    dashboardPanel.empty:SetShown(#leaders == 0)
    for index, row in ipairs(dashboardPanel.leaderRows) do
        local member = leaders[index]
        row:SetShown(member ~= nil)
        if member then
            row.name:SetText(index .. ". " .. W.DisplayName(member.name))
            row.kills:SetText(tostring(member.kills))
            row.deaths:SetText(tostring(member.deaths))
        else
            row.name:SetText("");row.kills:SetText("0");row.deaths:SetText("0")
        end
    end
    local recent = W.RecentKillList()
    W.BountyUI.RefreshOverview(#leaders,#recent)
    if dashboardPanel.recentGuild ~= W.guildKey then dashboardPanel.recentOffset, dashboardPanel.recentGuild = 0, W.guildKey end
    local offset = math.max(0, math.min(dashboardPanel.recentOffset, math.max(0, #recent - 3)))
    dashboardPanel.recentOffset = offset
    dashboardPanel.recentHint:SetText(#recent > 3 and string.format("%d-%d of %d", offset + 1, math.min(offset + 3, #recent), #recent) or "")
    dashboardPanel.recentEmpty:SetShown(#recent == 0)
    for index, row in ipairs(dashboardPanel.recentRows) do
        local kill = recent[offset + index]
        row.kill = kill
        row:SetShown(kill ~= nil)
        if kill then
            row.victim:SetText(W.DisplayName(kill.victim))
            row.member:SetText(W.DisplayName(kill.member))
            row.when:SetText(DateText(kill.timestamp))
        end
    end
end

local function ConfirmHistoryDeletion(panel,selected)
    if not W.CanManageDashboard() or not panel:IsVisible() or W.CombatUIBlocked() then return end
    local prompt=panel.deletePrompt
    if not prompt then
        prompt=CreateFrame("Frame","WendigoGamingDeleteHistory",panel,"BackdropTemplate")
        panel.deletePrompt=prompt
        prompt:Hide();prompt:SetSize(440,180);prompt:SetPoint("CENTER",window,"CENTER")
        prompt:SetFrameStrata("DIALOG");prompt:SetFrameLevel(window:GetFrameLevel()+40)
        prompt:EnableMouse(true);Backdrop(prompt,.025,.025,.03,1);W.TrackAddonWindow(prompt)
        W.PopupHeader(prompt,Label(prompt,"Delete history entry?",18,-18,"GameFontNormalLarge"))
        prompt.detail=W.UIComponents.DirectoryLabel(prompt,"",18,-50,404)
        prompt.detail:SetWordWrap(true)
        W.UIComponents.DirectoryLabel(prompt,"Removed for everyone. K/D totals stay unchanged.",18,-100,404,"GameFontHighlightSmall")
        prompt.cancel=Button(prompt,"Cancel",106,18,-137,function() prompt:Hide() end)
        prompt.remove=Button(prompt,"Delete entry",142,280,-137,function()
            local entry=prompt.selection
            prompt:Hide()
            if entry and panel:IsVisible() and activeTab=="history" and entry.guild==W.guildKey
                and entry.actor==W.player and W.CanManageDashboard() and not W.CombatUIBlocked() then
                W.DeleteHistoryRecord(entry.kind,entry.member,entry.sequence)
            end
        end)
        W.UIComponents.Destructive(prompt.remove)
        prompt:SetScript("OnHide",function() prompt.selection=nil end)
        panel:HookScript("OnHide",function() prompt:Hide() end)
        table.insert(UISpecialFrames,"WendigoGamingDeleteHistory")
    end
    prompt.selection=selected
    prompt.detail:SetText(W.DisplayName(selected.member)..(selected.kind=="kill" and " killed " or " died to ")..
        W.DisplayName(selected.opponent).."\n"..DateText(selected.timestamp))
    tooltip:Hide();prompt:Show()
end

local function BuildHistory()
    local panel = CreateFrame("Frame", "WendigoGamingHistory", window, "BackdropTemplate")
    historyPanel = panel
    panel.deletePrompt=false
    panel:SetPoint("TOPLEFT", 24, -W.UIComponents.bannerContentTop)
    panel:SetSize(802,516)
    Backdrop(panel, 0, 0, 0, PANEL_OPACITY)
    panel.page, panel.filter = 1, "all"
    panel.search = Input(panel, 495, 10, 0, 160)
    panel.search:SetScript("OnTextChanged", function() panel.page = 1; W.RefreshUI() end)
    Search(panel.search,"Search member or opponent...","Filter recorded guild combat by member or opponent.")
    panel.filters = {}
    for index, choice in ipairs({ { "all", "All" }, { "kill", "Kills" }, { "death", "Deaths" } }) do
        local kind = choice[1]
        panel.filters[kind] = Button(panel, choice[2], 88, 520 + (index - 1) * 92, 0, function()
            panel.filter, panel.page = kind, 1
            W.RefreshUI()
        end)
    end
    for _, column in ipairs({ { "EVENT", 8 }, { "GUILD MEMBER", 70 }, { "OPPONENT", 260 }, { "DATE / TIME", 540 } }) do Label(panel, column[1], column[2], -42, "GameFontHighlightSmall") end
    Rule(panel, "ARTWORK", 6, -60, 790, 1, T.iron)
    panel.rows = {}
    for index = 1, 15 do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(802, 27)
        row:SetPoint("TOPLEFT", 0, -64 - (index - 1) * 28)
        row:EnableMouse(true)
        row.entry = false
        local fill = row:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints(); fill:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.045 or 0.015)
        row.kind = Label(row, "", 8, -8, "GameFontHighlightSmall")
        row.member = Label(row, "", 70, -8, "GameFontHighlightSmall")
        row.member:SetWidth(180); row.member:SetJustifyH("LEFT"); row.member:SetWordWrap(false)
        row.opponent = Label(row, "", 260, -8, "GameFontHighlightSmall")
        row.opponent:SetWidth(270); row.opponent:SetJustifyH("LEFT"); row.opponent:SetWordWrap(false)
        row.opponent:SetTextColor(unpack(T.bone))
        row.when = Label(row, "", 540, -8, "GameFontHighlightSmall")
        row.when:SetWidth(180); row.when:SetJustifyH("LEFT"); row.when:SetWordWrap(false)
        local function Selection()
            local item = row.entry
            if item then return {kind=item.kind,member=item.record.member,sequence=item.record.sequence,
                guild=W.guildKey,actor=W.player,opponent=item.opponent,timestamp=item.record.timestamp} end
        end
        row.deleteButton = Button(row, "Delete", 64, 732, -1, function(self)
            local selected = self.pendingDelete or Selection()
            self.pendingDelete = false
            if not selected or activeTab ~= "history" then return end
            if selected.guild ~= W.guildKey then W.Print("Your guild changed. Select the history record again."); return end
            ConfirmHistoryDeletion(panel,selected)
        end)
        row.deleteButton.pendingDelete = false
        row.deleteButton:SetScript("OnMouseDown", function(self) self.pendingDelete = Selection() or false end)
        row.deleteButton:SetScript("OnEnter", function(self)
            self.hover = true; PaintButton(self)
            tooltip:SetOwner(self, "ANCHOR_RIGHT")
            tooltip:SetText("Delete history entry", unpack(W.ThemeTextColor(tooltip,"bone")))
            tooltip:AddLine("Removes this entry for the guild. K/D and period totals stay unchanged.", 1, 1, 1, true)
            W.StyleTooltipFonts(tooltip);tooltip:Show()
        end)
        row.deleteButton:SetScript("OnLeave", function(self) self.hover = false; PaintButton(self); tooltip:Hide() end)
        row:SetScript("OnEnter", function(self)
            local item = self.entry
            if not item or not W.CanManageDashboard() then return end
            tooltip:SetOwner(self, "ANCHOR_RIGHT")
            tooltip:SetText(item.kind == "kill" and "Blacklist kill" or "Death to blacklist", unpack(W.ThemeTextColor(tooltip,"bone")))
            tooltip:AddLine("Guild member: " .. W.DisplayName(item.record.member), 1, 1, 1)
            tooltip:AddLine((item.kind == "kill" and "Killed: " or "Killed by: ") .. W.DisplayName(item.opponent), 1, 1, 1, true)
            tooltip:AddLine("Date and time: " .. DateText(item.record.timestamp), 1, 1, 1)
            if W.IsEventCorrected(item.record.member, item.kind == "kill" and "kills" or "deaths", item.record.sequence) then
                tooltip:AddLine("Excluded from K/D by a stat correction from Buss Bandito.", 1, 0.65, 0.15, true)
            end
            if item.record.guild ~= "" then tooltip:AddLine("Opponent guild: " .. W.DisplayName(item.record.guild, "guild"), 1, 1, 1, true) end
            tooltip:AddLine(item.kind == "death" and "Confirmed death recap" or (item.record.source == "honor" and "Honorable-kill credit (may be shared)" or "Confirmed killing blow"), 0.7, 0.7, 0.7, true)
            W.StyleTooltipFonts(tooltip);tooltip:Show()
        end)
        row:SetScript("OnLeave", function() tooltip:Hide() end)
        panel.rows[index] = row
    end
    panel.empty = Label(panel, "No matching kills or deaths recorded.", 10, -100, "GameFontHighlightSmall")
    panel.previous = Button(panel, "Previous", 100, 10, -491, function() panel.page = math.max(1, panel.page - 1); W.RefreshUI() end)
    panel.next = Button(panel, "Next", 100, 690, -491, function() panel.page = panel.page + 1; W.RefreshUI() end)
    panel.pageLabel = Label(panel, "", 130, -498, "GameFontHighlightSmall")
    panel:Hide()
end

local function RefreshHistory()
    if not W.CanManageDashboard() then historyPanel:Hide(); return end
    local list = W.CombatHistoryList(historyPanel.filter, historyPanel.search:GetText())
    if historyPanel.guildKey ~= W.guildKey then
        if historyPanel.deletePrompt then historyPanel.deletePrompt:Hide() end
        historyPanel.page, historyPanel.guildKey = 1, W.guildKey
    end
    local pages = math.max(1, math.ceil(#list / 15))
    historyPanel.page = math.min(historyPanel.page, pages)
    local count = #list == 1 and "1 record" or #list .. " records"
    historyPanel.pageLabel:SetText(count .. (pages > 1 and string.format(" | Page %d / %d", historyPanel.page, pages) or ""))
    historyPanel.previous:SetShown(pages > 1)
    historyPanel.next:SetShown(pages > 1)
    Reanchor(historyPanel.pageLabel, pages > 1 and 130 or 10, -498)
    historyPanel.previous:SetEnabled(historyPanel.page > 1)
    historyPanel.next:SetEnabled(historyPanel.page < pages)
    historyPanel.empty:SetShown(#list == 0)
    for kind, button in pairs(historyPanel.filters) do SelectButton(button, kind == historyPanel.filter) end
    for index, row in ipairs(historyPanel.rows) do
        local item = list[(historyPanel.page - 1) * 15 + index]
        row.entry = item or false
        row:SetShown(item ~= nil)
        if item then
            row.kind:SetText(item.kind == "kill" and "Kill" or "Death")
            if item.kind=="kill" then row.kind:SetTextColor(unpack(W.ThemeTextColor(row.kind,"bone")))
            elseif W.IsBlizzlikeTheme() then row.kind:SetTextColor(.54,.055,.025)
            else row.kind:SetTextColor(.95,.55,.4) end
            row.member:SetText(W.DisplayName(item.record.member))
            row.opponent:SetText(W.DisplayName(item.opponent))
            row.when:SetText(DateText(item.record.timestamp))
        end
    end
end

function W.RefreshSyncLabel()
    if W.RefreshMainSyncLabel then W.RefreshMainSyncLabel() end
    if not lastSyncLabel then return end
    lastSyncLabel:SetText("Last sync: " .. (W.lastSync and W.DisplayDate("%H:%M %d/%m/%y", W.lastSync) or "Never"))
end

function W.RefreshUpdatePopup()
    if not updatePopup or not updatePopup:IsShown() then return end
    local newer = W.GetNewerVersion()
    if not newer then updatePopup:Hide(); return end
    updatePopup.installed:SetText("Installed version: v" .. W.version)
    updatePopup.available:SetText("Newer version: v" .. newer)
end

function W.HideUpdatePopup()
    if updatePopup then updatePopup:Hide() end
end

function W.ShowUpdatePopup(owner)
    if W.CombatUIBlocked() then return end
    if W.openingModule then return end
    owner = owner or window
    if not owner or not owner:IsShown() or not W.GetNewerVersion() then return end
    if not updatePopup then
        local popup = CreateFrame("Frame", "WendigoGamingUpdatePopup", owner, "BackdropTemplate")
        W.TrackAddonWindow(popup)
        updatePopup = popup
        W.TrackCombatFrame(popup,false)
        popup:SetSize(500, 240); popup:SetPoint("CENTER")
        popup:SetFrameLevel(owner:GetFrameLevel() + 80); popup:EnableMouse(true)
        Backdrop(popup, 0.025, 0.025, 0.03, 0.99)
        W.ThemeColor(popup,"SetBackdropBorderColor","crimson")
        local gear=W.UIComponents.ModuleMark(popup,"options",22,-20,22)
        W.TrackThemeWidget(gear,"icon")
        popup.title=Label(popup, "New release available", 58, -22, "GameFontNormalLarge")
        W.PopupHeader(popup,popup.title,46)
        local versions=CreateFrame("Frame",nil,popup,"BackdropTemplate")
        versions:SetPoint("TOPLEFT",20,-62);versions:SetSize(460,66);Backdrop(versions,.012,.012,.016,1)
        popup.installed = Label(versions, "", 14, -12, "GameFontHighlightSmall")
        popup.available = Label(versions, "", 14, -38)
        local message = Label(popup, "Get the latest Wendigo release from your guild. Install the addon files, then reload your UI.", 24, -145, "GameFontHighlightSmall")
        message:SetWidth(452); message:SetJustifyH("LEFT");message:SetWordWrap(true)
        popup.closeButton = Button(popup, "Got it", 110, 366, -198, function() popup:Hide() end, true)
        table.insert(UISpecialFrames, "WendigoGamingUpdatePopup")
        popup:Hide()
    end
    updatePopup:SetParent(owner)
    updatePopup:ClearAllPoints(); updatePopup:SetPoint("CENTER", owner, "CENTER")
    updatePopup:SetFrameLevel(owner:GetFrameLevel() + 80)
    updatePopup:Show(); W.RefreshUpdatePopup()
end

function W.RefreshUI()
    if not window or not window:IsShown() then return end
    W.RefreshSyncLabel()
    if listGuildKey ~= W.guildKey then listOffset, listGuildKey = 0, W.guildKey end
    if rowMenu and rowMenu:IsShown() and (rowMenu.guildKey ~= W.guildKey or not W.CanManageDashboard() or not W.Find(rowMenu.targetName, rowMenu.targetKind)) then rowMenu:Hide() end
    if entryEditor and entryEditor:IsShown() and not entryEditor:Valid() then entryEditor:Hide() end
    RefreshMatchPopup()
    local manageHistory=W.CanManageDashboard()
    if activeTab == "history" and not manageHistory then activeTab = "dashboard" end
    local leaderboard = activeTab == "leaderboard"
    local dashboard = activeTab == "dashboard"
    local history = activeTab == "history"
    local bounties=activeTab=="bounties"
    local private = activeTab=="personal" or bounties
    local blacklist = activeTab == "player" or activeTab == "guild"
    local editable = blacklist and W.CanEdit()
    local rank = W.GuildRank() or (W.data and "Rank pending" or "No guild")
    status:SetText(W.DisplayName(W.player) .. " | " .. rank)
    window.directory:Hide()
    editor:SetShown(editable)
    searchBox:SetWidth(blacklist and (editable and 280 or 432) or 450)
    searchBox.placeholder:SetWidth(searchBox:GetWidth()-36)
    sharedSelector:SetShown(blacklist)
    sharedSelector:SetText(activeTab=="guild" and "Guilds" or "Players")
    local showSuggestions=blacklist and W.data~=nil and W.roster[W.player]~=nil
    window.suggestions:SetShown(showSuggestions)
    if showSuggestions then
        window.suggestions:SetText(editable and ("Review suggestions ("..#W.FilterSuggestions(false)..")") or "Suggest blacklist")
    end
    W.RefreshSuggestions()
    Reanchor(searchBox,blacklist and 160 or 24,-W.UIComponents.bannerContentTop)
    if window.showHistory~=manageHistory then
        window.showHistory=manageHistory
        historyTab:SetShown(manageHistory)
        window.banner:LayoutTabs()
    end
    window.selectedNavigationTab=blacklist and "guild" or activeTab
    window.banner:SelectTab(window.selectedNavigationTab)
    window.banner.privacy:SetShown(activeTab=="personal")
    dashboardPanel:SetShown(dashboard)
    historyPanel:SetShown(history)
    if not history then historyPanel.search:ClearFocus() end
    for _, widget in ipairs(listWidgets) do widget:SetShown(not dashboard and not history and not private) end
    columnName:SetShown(blacklist)
    columnReason:Hide()
    columnActor:SetShown(blacklist)
    listScrollBar:Hide()
    sortName:SetShown(leaderboard)
    sortKills:SetShown(leaderboard)
    sortDeaths:SetShown(leaderboard)
    window.hideInactive:SetShown(leaderboard)
    window.hideInactive:SetChecked(W.settings.hideInactivePlayers)
    local sort = W.settings.leaderboardSort or "kills"
    local ascending=(sort=="name")~=(W.settings.leaderboardReverse==true)
    SortIndicator(sortName,"GUILD MEMBER",sort=="name",ascending)
    SortIndicator(sortKills,"BLACKLIST KILLS",sort=="kills",ascending)
    SortIndicator(sortDeaths,"DEATHS TO BLACKLIST",sort=="deaths",ascending)
    W.PersonalUI.Show(activeTab)
    W.BountyUI.Show(activeTab)
    if dashboard or history or private then
        for _, row in ipairs(rows) do row.record = nil; row:Hide() end
        tooltip:Hide()
        if history then RefreshHistory() elseif dashboard then RefreshDashboard() end
        RefreshHelp()
        return
    end
    addButton:SetText(activeTab == "guild" and "Add guild" or "Add player")
    columnName:SetText(leaderboard and "GUILD MEMBER" or (activeTab == "guild" and "GUILD" or "PLAYER"))
    columnReason:SetText(leaderboard and "BLACKLIST KILLS" or "REASON")
    columnActor:SetText(leaderboard and "DEATHS TO BLACKLIST" or "GUILD K/D RATIO")
    local top = -W.UIComponents.bannerContentTop-37-29
    Reanchor(listScroller, 24, top)
    listScroller:SetSize(blacklist and 344 or 802, pageSize * rowHeight)
    Reanchor(listBackground, 24, top + 29)
    listBackground:SetSize(blacklist and 344 or 802, pageSize * rowHeight + 29)
    headerRule:SetWidth(blacklist and 344 or 802);window.listEmpty:SetWidth(blacklist and 288 or 730)
    Reanchor(headerRule, 24, top + 3)
    Reanchor(columnName, 30, top + 21)
    Reanchor(columnReason, 266, top + 21)
    Reanchor(columnActor, 222, top + 21)
    Reanchor(sortName, 24, top + 29)
    Reanchor(sortKills, 260, top + 29)
    Reanchor(sortDeaths, 616, top + 29)
    local records = {}
    local query = string.lower(searchBox:GetText())
    searchBox:RefreshSearch()
    if leaderboard then
        for _, member in ipairs(VisibleLeaders(W.Leaderboard(sort))) do
            if query == "" or string.lower(W.DisplayName(member.name)):find(query, 1, true) then records[#records + 1] = member end
        end
    elseif W.data then
        for _, record in pairs(W.data.records) do
            if W.Kind(record) == activeTab and not record.deleted and (query == "" or string.lower(W.DisplayName(record.name, activeTab) .. " " .. record.reason):find(query, 1, true)) then records[#records + 1] = record end
        end
    end
    if not leaderboard then table.sort(records, function(a, b) return a.name < b.name end) end
    if leaderboard and W.settings.leaderboardReverse then
        for i=1,math.floor(#records/2) do local opposite=#records-i+1;records[i],records[opposite]=records[opposite],records[i] end
    end
    local pages = math.max(1, math.ceil(#records / pageSize))
    page = math.min(page, pages)
    local offset = (page - 1) * pageSize
    local paged = leaderboard and pages > 1
    previousButton:SetShown(paged); nextButton:SetShown(paged)
    previousButton:SetEnabled(page > 1); nextButton:SetEnabled(page < pages)
    Reanchor(window.pageLabel, paged and 145 or 24, -664)
    if blacklist then
        if window.directory.reveal==true then
            window.directory.reveal=false
            for i,r in ipairs(records) do if r.name==window.directory.target then listOffset=i-1;break end end
        end
        listOffset = math.max(0, math.min(listOffset, math.max(0, #records - pageSize)))
        offset = listOffset
        listScrollBar.updating = true
        listScrollBar:SetMinMaxValues(0, math.max(0, #records - pageSize))
        listScrollBar:SetValue(listOffset)
        listScrollBar:SetHeight(pageSize * rowHeight - 4)
        listScrollBar:SetShown(#records > pageSize)
        listScrollBar.updating = false
        local count=#records.." "..activeTab..(#records==1 and "" or "s")
        window.pageLabel:SetText(count .. (#records>pageSize and string.format(" | Showing %d-%d", offset + 1, math.min(#records, offset + pageSize)) or ""))
    else
        local count = #records == 1 and "1 guild member" or #records .. " guild members"
        window.pageLabel:SetText(count .. (paged and string.format(" | Page %d / %d", page, pages) or ""))
    end
    if blacklist then window.directory:Refresh(records,offset) end
    window.listEmpty:SetText(#records==0 and (not W.data and "Join a guild to view its shared blacklist." or query~="" and "No matching entries." or leaderboard and W.settings.hideInactivePlayers and "No activity yet. Clear Hide inactive players to see all members." or "No entries yet.") or "")
    for i, row in ipairs(rows) do
        row:SetWidth(blacklist and 322 or 802)
        row.name:SetWidth(blacklist and 182 or 225);row.reason:SetShown(leaderboard)
        Reanchor(row.actor,blacklist and 198 or 598,-6)
        row.actor:SetWidth(blacklist and 124 or 198)
        local record = i <= pageSize and records[offset + i] or nil
        row.record = record
        if record then
            W.UIComponents.DirectoryRow(row,blacklist and window.directory.target==record.name)
            row.name:SetText(W.DisplayName(record.name, activeTab))
            row.reason:SetText(leaderboard and tostring(record.kills) or (record.reason ~= "" and record.reason or "No reason recorded"))
            row.actor:SetText(leaderboard and tostring(record.deaths) or W.RatioText(record.name, W.Kind(record),true))
            row:Show()
        else row:Hide() end
    end
    RefreshHelp()
end

local function MakeNavigationTab(parent,label,id,x,y,width,action)
    local tab=Button(parent,label,width,x,y,action,false,true)
    tab.tabX,tab.tabY,tab.isNavigationTab,tab.tabID=x,y,true,id
    tab.label:SetWordWrap(false);tab.label:SetJustifyH("CENTER")
    tab.accent:ClearAllPoints();tab.accent:SetPoint("TOPLEFT",1,-1);tab.accent:SetPoint("TOPRIGHT",-1,-1)
    tab.seam=tab:CreateTexture(nil,"OVERLAY");tab.seam:SetPoint("BOTTOMLEFT",1,-1);tab.seam:SetPoint("BOTTOMRIGHT",-1,-1)
    tab.seam:SetHeight(2);tab.seam:SetColorTexture(.025,.025,.03,1)
    PaintButton(tab);return tab
end
W.UIComponents.NavigationTab=MakeNavigationTab
local function BuildTabs()
    local C=W.UIComponents
    local banner=C.ModuleBanner(window,"blacklist","BLACKLIST")
    window.banner=banner
    banner.privacy=C.StoryText(banner,"Private to your account",218,-34,230,"meta")
    banner:AddTab("dashboard","Overview","Ability_Rogue_SliceDice",function() SelectTab("dashboard") end)
    banner:AddTab("personal","Personal","INV_Misc_Note_01",function() SelectTab("personal") end)
    banner:AddTab("guild","Guild","INV_Banner_03",function() SelectTab(sharedKind) end)
    banner:AddTab("leaderboard","Leaderboard","INV_Misc_Ribbon_01",function() SelectTab("leaderboard") end)
    banner:AddTab("bounties","Bounties","INV_Misc_Coin_01",function() SelectTab("bounties") end)
    historyTab=banner:AddTab("history","History","INV_Misc_Book_09",function() SelectTab("history") end)
    window.navigationTabs=banner.tabs
    window.tabBody=window:CreateTexture(nil,"BACKGROUND",nil,2)
    window.tabBody:SetPoint("TOPLEFT",banner,"BOTTOMLEFT")
    window.tabBody:SetPoint("BOTTOMRIGHT",-24,16)
    window.tabBody:SetColorTexture(.018,.018,.024,.88)
    W.TrackThemeWidget(window.tabBody,"panel",{color={.018,.018,.024,.88}})
    sharedSelector=Button(window,"Players",120,24,-C.bannerContentTop,function()
        Pick(sharedSelector,{{"player","Players"},{"guild","Guilds"}},activeTab,function(kind) SelectTab(kind) end)
    end)
    Dropdown(sharedSelector);window.sharedSelector=sharedSelector
    window.suggestions=Button(window,"Suggest blacklist",222,604,-C.bannerContentTop,function()
        if W.CanEdit() then W.OpenSuggestions() else W.ShowBlacklistSuggestion(nil,activeTab) end
    end)
    AttachTooltip(window.suggestions,"Guild blacklist suggestions","Submit a player or guild with a reason, or review suggestions if your guild rank can edit the blacklist.")
    AttachTooltip(sharedSelector,"Guild blacklist","Choose individual players or entire guilds on your guild's shared blacklist.")
end

local function CreateWindow()
    window = CreateFrame("Frame", "WendigoGamingWindow", UIParent, "BackdropTemplate")
    window:SetSize(850, 700)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) if not W.settings.windowLocked then self:StartMoving() end end)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    Backdrop(window, 0, 0, 0, 1)
    local artwork = window:CreateTexture(nil, "BACKGROUND", nil, 1)
    artwork:SetTexture("Interface\\AddOns\\Wendigo\\Media\\WindowBackground.tga")
     
     
    artwork:SetTexCoord(0, 1254 / 2048, 0, 1254 / 2048)
    artwork:SetSize(696, 696)
    artwork:SetPoint("CENTER")
    W.TrackWindowArtwork(window,artwork,0.22)
    listBackground = window:CreateTexture(nil, "ARTWORK", nil, -1)
    listBackground:SetColorTexture(0, 0, 0, PANEL_OPACITY)
    W.TrackThemeWidget(listBackground,"panel",{color={0,0,0,PANEL_OPACITY}})
    headerRule = Rule(window, "ARTWORK", 24, -314, 802, 1, T.iron)
    table.insert(UISpecialFrames, "WendigoGamingWindow")
    local close = Button(window, "x", 24, 814, -10, function() window:Hide() end)
    local title = Label(window, "WENDIGO GAMING | BLACKLIST", 24, -16, "GameFontNormalLarge")
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT",54,-16)
    local mark=ModuleMark(window,"blacklist",24,-16,22)
    window.shellChrome={close,title,mark}
    tooltip = CreateFrame("GameTooltip", "WendigoGamingTooltip", UIParent, "GameTooltipTemplate,BackdropTemplate")
    if tooltip.NineSlice then tooltip.NineSlice:Hide() end
    Backdrop(tooltip, 0.025, 0.025, 0.03, 0.98)
    tooltip:Hide()
    status = Label(window, "", 24, -50, "GameFontHighlightSmall")
    table.insert(window.shellChrome,status)
    status:SetJustifyH("LEFT")
    BuildTabs()
    local function SortBy(key)
        if activeTab ~= "leaderboard" then return end
        if (W.settings.leaderboardSort or "kills")==key then W.settings.leaderboardReverse=not W.settings.leaderboardReverse else W.settings.leaderboardReverse=false end
        W.settings.leaderboardSort, page = key, 1
        W.RefreshUI()
    end
    sortName = Button(window, "GUILD MEMBER", 228, 24, -172, function() SortBy("name") end)
    sortKills = Button(window, "BLACKLIST KILLS", 348, 260, -172, function() SortBy("kills") end)
    sortDeaths = Button(window, "DEATHS TO BLACKLIST", 210, 616, -172, function() SortBy("deaths") end)
    AttachTooltip(sortName,"Sort by guild member","List guild members alphabetically.")
    AttachTooltip(sortKills,"Sort by blacklist kills","Show the most kills against blacklisted opponents first.")
    AttachTooltip(sortDeaths,"Sort by deaths to blacklist","Show the most deaths caused by blacklisted opponents first.")
    for _, heading in ipairs({ sortName, sortKills, sortDeaths }) do
        heading.label:ClearAllPoints(); heading.label:SetPoint("LEFT", 6, 0)
        heading.label:SetJustifyH("LEFT")
    end
    local filterY=-W.UIComponents.bannerContentTop
    window.hideInactive=Toggle(window,"Hide inactive players","hideInactivePlayers",514,filterY)
    window.hideInactive:HookScript("OnClick",function() page=1;W.RefreshUI() end)
    AttachTooltip(window.hideInactive,"Hide inactive players","Hide members with zero kills and zero deaths here and on Overview.")
    searchBox = Input(window, 450, 24, filterY, 160)
    searchBox:SetScript("OnTextChanged", function() page, listOffset = 1, 0; W.RefreshUI() end)
    Search(searchBox,function() return activeTab=="leaderboard" and "Search guild members..." or "Search names or reasons..." end)
    editor=CreateFrame("Frame","WendigoGamingEditor",window)
    editor:SetSize(140,25);editor:SetPoint("TOPLEFT",452,filterY);editor:Hide()
    addButton=Button(editor,"Add player",140,0,0,function() OpenEntryEditor(nil,activeTab,true) end,true)
    AttachTooltip(addButton,"Add to guild blacklist","Enter a player or guild and share the reason with guild members.")
    columnName = Label(window, "PLAYER", 30, -296)
    columnReason = Label(window, "REASON", 266, -296)
    columnActor = Label(window, "GUILD K/D RATIO", 622, -296)
    listScroller = CreateFrame("Frame", "WendigoGamingBlacklistList", window)
    listScroller:SetSize(802, 261); listScroller:SetPoint("TOPLEFT", 24, -317)
    listScroller:EnableMouse(true); listScroller:EnableMouseWheel(true)
    window.listEmpty=Label(listScroller,"",20,-35,"GameFontHighlightSmall")
    window.listEmpty:SetWidth(730);window.listEmpty:SetJustifyH("LEFT")
    local function ScrollBlacklist(_, delta)
        if activeTab ~= "player" and activeTab ~= "guild" then return end
        tooltip:Hide()
        listScrollBar:SetValue(listOffset - delta * 3)
    end
    listScroller:SetScript("OnMouseWheel", ScrollBlacklist)
    listScrollBar = CreateFrame("Slider", "WendigoGamingBlacklistScrollBar", listScroller, "BackdropTemplate")
    listScrollBar:SetSize(14, 257); listScrollBar:SetPoint("TOPRIGHT", -2, -2)
    listScrollBar:SetOrientation("VERTICAL"); listScrollBar:SetValueStep(1); listScrollBar:SetObeyStepOnDrag(true)
    Backdrop(listScrollBar, 0.04, 0.04, 0.045, 1)
    local listThumb = listScrollBar:CreateTexture(nil, "OVERLAY")
    listThumb:SetSize(12, 28); W.ThemeColor(listThumb,"SetColorTexture","crimson")
    listScrollBar:SetThumbTexture(listThumb)
    if W.TrackThemeWidget then W.TrackThemeWidget(listScrollBar,"scroll",{thumb=listThumb,width=12,height=28}) end
    listScrollBar:SetMinMaxValues(0, 0); listScrollBar:SetValue(0)
    listScrollBar:SetScript("OnValueChanged", function(_, value)
        if listScrollBar.updating or (activeTab ~= "player" and activeTab ~= "guild") then return end
        tooltip:Hide()
        listOffset = math.floor(value + 0.5); W.RefreshUI()
    end)
    listScrollBar:EnableMouseWheel(true); listScrollBar:SetScript("OnMouseWheel", ScrollBlacklist)
    for i = 1, pageSize do
        local row = CreateFrame("Button", nil, listScroller)
        row:SetSize(802, rowHeight)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
        row:EnableMouseWheel(true); row:SetScript("OnMouseWheel", ScrollBlacklist)
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(0.68, 0.055, 0.10, 0.16)
        row:SetHighlightTexture(highlight)
        local background = row:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.045 or 0.015)
        local divider = row:CreateTexture(nil, "BACKGROUND")
        divider:SetPoint("BOTTOMLEFT")
        divider:SetPoint("BOTTOMRIGHT")
        divider:SetHeight(1)
        divider:SetColorTexture(0.14, 0.14, 0.15, 0.7)
        row.name = Label(row, "", 6, -6, "GameFontHighlightSmall")
        row.name:SetWidth(225)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.name:SetTextColor(unpack(T.bone))
        row.reason = Label(row, "", 242, -6, "GameFontHighlightSmall")
        row.reason:SetWidth(345)
        row.reason:SetJustifyH("LEFT")
        row.reason:SetWordWrap(false)
        row.reason:SetTextColor(unpack(T.bone))
        row.actor = Label(row, "", 598, -6, "GameFontHighlightSmall")
        row.actor:SetWidth(198)
        row.actor:SetJustifyH("LEFT")
        row.actor:SetWordWrap(false)
        row.actor:SetTextColor(unpack(T.bone))
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self,button)
            if (activeTab ~= "player" and activeTab ~= "guild") or not self.record then return end
            if button=="LeftButton" then
                tooltip:Hide();window.directory.target=self.record.name;W.RefreshUI()
            else OpenRowMenu(self.record.name, W.Kind(self.record)) end
        end)
        row:SetScript("OnEnter", function(self)
            tooltip:SetOwner(self, "ANCHOR_RIGHT")
            tooltip:SetText(W.DisplayName(self.record.name, activeTab), unpack(T.bone))
            if activeTab == "leaderboard" then
                tooltip:AddLine("Kills against blacklisted opponents: " .. self.record.kills, 1, 1, 1)
                tooltip:AddLine("Deaths caused by blacklisted opponents: " .. self.record.deaths, 1, 1, 1)
            else
                tooltip:AddLine(self.record.reason ~= "" and self.record.reason or "No reason recorded", 1, 1, 1, true)
                tooltip:AddLine("Guild K/D: " .. W.RatioText(self.record.name, W.Kind(self.record)), 1, 1, 1)
                tooltip:AddLine("Last edited by: " .. W.DisplayName(self.record.actor) .. " (" .. self.record.rank .. ")", 0.7, 0.7, 0.7, true)
                if self.record.updatedAt then tooltip:AddLine("Last edited date: "..DateText(self.record.updatedAt),.7,.7,.7,true) end
                if self.record.createdBy then tooltip:AddLine("Created by: "..W.DisplayName(self.record.createdBy),.7,.7,.7,true) end
                if self.record.createdAt then tooltip:AddLine("Created date: "..DateText(self.record.createdAt),.7,.7,.7,true) end
                if not self.record.createdAt and not self.record.createdBy then tooltip:AddLine("Original details unavailable",.7,.7,.7,true) end
            end
            W.StyleTooltipFonts(tooltip);tooltip:Show()
        end)
        row:SetScript("OnLeave", function() tooltip:Hide() end)
        rows[i] = row
    end
    window.pageLabel = Label(window, "", 145, -591, "GameFontHighlightSmall")
    previousButton = Button(window, "Previous", 100, 24, -656, function() page = math.max(1, page - 1); W.RefreshUI() end)
    nextButton = Button(window, "Next", 100, 726, -656, function() page = page + 1; W.RefreshUI() end)
    local versionLabel = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    W.TrackFont(versionLabel,"GameFontDisableSmall")
    versionLabel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -24, 14)
    versionLabel:SetJustifyH("RIGHT")
    versionLabel:SetTextColor(unpack(T.muted))
    versionLabel:SetText("v" .. W.version)
    table.insert(window.shellChrome,versionLabel)
    lastSyncLabel = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    W.TrackFont(lastSyncLabel,"GameFontDisableSmall")
    window.lastSyncLabel = lastSyncLabel
    table.insert(window.shellChrome,lastSyncLabel)
    lastSyncLabel:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 24, 14)
    lastSyncLabel:SetJustifyH("LEFT")
    lastSyncLabel:SetTextColor(unpack(T.muted))
    W.RefreshSyncLabel()
    listWidgets = { searchBox, columnName, columnReason, columnActor,
        listBackground, headerRule, window.pageLabel, previousButton, nextButton, listScroller }
    BuildEntryDirectory()
    BuildDashboard()
    BuildHistory()
    W.PersonalUI.Build(window,dashboardPanel)
    W.BountyUI.Build(window)
    window:SetScript("OnShow", function() W.RefreshUI(); W.ShowUpdatePopup() end)
    window:SetScript("OnHide", function()
        tooltip:Hide()
        if rowMenu then rowMenu:Hide() end
        if entryEditor then entryEditor:Hide() end
        if matchPopup then matchPopup:Hide() end
        W.PersonalUI.Hide()
        W.BountyUI.Hide()
        W.HideUpdatePopup()
        searchBox:ClearFocus()
        if historyPanel then historyPanel.search:ClearFocus() end
    end)
    window:Hide()
end

function W.SelectBlacklistTab(kind) SelectTab(kind) end

function W.HideBlacklistWindow()
    if window then window:Hide() end
end

function W.OpenBlacklistWindow(resume)
    if W.CombatUIBlocked() or not W.ModuleEnabled("blacklist") then return false end
    if W.HideOptions then W.HideOptions() end
    if W.HideWorkOrdersWindow then W.HideWorkOrdersWindow() end
    if not W.settings then return end
    W.RefreshRoster()
    W.RequestRoster()
    if not window then CreateWindow() end
    W.AttachModuleWindow("blacklist",window)
    if not resume or window.navigationGuild~=W.guildKey then SelectTab("dashboard") end
    window.navigationGuild=W.guildKey
    window:Show(); W.RefreshUI()
end

function W.OpenPersonalList()
    if W.OpenModule("blacklist") then SelectTab("personal") end
end
function W.ShowRecentAttackers()
    if not W.OpenModule("blacklist") then return end
    SelectTab("dashboard")
    W.PersonalUI.FocusRecent()
end
function W.ToggleWindow()
    if window and window:IsShown() then window:Hide() else W.OpenBlacklistWindow() end
end

function W.OpenBlacklistEntry(name, kind)
    if W.CombatUIBlocked() or not W.ModuleEnabled("blacklist") then return false end
    if W.HideOptions then W.HideOptions() end
    if W.HideWorkOrdersWindow then W.HideWorkOrdersWindow() end
    W.RefreshRoster()
    if not W.CanEdit() then
        W.Print("Only Warchief, Chieftain and High Overlord can edit blacklists.")
        return false
    end
    kind = kind or "player"
    if kind == "guild" then name = W.NormalizeGuild(name)
    elseif kind == "player" then name = W.Normalize(name)
    else return false end
    if not name then return false end
    if not window then CreateWindow() end
    W.AttachModuleWindow("blacklist",window)
    SelectTab(kind)
    window:Show();W.RefreshUI()
    OpenEntryEditor(name,kind,true)
    return true
end

local function PublicString(value)
    return W.IsPublic(value) and type(value) == "string" and value ~= ""
end

local function MenuName(context)
    local name, surname = context.name, context.surname
    if not PublicString(name) then return end
    if PublicString(surname) and not name:find("[-%s]") then name = name .. "-" .. surname end
    return W.Normalize(name)
end

local function MenuAction(context, kind)
     
    W.RefreshRoster()
    if not W.CanEdit() then W.Print("Your guild rank cannot edit blacklists."); return end
    if not W.IsPublic(context) or type(context) ~= "table" then return end
    local expected, unit = MenuName(context), context.unit
    local current
    if PublicString(unit) then
        local player = UnitIsPlayer(unit)
        if W.IsPublic(player) and player then current = W.UnitName(unit) end
    end
    if kind == "player" then
        local name = expected or current
        if name then W.OpenBlacklistEntry(name, "player")
        else W.Print("This player's name is unavailable. Try again when their identity is readable.") end
    else
         
        if not current or (expected and expected ~= current) then
            W.Print("This player's guild is unavailable. Open their unit-frame menu again while they are nearby.")
            return
        end
        local guild = W.UnitGuild(unit)
        if guild then W.OpenBlacklistEntry(guild, "guild")
        else W.Print("This player has no readable guild information.") end
    end
end

local playerMenusRegistered = false
function W.RegisterPlayerMenus()
    if playerMenusRegistered then return true end
    if not Menu or type(Menu.ModifyMenu) ~= "function" then return false end
    local function AddActions(_, root, context)
        if not W.CanEdit() then return end
        root:CreateDivider()
        root:CreateTitle("Wendigo Gaming")
        root:CreateButton("Blacklist player...", function() MenuAction(context, "player") end)
        root:CreateButton("Blacklist guild...", function() MenuAction(context, "guild") end)
    end
    for _, tag in ipairs({ "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_RAID" }) do
        Menu.ModifyMenu(tag, AddActions)
    end
     
    for _, tag in ipairs({ "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS" }) do
        Menu.ModifyMenu(tag, function(owner, root, context)
            if not W.CanEdit() or not W.IsPublic(context) or type(context) ~= "table" then return end
            local unit = context.unit
            if not PublicString(unit) then return end
            local player = UnitIsPlayer(unit)
            if not W.IsPublic(player) or not player then return end
            AddActions(owner, root, context)
        end)
    end
    playerMenusRegistered = true
    return true
end

if not W.RegisterPlayerMenus() then
    local menuLoader = CreateFrame("Frame")
    menuLoader:RegisterEvent("ADDON_LOADED")
    menuLoader:RegisterEvent("PLAYER_LOGIN")
    menuLoader:SetScript("OnEvent", function(self)
        if W.RegisterPlayerMenus() then self:UnregisterAllEvents() end
    end)
end

SLASH_WENDIGOGAMING1 = "/wg"
SLASH_WENDIGOGAMING2 = "/wendigo"
SlashCmdList.WENDIGOGAMING = function(message)
    local command, rest = W.Trim(message):match("^(%S*)%s*(.-)$")
    command = string.lower(command or "")
    if command == "" then W.ToggleMainWindow()
    elseif command == "dashboard" or command == "home" then W.OpenModule("dashboard")
    elseif command == "blacklist" then W.OpenModule("blacklist")
    elseif command == "raid" or command == "loot" then
        if string.lower(rest)=="test" then local ok,message=W.BeginLootSimulation();if not ok then W.Print(message) end
        elseif string.lower(rest)=="test stop" then W.EndLootSimulation()
        else W.OpenModule("loot") end
    elseif command == "bounties" or command == "bounty" then W.OpenBounties()
    elseif command == "suggestions" then W.OpenSuggestions()
    elseif command == "setup" then W.OpenOnboarding(true)
    elseif command == "orders" or command == "workorders" then W.OpenModule("work_orders")
    elseif command == "pvp" then W.OpenModule("pvp")
    elseif command == "options" or command == "config" then W.OpenOptions()
    elseif command == "sync" then
        local _,message=W.SyncAll()
        W.Print(message)



    elseif command == "combat" then W.PrintCombatStatus()
    elseif command == "correct" then W.HandleStatCorrection(rest)
    elseif command == "status" then
        W.RefreshRoster()
        W.RequestRoster()
        W.Print("v" .. W.version .. " | Character: " .. (W.player or "unavailable") .. " | Guild: " .. (W.guildKey or "unavailable") .. " | Rank: " .. (W.GuildRank() or "not loaded") .. " | Editing: " .. (W.CanEdit() and "allowed on Player/Guild tabs" or "unavailable"))
    elseif command == "add" then
        local name, reason = rest:match("^(%S+)%s*(.-)$")
        W.Edit(name, reason, false)
    elseif command == "remove" then W.Edit(rest, "", true)
    elseif command == "target" then
        local player = UnitIsPlayer("target")
        if W.IsPublic(player) and player then W.Edit(W.UnitName("target"), rest, false)
        else W.Print("Target a player first.") end
    else
        local help = "/wg opens Wendigo Gaming. Commands: home, blacklist, suggestions, bounties, orders, raid, loot, pvp, options, setup, sync, combat."



        if W.CanCorrectStats() then help = help .. " Stat corrections: /wg correct First Last kills|deaths NEW_TOTAL [all|week|month], correct list, correct undo ID." end
        if W.CanEdit() then help = help .. " Player editing: add First-Last reason, remove First-Last, target reason. Use the Guild tab for guild editing." end
        W.Print(help)
    end
end
