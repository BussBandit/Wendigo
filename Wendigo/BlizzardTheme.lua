local _,W=...
local T=W.Theme
local widgets=setmetatable({},{__mode="k"})
local WHITE="Interface\\Buttons\\WHITE8X8"
local ARROW="Interface\\AddOns\\Wendigo\\Media\\SortArrow.tga"
local CLOSE="Interface\\Buttons\\UI-Panel-MinimizeButton-"
local PARCHMENT="Interface\\AddOns\\Wendigo\\Media\\ParchmentPaper-v1.tga"
local JOURNAL="Interface\\AddOns\\Wendigo\\Media\\Journal-v1.tga"
local SKULL="Interface\\AddOns\\Wendigo\\Media\\JournalSkull-v1.tga"
local SCENE="Interface\\AddOns\\Wendigo\\Media\\JournalScene-v1.tga"
local dialog={edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",
    tile=false,edgeSize=32,insets={left=11,right=11,top=11,bottom=11}}
local inset={edgeFile=WHITE,edgeSize=1}
local tooltip={bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,
    insets={left=3,right=3,top=3,bottom=3}}
local original={}
for _,role in ipairs({"bone","muted","iron","surface"}) do original[role]={unpack(T[role])} end
local paper={bone={.18,.105,.045},muted={.35,.225,.12},iron={.45,.285,.13},surface={.91,.82,.62},heading={.27,.095,.035},crimson={.48,.105,.045}}
local gold={1,.82,.42}
local ivory={1,.91,.70}
local vellum={.90,.85,.75}
local function DarkControl(button)
    return button.isRosterDropdown==true or button.isModuleTab==true and button.selected~=true
end

function W.IsBlizzlikeTheme() return (W.settings or W.optionDefaults).globalTheme=="blizzlike" end
local function PaperButton(frame)
     
     
    return frame.isModuleTab==true or frame.isThemeDropdown==true or frame.sortHeader==true
        or frame.isJournalSubcategory==true or frame.isThemeMenuItem==true
end
function W.IsParchmentText(region)
    if not W.IsBlizzlikeTheme() then return false end
    local parent=region
    for _=1,30 do
        if not parent or type(parent.GetParent)~="function" then break end
        if parent.ignoreThemeText==true or parent.ignoreGlobalTheme==true or type(parent.IsObjectType)=="function" and parent:IsObjectType("GameTooltip") then return false end
        if parent.themeButton==true then return PaperButton(parent) and not DarkControl(parent) end
        parent=parent:GetParent()
    end
    return true
end
function W.ClearBlizzardBackdrop(frame)
    if type(frame.paperTone)=="table" or type(frame.paperTone)=="userdata" then frame.paperTone:Hide() end
    if type(frame.journalRule)=="table" or type(frame.journalRule)=="userdata" then frame.journalRule:Hide() end
    if type(frame.parchmentBackground)=="table" or type(frame.parchmentBackground)=="userdata" then frame.parchmentBackground:Hide() end
    if type(frame.journalEdges)=="table" then
        for _,edge in ipairs(frame.journalEdges) do edge:Hide() end
    end
end
local function Background(frame,padding,bottomInset)
    local texture=frame.parchmentBackground
    if type(texture)~="table" and type(texture)~="userdata" then texture=frame:CreateTexture(nil,"BACKGROUND",nil,-8);frame.parchmentBackground=texture end
    texture:ClearAllPoints();texture:SetPoint("TOPLEFT",frame,"TOPLEFT",padding,-padding)
    texture:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-padding,bottomInset or padding)
    texture:Show()
    return texture
end

 
 
local function FitPaper(frame)
    if not frame.paperTone:IsShown() then return end
    local width,height=frame:GetWidth(),frame:GetHeight()
    if type(width)~="number" or type(height)~="number" then return end
    local pad=frame.paperPadding
    width,height=math.max(1,width-2*pad),math.max(1,height-2*pad)
    local x,y=0,0
    if frame.isModuleTab==true then x,y=frame.tabX-8,-frame.tabY-14 end
    local scale=math.max(896,x+width,y+height)
    frame.parchmentBackground:SetTexCoord(x/scale,(x+width)/scale,y/scale,(y+height)/scale)
end
local function PaperSheet(frame,padding)
    local texture=Background(frame,padding)
    if texture:SetTexture(PARCHMENT,"CLAMP","CLAMP","LINEAR")==false then texture:SetColorTexture(.95,.85,.68,1) end
    texture:SetVertexColor(1,1,1,1)
    if type(frame.paperTone)~="table" and type(frame.paperTone)~="userdata" then
        frame.paperTone=frame:CreateTexture(nil,"BACKGROUND",nil,-7)
        frame.paperTone:SetAllPoints(texture)
        frame.paperTone:SetColorTexture(vellum[1],vellum[2],vellum[3],.50)
        if frame.isModuleTab~=true then frame:HookScript("OnSizeChanged",FitPaper) end
    end
    frame.paperPadding=padding
    frame.paperTone:Show();FitPaper(frame)
