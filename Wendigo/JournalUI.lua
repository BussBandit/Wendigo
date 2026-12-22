local _,W=...
local C=W.UIComponents
local scenes={dashboard=0,work_orders=1,blacklist=2,pvp=3,options=4}
local raidInk={onyxia={43,16,20},hyjal={32,37,66},barrow={7,30,40}}
local sheets="Interface\\AddOns\\Wendigo\\Media\\"
local white="Interface\\Buttons\\WHITE8X8"

 
 
local function SceneSize(b,w,h)
    if w<=0 or h<=0 then return end
    if b.raidScene then
        local width=math.min(w,4*h)
        b.art:SetSize(width,h)
        b.art:SetTexCoord(1-width/(4*h),1,0,1)
        return
    end
    local pictureWidth=math.min(w,5.08*h)
    local x=1-pictureWidth/(5.08*h)
    local y=b.sceneIndex/5
    b.art:SetSize(pictureWidth,h)
    b.art:SetTexCoord(x*.91,1-x*.09,y+.003,y+.197)
end
function C.StoryBand(parent,id,x,y,width,height,shade,textWidth)
    local band=CreateFrame("Frame",nil,parent)
    band:SetPoint("TOPLEFT",x,y);band:SetSize(width,height)
    band:EnableMouse(false);band.ignoreThemeText=true
    local base=band:CreateTexture(nil,"BACKGROUND",nil,-3)
    base:SetAllPoints()
    band.art=band:CreateTexture(nil,"BACKGROUND",nil,-2)
    band.art:SetPoint("RIGHT")
    function band:SetScene(scene)
        if self.scene==scene and self.sceneIndex~=nil then return end
        local ink=raidInk[scene]
        local file=ink and "Raid-"..scene..".tga" or "GuildScenes-v1.tga"
        if file~=self.sheet then
            self.art:SetTexture(sheets..file,"CLAMP","CLAMP","LINEAR")
            self.sheet=file
        end
        self.scene,self.raidScene,self.sceneIndex=scene,ink~=nil,scenes[scene] or 0
        if ink then base:SetColorTexture(ink[1]/255,ink[2]/255,ink[3]/255,1)
        else base:SetColorTexture(.049,.033,.077,1) end
        SceneSize(self,self:GetWidth(),self:GetHeight())
    end
    band:SetScene(id)
    band:SetScript("OnSizeChanged",SceneSize)
    local tint=band:CreateTexture(nil,"BACKGROUND",nil,-1)
    local edge
    if tint.SetGradient and CreateColor then
        local stop=shade or .14
        if textWidth then
             
            tint:SetPoint("TOPLEFT");tint:SetPoint("BOTTOMLEFT");tint:SetWidth(textWidth)
            edge=band:CreateTexture(nil,"BACKGROUND",nil,-1)
            edge:SetPoint("TOPLEFT",tint,"TOPRIGHT");edge:SetPoint("BOTTOMRIGHT")
            edge:SetTexture(white)
            edge:SetGradient("HORIZONTAL",CreateColor(.05,.03,.04,.52),CreateColor(.05,.03,.04,stop))
            stop=.52
        else tint:SetAllPoints() end
        tint:SetTexture(white)
        tint:SetGradient("HORIZONTAL",CreateColor(.05,.03,.04,.72),CreateColor(.05,.03,.04,stop))
    else
        tint:SetAllPoints();tint:SetColorTexture(.05,.03,.04,textWidth and .52 or shade or .28)
    end
    local trim=band:CreateTexture(nil,"BORDER")
    trim:SetPoint("BOTTOMLEFT");trim:SetPoint("BOTTOMRIGHT");trim:SetHeight(1)
    trim:SetColorTexture(.87,.62,.25,.86)
    band.layers={base,band.art,tint,trim,edge}
    return band
end

 
function C.StoryText(parent,value,x,y,width,kind)
    local large,small=kind=="title",kind=="meta"
    local template=large and "GameFontNormalLarge" or small and "GameFontHighlightSmall" or "GameFontNormal"
    local label=parent:CreateFontString(nil,"OVERLAY",template)
    W.TrackFont(label,template,nil,large and 1.12 or 1)
    label:SetPoint("TOPLEFT",x,y);label:SetWidth(width)
    label:SetJustifyH("LEFT");label:SetWordWrap(false)
    label:SetTextColor(1,small and .82 or .94,small and .49 or .78)
    label:SetShadowColor(0,0,0,1);label:SetShadowOffset(1,-1)
    label:SetText(value or "")
    return label
