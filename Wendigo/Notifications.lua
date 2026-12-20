local _,W=...
local C=W.UIComponents

function W.WorkMoneyIcons(copper)
    return math.floor(copper/10000).."|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t "
        ..(math.floor(copper/100)%100).."|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t "
        ..(copper%100).."|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t"
end

function W.StyleNotificationProgress(frame,bg)
    if type(frame.progress)~="table" and type(frame.progress)~="userdata" then
        frame.progress=frame:CreateTexture(nil,"OVERLAY")
        frame.progress:SetHeight(2)
    end
    frame.progress:ClearAllPoints()
    frame.progress:SetPoint("BOTTOMLEFT",12,bg=="leather" and 8 or 5)
    local rgb=bg=="parchment" and {.48,.105,.045} or bg=="leather" and W.AppearanceColors.brass or W.Theme.crimson
    frame.progress:SetColorTexture(unpack(rgb))
end

function W.SetNotificationProgress(frame,remaining,duration)
    local fraction=math.max(0,math.min(1,remaining/math.max(1,duration)))
    frame.progress:SetWidth(math.max(1,(frame:GetWidth()-24)*fraction))
end

function W.CreateWorkNotification(parent,name,preview)
    local frame=CreateFrame(preview and "Frame" or "Button",name,parent,"BackdropTemplate")
    frame.ignoreThemeText=true
    frame:SetSize(440,150);frame:EnableMouse(not preview)
    frame.heading=C.Label(frame,"NEW WORK ORDER",16,-12,"GameFontNormal")
    frame.heading:SetWidth(370);frame.heading:SetJustifyH("LEFT")
    frame.icon=frame:CreateTexture(nil,"ARTWORK")
    frame.icon:SetPoint("TOPLEFT",16,-40);frame.icon:SetSize(40,40);frame.icon:SetTexCoord(.07,.93,.07,.93)
    frame.body=C.Label(frame,"",68,-40,"GameFontNormal")
    frame.body:SetWidth(352);frame.body:SetWordWrap(true);frame.body:SetJustifyH("LEFT");frame.body:SetJustifyV("TOP")
    frame.requester=C.Label(frame,"",16,-88,"GameFontHighlightSmall")
    frame.tip=C.Label(frame,"",16,-110,"GameFontHighlightSmall")
    for _,label in ipairs({frame.requester,frame.tip}) do label:SetWidth(408);label:SetWordWrap(true);label:SetJustifyH("LEFT") end
    frame.footer=C.Label(frame,"Click to view order",16,0,"GameFontHighlightSmall")
    frame.footer:ClearAllPoints();frame.footer:SetPoint("BOTTOMLEFT",16,14)
    frame.urgency=C.Label(frame,"",0,0,"GameFontHighlightSmall")
    frame.urgency:ClearAllPoints();frame.urgency:SetPoint("BOTTOMRIGHT",-16,14)
    if not preview then
        frame.close=C.Button(frame,"X",24,402,-6,function() frame:Hide() end)
        C.Tooltip(frame.close,"Dismiss notification","Close this notification without changing the order.")
    end
    return frame
end

function W.LayoutWorkNotification(frame,order)
    local s=W.settings
    W.StyleAppearance(frame,"woAlert",frame.body)
    W.TrackFont(frame.body,nil,"woAlert",2/3)
    W.TrackFont(frame.heading,nil,"woAlert",7/9)
    for _,label in ipairs({frame.requester,frame.tip,frame.footer,frame.urgency}) do W.TrackFont(label,nil,"woAlert",2/3) end
    local ink=W.AppearanceColors[s.woAlertTextColor]
    for _,label in ipairs({frame.heading,frame.requester,frame.tip}) do label:SetTextColor(unpack(ink)) end
    if s.woAlertBackgroundColor=="parchment" then
        frame.heading:SetTextColor(.36,.10,.035)
        frame.footer:SetTextColor(.35,.20,.085);frame.urgency:SetTextColor(.48,.105,.045)
    elseif s.woAlertBackgroundColor=="leather" then
        frame.heading:SetTextColor(unpack(W.AppearanceColors.brass))
        frame.footer:SetTextColor(.88,.77,.61);frame.urgency:SetTextColor(1,.82,.42)
    else
        frame.footer:SetTextColor(.65,.65,.68);frame.urgency:SetTextColor(.8,.76,.68)
    end
    local y=40
    frame.body:SetText(s.woDisplayRecipe and (order.title.." x"..order.quantity) or "")
    frame.body:SetShown(s.woDisplayRecipe);frame.icon:SetShown(s.woDisplayRecipe)
    if s.woDisplayRecipe then
        frame.icon:SetTexture(W.WorkRecipeIcon(order))
        local height=frame.body:GetStringHeight()
        height=type(height)=="number" and math.max(40,height) or 40
        frame.body:SetHeight(height);y=y+height+10
    end
    for _,row in ipairs({{frame.requester,s.woDisplayRequester,"Requested by "..W.DisplayName(order.owner)},
        {frame.tip,s.woDisplayTip,"Tip  "..W.WorkMoneyIcons(order.tipCopper)}}) do
        local label,visible,text=unpack(row)
        label:SetShown(visible);label:SetText(visible and text or "")
        label:ClearAllPoints();label:SetPoint("TOPLEFT",16,-y)
        if visible then
            local height=label:GetStringHeight()
            height=math.max(s.woAlertFontSize*2/3+4,type(height)=="number" and height or 0)
            label:SetHeight(height);y=y+height+5
        end
    end
    frame.urgency:SetText(order.urgency=="urgent" and "URGENT" or order.urgency=="high" and "High urgency" or W.WorkProfessionName(order.professionID))
    frame:SetHeight(y+38)
    W.SetNotificationProgress(frame,s.woAlertDuration,s.woAlertDuration)
end