end

 
local function Wash(frame,padding,r,g,b,alpha,bottomInset)
    local texture=Background(frame,padding,bottomInset)
    texture:SetTexture(WHITE);texture:SetVertexColor(r,g,b,alpha)
end

local function Fade(texture,direction,r,g,b,from,to)
    if texture.SetGradient and CreateColor then
        texture:SetTexture(WHITE)
        texture:SetGradient(direction,CreateColor(r,g,b,from),CreateColor(r,g,b,to))
    else texture:SetColorTexture(r,g,b,(from+to)/2) end
end

local function ScrollEdges(scroll,data,active)
    if not data.top then
        local function Edge(anchor)
            local edge=CreateFrame("Frame",nil,scroll:GetParent())
            edge:SetFrameLevel(scroll:GetFrameLevel()+12);edge:EnableMouse(false)
            edge:SetPoint(anchor.."LEFT",scroll,anchor.."LEFT",14,0)
            edge:SetPoint(anchor.."RIGHT",scroll,anchor.."RIGHT",-10,0);edge:SetHeight(12)
            edge.shadow=edge:CreateTexture(nil,"BACKGROUND");edge.shadow:SetAllPoints()
            edge.rule=edge:CreateTexture(nil,"BORDER")
            edge.rule:SetPoint(anchor.."LEFT");edge.rule:SetPoint(anchor.."RIGHT");edge.rule:SetHeight(1)
            edge.cue=edge:CreateTexture(nil,"ARTWORK")
            edge.cue:SetTexture(ARROW,"CLAMP","CLAMP","LINEAR")
            edge.cue:SetSize(12,8);edge.cue:SetPoint("CENTER")
            if anchor=="TOP" then edge.cue:SetTexCoord(0,1,1,0) end
            return edge
        end
        data.top=Edge("TOP");data.bottom=Edge("BOTTOM")
        scroll.scrollEdges=data
        function data.Refresh()
            local pos=scroll:GetVerticalScroll()
            data.top:SetShown(scroll:IsShown() and pos>.5)
            data.bottom:SetShown(scroll:IsShown() and scroll:GetVerticalScrollRange()-pos>.5)
        end
        scroll:HookScript("OnVerticalScroll",data.Refresh);scroll:HookScript("OnScrollRangeChanged",data.Refresh)
        scroll:HookScript("OnShow",data.Refresh);scroll:HookScript("OnHide",data.Refresh)
    end
    local r,g,b,a=.015,.015,.023,.8
    if active then r,g,b,a=.38,.19,.045,.32 end
    Fade(data.top.shadow,"VERTICAL",r,g,b,0,a)
    Fade(data.bottom.shadow,"VERTICAL",r,g,b,a,0)
    for _,edge in ipairs({data.top,data.bottom}) do
        if active then edge.cue:SetVertexColor(.36,.15,.045,.9)
        else edge.cue:SetVertexColor(.92,.85,.72,.9) end
        if active then edge.rule:SetColorTexture(.45,.285,.13,.8)
        else edge.rule:SetColorTexture(.38,.38,.42,.7) end
    end
    data.Refresh()
end

 
local function Sprite(t,x,y,w,h,flipX,flipY)
    local ok=t:SetTexture(JOURNAL,"CLAMP","CLAMP","LINEAR")
    if ok==false then t:SetColorTexture(0,0,0,0);return false end
    local l,r=(x+.5)/1024,(x+w-.5)/1024
    local top,bottom=(y+.5)/256,(y+h-.5)/256
    t:SetTexCoord(flipX and r or l,flipX and l or r,flipY and bottom or top,flipY and top or bottom)
    return true
