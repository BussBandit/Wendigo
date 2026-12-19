local _,W=...
local T=W.Theme
local widgets=setmetatable({},{__mode="k"})
local WHITE="Interface\\Buttons\\WHITE8X8"
local BUTTON="Interface\\Buttons\\UI-Panel-Button-"
local TAB="Interface\\PaperDollInfoFrame\\UI-Character-"
local CLOSE="Interface\\Buttons\\UI-Panel-MinimizeButton-"
local PARCHMENT="Interface\\AddOns\\Wendigo\\Media\\ParchmentPaper-v1.tga"
local dialog={edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",
    tile=false,edgeSize=32,insets={left=11,right=11,top=11,bottom=11}}
local inset={edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    tile=false,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}
local tooltip={bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,
    insets={left=3,right=3,top=3,bottom=3}}
local original={}
for _,role in ipairs({"bone","muted","iron","surface"}) do original[role]={unpack(T[role])} end
local paper={bone={.20,.13,.065},muted={.39,.28,.16},iron={.48,.31,.14},surface={.91,.82,.62},heading={.18,.08,.025}}

function W.IsBlizzlikeTheme() return (W.settings or W.optionDefaults).globalTheme=="blizzlike" end
local function PaperButton(frame)
    return frame.isThemeDropdown==true or frame.isNavigationTab==true or frame.isOptionsTab==true or frame.isThemeMenuItem==true
end
function W.IsParchmentText(region)
    if not W.IsBlizzlikeTheme() then return false end
    local parent=region
    for _=1,30 do
        if not parent or type(parent.GetParent)~="function" then break end
        if parent.ignoreThemeText==true or parent.ignoreGlobalTheme==true or type(parent.IsObjectType)=="function" and parent:IsObjectType("GameTooltip") then return false end
        if parent.themeButton==true then return PaperButton(parent) end
        parent=parent:GetParent()
    end
    return true
end
function W.ClearBlizzardBackdrop(frame)
    if type(frame.parchmentBackground)=="table" or type(frame.parchmentBackground)=="userdata" then frame.parchmentBackground:Hide() end
end
local function PaperBackground(frame,padding,r,g,b)
    local texture=frame.parchmentBackground
    if type(texture)~="table" and type(texture)~="userdata" then texture=frame:CreateTexture(nil,"BACKGROUND",nil,-8);frame.parchmentBackground=texture end
    texture:ClearAllPoints();texture:SetPoint("TOPLEFT",frame,"TOPLEFT",padding,-padding);texture:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-padding,padding)
    local loaded=texture:SetTexture(PARCHMENT,"CLAMP","CLAMP","LINEAR")
    if loaded==false then texture:SetColorTexture(.95,.85,.64,1) end
    texture:SetTexCoord(0,1,0,1);texture:SetVertexColor(r or 1,g or 1,b or 1,1);texture:Show()
end
function W.ApplyBlizzardPalette()
    for role,color in pairs(original) do
        local target=W.IsBlizzlikeTheme() and paper[role] or color
        for i=1,3 do T[role][i]=target[i] end
    end
end
function W.ThemeTextColor(region,role)
    if not W.IsBlizzlikeTheme() then return T[role=="heading" and "bone" or role] end
    local parent=region
    for _=1,30 do
        if not parent or type(parent.GetParent)~="function" then break end
        if type(parent.IsObjectType)=="function" and parent:IsObjectType("GameTooltip") then return role=="muted" and original.muted or {1,.82,0} end
        if parent.ignoreThemeText==true or parent.ignoreGlobalTheme==true then return original[role=="heading" and "bone" or role] end
        if parent.themeButton==true and not PaperButton(parent) then return role=="muted" and {.85,.74,.55} or {1,.82,0} end
        parent=parent:GetParent()
    end
    return paper[role] or paper.bone
end
function W.ReadableClassColor(color)
    local factor=W.IsBlizzlikeTheme() and .35 or 1
    return (color and color.r or .72)*factor,(color and color.g or .72)*factor,(color and color.b or .75)*factor
end

function W.StyleBlizzardBackdrop(frame,record)
    if not W.IsBlizzlikeTheme() then return false end
    if frame:IsObjectType("GameTooltip") then
        frame:SetBackdrop(tooltip);frame:SetBackdropColor(.04,.035,.025,.99);frame:SetBackdropBorderColor(.65,.45,.22,1);return true
    end
    local isWindow=frame.isThemeWindow==true or frame:GetParent()==UIParent and frame:IsObjectType("Frame") and not frame:IsObjectType("GameTooltip") and frame:GetFrameStrata()~="TOOLTIP"
    frame:SetBackdrop(isWindow and dialog or inset)
    if isWindow then PaperBackground(frame,8);frame:SetBackdropBorderColor(1,.82,.52,1)
    else
        local faded=record.alpha<.6
        PaperBackground(frame,4,faded and .95 or 1,faded and .91 or .98,faded and .83 or .94)
        frame:SetBackdropBorderColor(.57,.38,.18,1)
    end
    return true