end

 
function C.SetBannerIcon(icon,texture)
    icon:SetTexture(texture,"CLAMP","CLAMP","LINEAR")
    icon:SetTexCoord(6/64,58/64,6/64,58/64)
end

local bannerTop,bannerHeight=54,100
C.bannerContentTop=bannerTop+bannerHeight+10
function C.ModuleBanner(parent,id,caption)
    local band=C.StoryBand(parent,id,24,-bannerTop,802,bannerHeight,.16,raidInk[id] and 644)
    band.icon=band:CreateTexture(nil,"ARTWORK")
    band.icon:SetSize(38,38);band.icon:SetPoint("TOPLEFT",13,-13)
    band.caption=C.StoryText(band,caption,63,-11,290,"meta")
    band.title=C.StoryText(band,"",63,-29,146,"title")
    band.tabs={}
    function band:AddTab(key,label,icon,action)
        local tab=C.Button(self,label,120,0,0,action)
        tab.tabID,tab.viewIcon=key,"Interface\\Icons\\"..icon
        tab.isJournalTab=true;tab.isStoryTab=true
        self.tabs[#self.tabs+1]=tab
        return tab
    end
    function band:LayoutTabs(action)
        local inset,gap,bottom=12,6,7
        local span=self:GetWidth()-2*inset
        if action then
            action:SetHeight(C.buttonHeight)
            action:ClearAllPoints();action:SetPoint("BOTTOMRIGHT",-inset,bottom)
            span=span-action:GetWidth()-14
        end
        local count=0
        for _,tab in ipairs(self.tabs) do if tab:IsShown() then count=count+1 end end
        local x,index=inset,0
        for _,tab in ipairs(self.tabs) do
            if tab:IsShown() then
                index=index+1
                local nextX=inset+math.floor((span+gap)*index/count)
                tab:SetWidth(nextX-x-gap)
                tab:ClearAllPoints();tab:SetPoint("BOTTOMLEFT",x,bottom)
                x=nextX
            end
        end
    end
    function band:SelectTab(key)
        if self.activeTab==key then return end
        self.activeTab=key
        for _,tab in ipairs(self.tabs) do
            local selected=tab.tabID==key
            if selected then
                self.title:SetText(tab:GetText())
                C.SetBannerIcon(self.icon,tab.viewIcon)
            end
            C.SelectButton(tab,selected)
        end
    end
    return band
end

 
function C.TableShade(row,index,bleed)
    local shade=row:CreateTexture(nil,"BACKGROUND",nil,-1)
    shade:SetPoint("TOPLEFT",-(bleed or 0),0)
    shade:SetPoint("BOTTOMRIGHT")
    W.TrackThemeWidget(shade,"row",{index=index or row.slot})
    return shade
end

function C.SectionBar(parent,title,x,y,width,height)
    local head=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    head.journalTableHeader=true
    head:SetPoint("TOPLEFT",x,y);head:SetSize(width,height or 32)
    C.Backdrop(head,.035,.035,.045,1)
    head.title=C.DirectoryLabel(head,title,13,-math.floor(((height or 32)-12)/2),width-26,"GameFontHighlightSmall")
    return head
end

function C.CalendarBox(parent,x,y)
    local box=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    box.journalTableHeader=true;box:SetSize(56,55);box:SetPoint("TOPLEFT",x,y)
    C.Backdrop(box,.055,.035,.03,1)
    box.month=C.DirectoryLabel(box,"",0,-8,56,"GameFontHighlightSmall")
    box.day=C.DirectoryLabel(box,"",0,-25,56,"GameFontNormalLarge")
    box.month:SetJustifyH("CENTER");box.day:SetJustifyH("CENTER")
    function box:Display(stamp)
        self.month:SetText(W.RaidDate("%b",stamp):upper())
        self.day:SetText(W.RaidDate("%d",stamp))
    end
    return box
end