end
local function WindowEdges(frame)
    if type(frame.journalEdges)~="table" then
        frame.journalEdges={}
        for _,side in ipairs({"LEFT","RIGHT","TOP","BOTTOM"}) do
            local edge=frame:CreateTexture(nil,"BACKGROUND",nil,-6)
            local vertical=side=="TOP" or side=="BOTTOM"
            local x=side=="LEFT" and 8 or -8
            local y=side=="TOP" and -8 or 8
            if vertical then
                edge:SetPoint(side.."LEFT",8,y);edge:SetPoint(side.."RIGHT",-8,y);edge:SetHeight(20)
            else
                edge:SetPoint("TOP"..side,x,-8);edge:SetPoint("BOTTOM"..side,x,8);edge:SetWidth(30)
            end
            local start=side=="LEFT" or side=="BOTTOM"
            Fade(edge,vertical and "VERTICAL" or "HORIZONTAL",.34,.17,.055,start and .26 or 0,start and 0 or .26)
            frame.journalEdges[#frame.journalEdges+1]=edge
        end
    end
    for _,edge in ipairs(frame.journalEdges) do edge:Show() end
end

local function JournalTexture(texture,path)
    if texture:SetTexture(path,"CLAMP","CLAMP","LINEAR")==false then texture:SetColorTexture(0,0,0,0) end
end
local function JournalMark(frame,path,size,point,x,y)
    local page=path==SCENE
    local mark=frame:CreateTexture(nil,"BACKGROUND",nil,page and -4 or -6)
    JournalTexture(mark,path)
    if page then mark:SetVertexColor(1,1,1,1) else mark:SetVertexColor(.90,.79,.65,1) end
    mark:SetSize(size,size);mark:SetPoint(point,frame,point,x,y)
    frame.isJournalPage=page
    frame.journalMark=mark
    return mark
end
function W.UpdateJournalMark(frame,opacity)
    local mark=frame.journalMark
    if type(mark)=="table" or type(mark)=="userdata" then
        local strength=(W.settings or W.optionDefaults).windowArtworkOpacity*(opacity or 1)
        local page=frame.isJournalPage==true
        if page then strength=strength*.216 end
        mark:SetAlpha((page and .32 or .24)*strength)
        if page and frame.journalScorch then frame.journalScorch:SetAlpha(.18*strength) end
        if page and frame.journalScorchEdge then frame.journalScorchEdge:SetAlpha(.09*strength) end
    end
end

 
local function JournalBinding(window)
    local pieces={}
    local function Layer(level)
        local t=window:CreateTexture(nil,"BACKGROUND",nil,level)
        pieces[#pieces+1]=t
        return t
    end
    local function Band(y,height,level)
        local t=Layer(level)
        t:SetPoint("TOPLEFT",8,-y);t:SetPoint("TOPRIGHT",-8,-y);t:SetHeight(height)
        return t
    end
    local function Tint(target,path,level,r,g,b,spread)
        if not window.CreateMaskTexture or not target.AddMaskTexture then return false end
        local mask=window:CreateMaskTexture()
        if mask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")==false then return false end
        local tint=Layer(level)
        if spread then
            tint:SetPoint("TOPLEFT",target,"TOPLEFT",-spread,spread)
            tint:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",spread,-spread)
        else
            tint:SetAllPoints(target)
        end
        mask:SetAllPoints(tint)
        tint:SetColorTexture(r,g,b,1)
        tint:AddMaskTexture(mask)
        return tint
    end
    local mark=JournalMark(window,SCENE,632,"CENTER",0,-31)
    pieces[#pieces+1]=mark
     
    window.journalScorchEdge=Tint(mark,SCENE,-6,.72,.245,.022,3)
    window.journalScorch=Tint(mark,SCENE,-5,.64,.145,.014)
    W.UpdateJournalMark(window)
    local leather=Band(8,86,-5)
    if not Sprite(leather,4,4,866,86) then leather:SetColorTexture(.19,.085,.045,1) end
    local seal=Layer(-4)
    seal:SetPoint("TOPLEFT",22,-12);seal:SetSize(38,38);Sprite(seal,904,4,88,88)
    local emblem=Layer(-3)
    emblem:SetPoint("CENTER",seal,"CENTER");emblem:SetSize(25,25)
    JournalTexture(emblem,SKULL)
    local gilt=Tint(emblem,SKULL,-2,unpack(gold))
    if gilt then gilt:SetAlpha(.62) end
    window.journalEmblem=emblem
    local ornament=Layer(-4)
    ornament:SetPoint("BOTTOM",0,15);ornament:SetSize(160,14);Sprite(ornament,4,172,400,36)
    Fade(Band(746,24,-5),"VERTICAL",.37,.16,.04,.09,.025)
    Fade(Band(94,17,-5),"VERTICAL",.31,.13,.035,0,.19)
    return pieces
end
function W.ApplyBlizzardPalette()
    for role,color in pairs(original) do
        local target=W.IsBlizzlikeTheme() and paper[role] or color
        for i=1,3 do T[role][i]=target[i] end
    end
end
function W.ThemeTextColor(region,role)
    if not W.IsBlizzlikeTheme() then return T[role=="heading" and "bone" or role] end
    if region.journalTitle==true or region.popupTitle==true then return gold end
    if region.journalMeta==true then return ivory end
    local parent=region
    for _=1,30 do
        if not parent or type(parent.GetParent)~="function" then break end
        if type(parent.IsObjectType)=="function" and parent:IsObjectType("GameTooltip") then return role=="muted" and original.muted or {1,.82,0} end
        if parent.ignoreThemeText==true or parent.ignoreGlobalTheme==true then return original[role=="heading" and "bone" or role] end
        if parent.themeButton==true and (not PaperButton(parent) or DarkControl(parent)) then return role=="muted" and {.85,.74,.55} or gold end
        parent=parent:GetParent()
    end
    return paper[role] or paper.bone
end
function W.StyleBlizzardBackdrop(frame,record)
    if not W.IsBlizzlikeTheme() then return false end
    if frame:IsObjectType("GameTooltip") then
        frame:SetBackdrop(tooltip);frame:SetBackdropColor(.04,.035,.025,.99);frame:SetBackdropBorderColor(.65,.45,.22,1);return true
    end
    if frame.flatSurface==true or frame.popupSurface==true or frame.themeButton==true or frame:IsObjectType("CheckButton") then
        frame:SetBackdrop(nil);return true
    end
    local separate=frame.isThemeWindow==true or frame:GetParent()==UIParent and frame:IsObjectType("Frame")
    local isWindow=separate and frame:GetFrameStrata()~="TOOLTIP"
    frame:SetBackdrop(isWindow and dialog or inset)
    if isWindow then PaperSheet(frame,8);WindowEdges(frame);frame:SetBackdropBorderColor(.92,.72,.44,1)
    elseif separate then
        PaperSheet(frame,1);frame:SetBackdropBorderColor(unpack(paper.iron))
    elseif frame.journalTableHeader==true then
        frame:SetBackdrop(nil)
        Wash(frame,0,.46,.24,.06,.16)
        if type(frame.journalRule)~="table" and type(frame.journalRule)~="userdata" then
            frame.journalRule=frame:CreateTexture(nil,"BORDER")
            frame.journalRule:SetPoint("BOTTOMLEFT");frame.journalRule:SetPoint("BOTTOMRIGHT")
            frame.journalRule:SetHeight(1);frame.journalRule:SetColorTexture(.41,.22,.08,.68)
        end
        frame.journalRule:Show()
    elseif frame:IsObjectType("EditBox") then
        Wash(frame,1,1,.96,.83,.32)
        frame:SetBackdropBorderColor(unpack(frame:HasFocus() and paper.crimson or paper.iron))
    elseif frame:IsObjectType("Slider") then
        frame:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
        if frame.isRosterScroll==true then
            frame:SetBackdropColor(.91,.62,.27,.13);frame:SetBackdropBorderColor(.75,.49,.22,.53)
        else
            frame:SetBackdropColor(.25,.13,.05,.33);frame:SetBackdropBorderColor(.33,.17,.065,.45)
        end
    else
        Wash(frame,1,1,.96,.84,record.alpha<.6 and .045 or .14)
        frame:SetBackdropBorderColor(.52,.33,.14,.83)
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

 
 
local function PopupBinding(frame,height)
    local pieces=Pieces(frame,"BACKGROUND")
    local left,centre,right=unpack(pieces)
    centre:SetPoint("TOP",0,-8);centre:SetSize(math.floor(height*64/55+.5),height)
    left:SetPoint("TOPLEFT",8,-8);left:SetPoint("BOTTOMRIGHT",centre,"BOTTOMLEFT")
    right:SetPoint("TOPLEFT",centre,"TOPRIGHT");right:SetPoint("BOTTOMRIGHT",frame,"TOPRIGHT",-8,-8-height)
    for i,texture in ipairs(pieces) do
        texture:SetDrawLayer("BACKGROUND",-4)
        local x=i==1 and 420 or i==2 and 688 or 752
        if not Sprite(texture,x,172,i==2 and 64 or 268,55) then texture:SetColorTexture(.19,.085,.045,1) end
    end
    return pieces
end

function W.PopupHeader(frame,title,height,scene)
    title.popupTitle=true
    title.ignoreThemeText=true
    W.TrackFont(title)
    W.TrackThemeWidget(frame,"popupHeader",{title=title,height=height or 36,scene=scene})
end

 
function W.StyleJournalBanner(frame,bg,opacity,border,prefix)
    local trim=frame.journalTrim
    local parchment,leather=bg=="parchment",bg=="leather"
    if not parchment and not leather then
        if type(trim)=="table" then
            W.ClearBlizzardBackdrop(frame)
            trim.mark:Hide()
            ShowPieces(trim.corners,false);ShowPieces(trim.stitches,false)
        end
        return false
    end
    PaperSheet(frame,0)
    if type(trim)~="table" then
        trim={corners={},stitches={}}
        frame.journalTrim=trim
        trim.mark=JournalMark(frame,SKULL,52,"RIGHT",prefix=="woAlert" and -44 or -6,0)
        for _,edge in ipairs({"TOP","BOTTOM"}) do
            local bottom=edge=="BOTTOM"
            local stitch=frame:CreateTexture(nil,"BORDER")
            stitch:SetPoint(edge.."LEFT",3,bottom and 2 or -2)
            stitch:SetPoint(edge.."RIGHT",-3,bottom and 2 or -2)
            stitch:SetHeight(5)
            Sprite(stitch,10,8,850,5,false,bottom)
            trim.stitches[#trim.stitches+1]=stitch
            for _,side in ipairs({"LEFT","RIGHT"}) do
                local corner=frame:CreateTexture(nil,"BORDER")
                corner:SetPoint(edge..side,side=="LEFT" and 2 or -2,bottom and 2 or -2)
                corner:SetSize(13,13)
                Sprite(corner,742,96,64,64,side=="RIGHT",bottom)
                trim.corners[#trim.corners+1]=corner
            end
        end
    end
     
    local wash=opacity*.5
    frame.parchmentBackground:SetAlpha((opacity-wash)/(1-wash))
    frame.paperTone:SetAlpha(opacity)
    if leather then
        frame.parchmentBackground:SetVertexColor(.28,.17,.11,1)
        frame.paperTone:SetColorTexture(.17,.067,.032,.5)
    end
    trim.mark:SetShown(parchment)
    W.UpdateJournalMark(frame,opacity)
    ShowPieces(trim.corners,parchment and border)
    ShowPieces(trim.stitches,leather and border)
    return true
end

local function FitSlices(pieces,cap)
    for _,texture in ipairs(pieces) do texture:ClearAllPoints() end
    pieces[1]:SetPoint("TOPLEFT");pieces[1]:SetPoint("BOTTOMLEFT");pieces[1]:SetWidth(cap)
    pieces[3]:SetPoint("TOPRIGHT");pieces[3]:SetPoint("BOTTOMRIGHT");pieces[3]:SetWidth(cap)
    pieces[2]:SetPoint("TOPLEFT",pieces[1],"TOPRIGHT");pieces[2]:SetPoint("BOTTOMRIGHT",pieces[3],"BOTTOMLEFT")
end
local function TabFrame(button,skin)
     
    if not skin.tabFrame then
        local pieces=Pieces(button,"BORDER")
        local x=332
        Sprite(pieces[1],x,96,24,60)
        Sprite(pieces[2],x+24,96,272,60)
        Sprite(pieces[3],x+296,96,24,60)
        FitSlices(pieces,math.min(math.floor(button:GetHeight()*.4+.5),button:GetWidth()/4))
        skin.tabFrame=pieces
    end
    ShowPieces(skin.tabFrame,true)
end

local function TabInk(button)
    if DarkControl(button) then
        if not button:IsEnabled() then return {.69,.57,.42} end
        return button.hover==true and gold or ivory
    end
    if button.selected==true then return paper.heading end
    return button:IsEnabled() and paper.bone or paper.muted
end
local function ButtonInk(button,skin,ink)
    skin.ink=ink
    button.label:SetTextColor(unpack(ink))
    if skin.icon then skin.icon:SetVertexColor(unpack(ink)) end
    if skin.glyphs then
        for part in pairs(skin.glyphs) do part:SetColorTexture(unpack(ink)) end
    end
end
local function PaintPaperControl(button,skin,selected,hover)
    if button.isThemeDropdown==true then
        button:SetBackdrop(inset)
        local dark=button.isRosterDropdown==true
        if dark then Wash(button,1,.075,.045,.03,hover and .26 or .58)
        else Wash(button,1,1,.95,.79,hover and .48 or .21) end
        button:SetBackdropBorderColor(unpack(hover and (dark and gold or paper.crimson) or paper.iron))
        local arrow=button.dropdownArrow
        arrow:SetTexture(ARROW);arrow:SetTexCoord(0,1,0,1);arrow:SetSize(14,10)
        arrow:SetVertexColor(unpack(dark and TabInk(button) or hover and paper.crimson or paper.heading))
        if not skin.well then
            skin.well=button:CreateTexture(nil,"BACKGROUND",nil,1)
            skin.well:SetPoint("TOPRIGHT",-1,-1);skin.well:SetPoint("BOTTOMRIGHT",-1,1)
            skin.well:SetWidth(22)
        end
        skin.well:SetColorTexture(.45,.22,.04,hover and .24 or .13);skin.well:Show()
    elseif button.sortHeader==true then
        Wash(button,0,.54,.25,.06,hover and .25 or button.primary and .20 or .095)
    elseif button.isThemeMenuItem==true or button.isJournalSubcategory==true then
         
        Wash(button,0,.62,.31,.085,selected and .32 or hover and .18 or 0)
    elseif button.isModuleTab==true and not selected then
         
        Wash(button,0,.68,.35,.14,hover and .42 or .10,3)
    else
        PaperSheet(button,0)
    end
    if selected and button.isModuleTab==true then
        TabFrame(button,skin)
    elseif selected and (button.isThemeMenuItem==true or button.isJournalSubcategory==true) then
        if not skin.trim then
            skin.trim=button:CreateTexture(nil,"ARTWORK")
            skin.trim:SetPoint("TOPLEFT",2,-3);skin.trim:SetPoint("BOTTOMLEFT",2,3);skin.trim:SetWidth(3)
            skin.trim:SetColorTexture(unpack(paper.crimson))
        end
        skin.trim:Show()
    end
    ButtonInk(button,skin,TabInk(button))
    local dark=DarkControl(button)
    if skin.dark~=dark then skin.dark=dark;W.TrackFont(button.label) end
end

 
local function PaintAction(button,skin,selected,enabled,hover)
    local pressed=selected or (enabled and button.themePressed==true)
    local red=button.primary==true or button.destructive==true or selected or button:GetText()=="X"
    local face,lip,base=unpack(skin.face)
    button:SetBackdrop(inset)
    button:SetBackdropBorderColor(unpack((hover or selected) and gold or paper.heading))
    if not skin.actionReady then
        if face:SetTexture(PARCHMENT,"CLAMP","CLAMP","LINEAR")==false then face:SetTexture(WHITE) end
        face:SetTexCoord(.18,.82,.48,.54)
        skin.actionReady=true
    end
    if not enabled and not selected then face:SetVertexColor(.53,.47,.42,1)
    elseif button.destructive==true then face:SetVertexColor(hover and .69 or .55,.075,.05,1)
    elseif red then face:SetVertexColor(.54,.14,.11,1)
    else face:SetVertexColor(.34,.23,.17,1) end
    lip:SetColorTexture(1,.79,.36,pressed and .12 or hover and .95 or .64)
    if skin.pressed~=pressed then
        skin.pressed=pressed
        Fade(base,"VERTICAL",.11,.025,.005,pressed and .08 or .55,pressed and .70 or 0)
    end
    ButtonInk(button,skin,not enabled and not selected and vellum or (hover or selected or button.destructive==true) and ivory or gold)
end

function W.PaintBlizzardButton(button)
    W.ClearBlizzardBackdrop(button)
    local active=W.IsBlizzlikeTheme() and button.isRaidLink~=true;local skin=button.blizzardSkin
    if type(skin)~="table" then
        if not active then return false end
        skin={face=Pieces(button,"BACKGROUND"),active=false}
        local face,lip,base=unpack(skin.face)
        face:SetPoint("TOPLEFT",1,-1);face:SetPoint("BOTTOMRIGHT",-1,1)
        lip:SetDrawLayer("BORDER",1);lip:SetPoint("TOPLEFT",1,-1);lip:SetPoint("TOPRIGHT",-1,-1);lip:SetHeight(1)
        base:SetDrawLayer("BORDER",0);base:SetAllPoints(face)
        skin.close=button:CreateTexture(nil,"BACKGROUND");skin.close:SetAllPoints()
        skin.closeLight=button:CreateTexture(nil,"ARTWORK");skin.closeLight:SetAllPoints();skin.closeLight:SetBlendMode("ADD")
        button.blizzardSkin=skin
    end
    if skin.trim then skin.trim:Hide() end
    if skin.well then skin.well:Hide() end
    if skin.tabFrame then ShowPieces(skin.tabFrame,false) end
    if not active then
        ShowPieces(skin.face,false);skin.close:Hide();skin.closeLight:Hide();button.label:Show()
        if skin.active then button:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});skin.active=false end
        if button.isThemeDropdown==true then
            local arrow=button.dropdownArrow
            arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
            arrow:SetTexCoord(.2,.8,.2,.8);arrow:SetSize(18,18);arrow:SetVertexColor(1,1,1,1)
        end
        return false
    end
    skin.active=true
    local selected=button.selected==true;local enabled=button:IsEnabled();local hover=button.hover==true and enabled
    local paperButton=PaperButton(button)
    if button.isNavigationTab==true then
        local y=button.tabY or -82;button:ClearAllPoints()
        if button.isModuleTab==true then
            button:SetPoint("TOPLEFT",button.tabX,y+(selected and 6 or 4))
            button:SetHeight(selected and 34 or 30)
        else
            button:SetPoint("TOPLEFT",button.tabX,y+1);button:SetHeight(W.UIComponents.buttonHeight)
        end
    end
    button:SetBackdrop(nil);button.accent:Hide()
    if type(button.seam)=="table" or type(button.seam)=="userdata" then button.seam:Hide() end
    local text=button:GetText();local close=(text=="X" or text=="x") and button:GetWidth()<=32
    ShowPieces(skin.face,not close and not paperButton)
    skin.close:SetShown(close);skin.closeLight:SetShown(close and hover)
    button.label:SetShown(not close)
    if close then
        skin.close:SetTexture(CLOSE..(button.themePressed==true and "Down" or "Up"));skin.closeLight:SetTexture(CLOSE.."Highlight")
    elseif paperButton then
        PaintPaperControl(button,skin,selected,hover)
        return true
    else
        PaintAction(button,skin,selected,enabled,hover)
    end
    return true
end

local function PaintWidget(widget,record)
    local data=record.data;local active=W.IsBlizzlikeTheme()
    if record.kind=="journal" then
        if active and not data.layers then data.layers=JournalBinding(widget) end
        if data.layers then ShowPieces(data.layers,active) end
        data.mark:SetShown(not active)
        data.rail:SetShown(not active)
        data.footer:ClearAllPoints();data.footer:SetPoint("TOPLEFT",24,active and -745 or -750)
        widget.lastSyncLabel:ClearAllPoints();data.version:ClearAllPoints()
        if active then
            widget.lastSyncLabel:SetPoint("LEFT",widget,"BOTTOMLEFT",24,22)
            data.version:SetPoint("RIGHT",widget,"BOTTOMRIGHT",-24,22)
        else
            widget.lastSyncLabel:SetPoint("BOTTOMLEFT",widget,"BOTTOMLEFT",24,9)
            data.version:SetPoint("BOTTOMRIGHT",-24,9)
        end
        W.TrackFont(widget.title)
        widget.title:SetTextColor(unpack(W.ThemeTextColor(widget.title,"heading")))
        widget.identity:SetTextColor(unpack(W.ThemeTextColor(widget.identity,"muted")))
        widget.online:SetTextColor(unpack(W.ThemeTextColor(widget.online,"muted")))
    elseif record.kind=="popupHeader" then
        if active and not data.leather then data.leather=PopupBinding(widget,data.height) end
        if data.leather then ShowPieces(data.leather,active) end
        if data.scene then ShowPieces(data.scene.layers,not active) end
        data.title:SetTextColor(unpack(active and gold or data.scene and ivory or T.bone))
    elseif record.kind=="banner" then
        if active and not data.edges then
            data.edges={}
            for _,edge in ipairs({"TOP","BOTTOM"}) do
                local line=widget:CreateTexture(nil,"BORDER")
                line:SetPoint(edge.."LEFT",18,0);line:SetPoint(edge.."RIGHT",-18,0);line:SetHeight(1)
                Fade(line,"HORIZONTAL",.39,.17,.04,.62,.17)
                data.edges[#data.edges+1]=line
                for _,side in ipairs({"LEFT","RIGHT"}) do
                    local corner=widget:CreateTexture(nil,"BORDER")
                    corner:SetPoint(edge..side);corner:SetSize(21,21)
                    Sprite(corner,742,96,64,64,side=="RIGHT",edge=="BOTTOM")
                    data.edges[#data.edges+1]=corner
                end
            end
        end
        if data.edges then ShowPieces(data.edges,active) end
        if active then
            data.wash:SetColorTexture(.48,.25,.055,.075)
            data.scene:SetVertexColor(.42,.175,.05,.54)
        end
    elseif record.kind=="directory" then
        if active and not data.rule then
            data.rule=widget:CreateTexture(nil,"BACKGROUND",nil,6)
            data.rule:SetPoint("BOTTOMLEFT",4,0);data.rule:SetPoint("BOTTOMRIGHT",-4,0);data.rule:SetHeight(1)
            Fade(data.rule,"HORIZONTAL",.41,.20,.065,.31,.055)
            if data.icon then
                data.rim=widget:CreateTexture(nil,"OVERLAY")
                data.rim:SetPoint("TOPLEFT",data.icon,"TOPLEFT",-2,2)
                data.rim:SetPoint("BOTTOMRIGHT",data.icon,"BOTTOMRIGHT",2,-2)
                Sprite(data.rim,660,96,72,72)
            end
        end
        if data.rule then data.rule:SetShown(active) end
        if data.rim then data.rim:SetShown(active) end
        if active then
            if widget.lootSelection==true then Fade(widget.selection,"HORIZONTAL",1,.75,.19,.54,.16)
            else Fade(widget.selection,"HORIZONTAL",.56,.15,.055,.25,.055) end
            Fade(data.hover,"HORIZONTAL",.78,.43,.10,.18,.045)
        else
            widget.selection:SetVertexColor(1,1,1,1);data.hover:SetVertexColor(1,1,1,1)
        end
    elseif record.kind=="heading" then
        widget:SetTextColor(unpack(W.ThemeTextColor(widget,"heading")))
    elseif record.kind=="section" then
        if active then
            Fade(widget,"VERTICAL",.50,.26,.055,.025,.14)
            if not data.band then
                data.band=widget:GetParent():CreateTexture(nil,"BACKGROUND",nil,3)
                data.band:SetPoint("TOPLEFT",widget);data.band:SetPoint("TOPRIGHT",widget);data.band:SetHeight(32)
                Fade(data.band,"HORIZONTAL",.41,.155,.035,.18,0)
                data.corner=widget:GetParent():CreateTexture(nil,"BACKGROUND",nil,4)
                data.corner:SetPoint("TOPRIGHT",widget,"TOPRIGHT",-3,-3);data.corner:SetSize(24,24)
                Sprite(data.corner,742,96,64,64,true,false)
            end
        else
            widget:SetVertexColor(1,1,1,1);widget:SetColorTexture(.15,.15,.17,.38)
        end
        if data.band then data.band:SetShown(active);data.corner:SetShown(active) end
    elseif record.kind=="panel" then
        if active then widget:SetColorTexture(1,.96,.84,.10)
        else widget:SetColorTexture(unpack(data.color)) end
    elseif record.kind=="surface" then
        data.background:SetShown(not active)
        if active then PaperSheet(widget,0) else W.ClearBlizzardBackdrop(widget) end
    elseif record.kind=="scrollEdges" then
        ScrollEdges(widget,data,active)
    elseif record.kind=="row" then
        if data.rule then
            if active then data.rule:SetColorTexture(.43,.22,.07,.24)
            else data.rule:SetColorTexture(.18,.18,.20,.6) end
        end
        if active then widget:SetColorTexture(.45,.26,.075,data.index%2==0 and .09 or .025)
        else local shade=data.index%2==0 and .065 or .035;widget:SetColorTexture(shade,shade,shade+.01,1) end
    elseif record.kind=="icon" or record.kind=="glyph" then
        local skin=active and data.button and data.button.blizzardSkin
        local ink=type(skin)=="table" and skin.ink or active and gold or T.bone
        if record.kind=="icon" then
            if type(skin)=="table" then skin.icon=widget end
            widget:SetVertexColor(unpack(ink))
        else
            if type(skin)=="table" then
                skin.glyphs=skin.glyphs or {}
                skin.glyphs[widget]=true
            end
            widget:SetColorTexture(unpack(ink))
        end
    elseif record.kind=="artwork" then
        widget:SetShown(not active)
    elseif record.kind=="check" then
        if not data.normal then data.normal=widget:CreateTexture(nil,"BACKGROUND");data.normal:SetAllPoints();data.normal:SetTexture("Interface\\Buttons\\UI-CheckBox-Up") end
        if data.switch then
            widget:SetSize(active and 18 or 34,18)
            widget:SetBackdrop(nil)
            if not active then
                local texture="Interface\\AddOns\\Wendigo\\Media\\OverviewSwitch.tga"
                data.normal:SetTexture(texture);data.normal:SetTexCoord(0,1,0,.5)
                data.normal:SetVertexColor(1,1,1,1);data.normal:Show()
                data.checked:ClearAllPoints();data.checked:SetAllPoints()
                data.checked:SetTexture(texture);data.checked:SetTexCoord(0,1,.5,1)
                data.checked:SetVertexColor(unpack(T.crimson))
                return
            end
            data.normal:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
            data.normal:SetTexCoord(0,1,0,1);data.checked:SetTexCoord(0,1,0,1)
        end
        data.normal:SetShown(active);data.normal:SetVertexColor(1,active and .9 or 1,active and .72 or 1,1)
        if active then
            widget:SetBackdrop(nil);data.checked:ClearAllPoints();data.checked:SetAllPoints()
            data.checked:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");data.checked:SetVertexColor(1,1,1,1)
        else
            data.checked:ClearAllPoints();data.checked:SetPoint("TOPLEFT",4,-4);data.checked:SetPoint("BOTTOMRIGHT",-4,4)
            data.checked:SetColorTexture(unpack(T.crimson))
        end
    elseif record.kind=="slider" or record.kind=="scroll" then
        if active and record.kind=="slider" then
            if not data.grip then
                data.grip=widget:CreateTexture(nil,"OVERLAY",nil,2)
                data.grip:SetPoint("TOPLEFT",data.thumb,"TOPLEFT",2,-2)
                data.grip:SetPoint("BOTTOMRIGHT",data.thumb,"BOTTOMRIGHT",-2,2)
                data.grip:SetColorTexture(1,.73,.23,1)
                data.notch=widget:CreateTexture(nil,"OVERLAY",nil,3)
                data.notch:SetSize(2,10);data.notch:SetPoint("CENTER",data.thumb,"CENTER")
                data.notch:SetColorTexture(.48,.20,.05,1)
            end
            data.thumb:SetTexture(WHITE);data.thumb:SetVertexColor(.32,.13,.035,1);data.thumb:SetSize(14,20)
        elseif active and widget.isRosterScroll==true then
            data.thumb:SetTexture(WHITE);data.thumb:SetVertexColor(.93,.68,.33);data.thumb:SetSize(data.width,data.height)
        elseif active then
            data.thumb:SetTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
            data.thumb:SetVertexColor(1,.9,.68,1);data.thumb:SetSize(data.width,data.height)
        else
            data.thumb:SetTexture(WHITE);data.thumb:SetVertexColor(unpack(T.crimson));data.thumb:SetSize(data.width,data.height)
        end
        if data.grip then data.grip:SetShown(active);data.notch:SetShown(active) end
        if data.track then
            if active then data.track:SetColorTexture(.35,.17,.055,.85);data.track:SetHeight(4)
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