end

local function Pieces(parent,layer)
    local pieces={}
    for i=1,3 do pieces[i]=parent:CreateTexture(nil,layer) end
    return pieces
end
local function ShowPieces(pieces,show)
    for _,texture in ipairs(pieces) do texture:SetShown(show) end
end
local function Slice(button,pieces,path,isTab)
    local cap=math.min(isTab and 18 or 12,button:GetWidth()/4)
    local cuts=isTab and {0,.15625,.84375,1,1} or {0,.09375,.53125,.625,.6875}
    for i,texture in ipairs(pieces) do
        texture:ClearAllPoints();texture:SetTexture(path);texture:SetTexCoord(cuts[i],cuts[i+1],0,cuts[5]);texture:SetVertexColor(1,1,1,1)
    end
    pieces[1]:SetPoint("TOPLEFT");pieces[1]:SetPoint("BOTTOMLEFT");pieces[1]:SetWidth(cap)
    pieces[3]:SetPoint("TOPRIGHT");pieces[3]:SetPoint("BOTTOMRIGHT");pieces[3]:SetWidth(cap)
    pieces[2]:SetPoint("TOPLEFT",pieces[1],"TOPRIGHT");pieces[2]:SetPoint("BOTTOMRIGHT",pieces[3],"BOTTOMLEFT")
end

function W.PaintBlizzardButton(button)
    W.ClearBlizzardBackdrop(button)
    local active=W.IsBlizzlikeTheme();local skin=button.blizzardSkin
    if type(skin)~="table" then
        if not active then return false end
        skin={face=Pieces(button,"BACKGROUND"),light=Pieces(button,"ARTWORK"),active=false}
        skin.close=button:CreateTexture(nil,"BACKGROUND");skin.close:SetAllPoints()
        skin.closeLight=button:CreateTexture(nil,"ARTWORK");skin.closeLight:SetAllPoints();skin.closeLight:SetBlendMode("ADD")
        for _,texture in ipairs(skin.light) do texture:SetBlendMode("ADD") end
        button.blizzardSkin=skin
    end
    if not active then
        ShowPieces(skin.face,false);ShowPieces(skin.light,false);skin.close:Hide();skin.closeLight:Hide();button.label:Show()
        if skin.active then button:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});skin.active=false end
        if type(button.dropdownArrow)=="table" or type(button.dropdownArrow)=="userdata" then button.dropdownArrow:SetTexCoord(.2,.8,.2,.8) end
        return false
    end
    skin.active=true
    local selected=button.selected==true;local enabled=button:IsEnabled();local hover=button.hover==true and enabled
    local tab=button.isNavigationTab==true or button.isOptionsTab==true
    local paperButton=PaperButton(button)
    if button.isNavigationTab==true then
        local y=button.tabY or -82;button:ClearAllPoints();button:SetPoint("TOPLEFT",button.tabX,selected and y+6 or y)
        button:SetHeight(selected and 35 or 29)
    end
    button:SetBackdrop(nil);button.accent:Hide()
    if type(button.seam)=="table" or type(button.seam)=="userdata" then button.seam:Hide() end
    local text=button:GetText();local close=(text=="X" or text=="x") and button:GetWidth()<=32
    ShowPieces(skin.face,not close and not paperButton);ShowPieces(skin.light,false)
    skin.close:SetShown(close);skin.closeLight:SetShown(close and hover)
    button.label:SetShown(not close)
    if close then
        skin.close:SetTexture(CLOSE..(button.themePressed==true and "Down" or "Up"));skin.closeLight:SetTexture(CLOSE.."Highlight")
    elseif paperButton then
        button:SetBackdrop(inset)
        PaperBackground(button,3,selected and 1 or hover and 1 or .94,selected and .99 or hover and .98 or .92,selected and .94 or hover and .91 or .82)
        button:SetBackdropBorderColor(selected and .75 or .57,selected and .43 or .38,.16,1)
        if button.isThemeDropdown==true then button.dropdownArrow:SetTexCoord(0,1,0,1) end
        W.TrackFont(button.label)
    else
        local path=tab and TAB..(selected and "ActiveTab" or "InActiveTab")
            or BUTTON..((selected or button.themePressed==true and enabled) and "Down" or not enabled and "Disabled" or "Up")
        Slice(button,skin.face,path,tab)
        if tab then for _,piece in ipairs(skin.face) do piece:SetVertexColor(1,selected and .93 or .82,selected and .72 or .56,1) end end
        Slice(button,skin.light,tab and TAB.."Tab-Highlight" or BUTTON.."Highlight",tab)
        ShowPieces(skin.light,hover)
    end
    if paperButton then button.label:SetTextColor(unpack((enabled or selected) and paper.bone or paper.muted))
    elseif selected or hover then button.label:SetTextColor(1,1,1,1)
    elseif not enabled then button.label:SetTextColor(.5,.5,.5,1)
    else button.label:SetTextColor(1,.82,0,1) end
    return true
end

local function PaintWidget(widget,record)
    local data=record.data;local active=W.IsBlizzlikeTheme()
    if record.kind=="heading" then
        widget:SetTextColor(unpack(W.ThemeTextColor(widget,"heading")))
    elseif record.kind=="section" then
        if active then widget:SetColorTexture(.52,.31,.10,.10)
        else widget:SetColorTexture(.025,.025,.032,.93) end
    elseif record.kind=="panel" then
        if active then
            local loaded=widget:SetTexture(PARCHMENT,"CLAMP","CLAMP","LINEAR");if loaded==false then widget:SetColorTexture(.95,.85,.64,1) end
            widget:SetTexCoord(0,1,0,1);widget:SetVertexColor(1,.98,.94,1)
        else widget:SetTexture(WHITE);widget:SetVertexColor(1,1,1,1);widget:SetColorTexture(unpack(data.color)) end
    elseif record.kind=="surface" then
        if active then widget:SetColorTexture(.60,.38,.13,.05)
        else widget:SetColorTexture(unpack(data.color)) end
    elseif record.kind=="row" then
        if active then widget:SetColorTexture(.45,.26,.075,data.index%2==0 and .09 or .025)
        else local shade=data.index%2==0 and .065 or .035;widget:SetColorTexture(shade,shade,shade+.01,1) end
    elseif record.kind=="icon" then
        widget:SetVertexColor(unpack(active and data.button and PaperButton(data.button) and paper.bone or active and {1,.82,0} or T.bone))
    elseif record.kind=="glyph" then
        widget:SetColorTexture(unpack(active and data.button and PaperButton(data.button) and paper.bone or active and {1,.82,0} or T.bone))
    elseif record.kind=="artwork" then
        widget:SetShown(not active)
    elseif record.kind=="check" then
        if not data.normal then data.normal=widget:CreateTexture(nil,"BACKGROUND");data.normal:SetAllPoints();data.normal:SetTexture("Interface\\Buttons\\UI-CheckBox-Up") end
        data.normal:SetShown(active);data.normal:SetVertexColor(1,active and .9 or 1,active and .72 or 1,1)
        if active then
            widget:SetBackdrop(nil);data.checked:ClearAllPoints();data.checked:SetAllPoints()
            data.checked:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");data.checked:SetVertexColor(1,1,1,1)
        else
            data.checked:ClearAllPoints();data.checked:SetPoint("TOPLEFT",4,-4);data.checked:SetPoint("BOTTOMRIGHT",-4,4)
            data.checked:SetColorTexture(unpack(T.crimson))
        end
    elseif record.kind=="slider" or record.kind=="scroll" then
        if active then
            data.thumb:SetTexture(record.kind=="slider" and "Interface\\Buttons\\UI-SliderBar-Button-Horizontal" or "Interface\\Buttons\\UI-ScrollBar-Knob")
            data.thumb:SetVertexColor(1,.9,.68,1);data.thumb:SetSize(record.kind=="slider" and 28 or data.width,record.kind=="slider" and 24 or data.height)
        else
            data.thumb:SetTexture(WHITE);data.thumb:SetVertexColor(unpack(T.crimson));data.thumb:SetSize(data.width,data.height)
        end
        if data.track then
            if active then data.track:SetTexture("Interface\\Buttons\\UI-SliderBar-Background");data.track:SetVertexColor(1,1,1,1);data.track:SetHeight(math.max(12,data.trackHeight))
            else data.track:SetColorTexture(unpack(data.trackColor));data.track:SetHeight(data.trackHeight) end
        end
    end
end
function W.TrackThemeWidget(widget,kind,data)
    local record={kind=kind,data=data or {}};widgets[widget]=record;PaintWidget(widget,record)
end
function W.ApplyBlizzardThemeWidgets()
    for widget,record in pairs(widgets) do PaintWidget(widget,record) end
end
