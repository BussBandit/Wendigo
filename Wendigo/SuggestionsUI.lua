local _,W=...
local C=W.UIComponents
local inbox,form,detail
local function Label(parent,text,x,y,width)
    local label=C.Label(parent,text,x,y,"GameFontHighlightSmall")
    label:SetWidth(width);label:SetJustifyH("LEFT");return label
end
local function Owner()
    local owner=_G.WendigoGamingWindow
    if not owner or not owner:IsShown() then W.OpenBlacklistWindow();owner=_G.WendigoGamingWindow end
    return owner
end
local function Popup(name,title,width,height,owner)
    local frame=CreateFrame("Frame",name,owner,"BackdropTemplate")
    frame:SetSize(width,height);frame:SetPoint("CENTER",owner,"CENTER");frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(owner:GetFrameLevel()+80);frame:EnableMouse(true);frame:SetClampedToScreen(true)
    C.Backdrop(frame,.018,.018,.024,1);W.TrackAddonWindow(frame)
    frame.title=C.Label(frame,title,18,-18,"GameFontNormalLarge")
    W.PopupHeader(frame,frame.title)
    C.Button(frame,"X",24,width-40,-12,function() frame:Hide() end)
    owner:HookScript("OnHide",function() frame:Hide() end)
    frame:Hide();table.insert(UISpecialFrames,name);return frame
end
local function Member() return W.data and W.roster[W.player] end
function W.ShowBlacklistSuggestion(name,kind,reason)
    if not W.ModuleEnabled("blacklist") then return false end
    if W.CombatUIBlocked() or not Member() then return false end
    local owner=Owner();if not owner then return false end
    if not form then
        form=Popup("WendigoGamingSuggestionForm","Suggest a guild blacklist entry",560,286,owner)
        Label(form,"Entry type",18,-58,160);Label(form,"Name",198,-58,344)
        form.type=C.Button(form,"Player",160,18,-80,function(self)
            C.Pick(self,{{"player","Player"},{"guild","Guild"}},form.kind,function(value,label) form.kind=value;self:SetText(label);form.submit:SetEnabled(true) end)
        end);C.Dropdown(form.type)
        form.name=C.Input(form,344,198,-80,160)
        Label(form,"Reason (up to 160 characters)",18,-122,524)
        form.reason=C.Input(form,524,18,-144,160)
        form.notice=Label(form,"",18,-190,524);form.notice:SetWordWrap(true)
        form.submit=C.Button(form,"Submit suggestion",174,18,-242,function()
            local ok,message=W.SubmitSuggestion(form.name:GetText(),form.reason:GetText(),form.kind,form.guildKey)
            C.Feedback(form.notice,message,ok and "success" or "error")
            if ok then form.submit:SetEnabled(false) end
        end,true)
        C.Button(form,"My suggestions",166,204,-242,function() form:Hide();W.OpenSuggestions() end)
        C.Tooltip(form.submit,"Submit for review","Share this suggestion with the guild. Warchief, Chieftain or High Overlord must approve it before it joins the guild blacklist.")
        form:SetScript("OnHide",function() form.name:ClearFocus();form.reason:ClearFocus() end)
        for _,box in ipairs({form.name,form.reason}) do box:HookScript("OnTextChanged",function() form.submit:SetEnabled(true) end) end
    end
    form.guildKey=W.guildKey;form.kind=kind=="guild" and "guild" or "player"
    form:SetFrameLevel(math.max(owner:GetFrameLevel()+100,inbox and inbox:GetFrameLevel()+20 or 0))
    form.type:SetText(form.kind=="guild" and "Guild" or "Player")
    form.name:SetText(name and W.DisplayName(name,form.kind) or "");form.reason:SetText(reason or "")
    form.notice:SetText("");form.submit:SetEnabled(true);form:Show();form.name:SetFocus();return true
end
local function ShowDetail(id)
    local r=W.data and W.data.blacklistSuggestions[id]
    if not r or not (W.CanEdit() or r.member==W.player) then return end
    if not detail then
        detail=Popup("WendigoGamingSuggestionDetails","Blacklist suggestion",560,300,inbox)
        detail.name=C.Label(detail,"",18,-60,"GameFontNormalLarge")
        detail.meta=Label(detail,"",18,-90,524);detail.meta:SetWordWrap(true)
        detail.reason=Label(detail,"",18,-128,524);detail.reason:SetWordWrap(true);detail.reason:SetHeight(80)
        detail.status=Label(detail,"",18,-218,524)
        local function Review(decision)
            local ok,message=W.ReviewSuggestion(detail.id,decision,detail.guildKey)
            C.Feedback(inbox.notice,message,ok and "success" or "error")
            if ok then detail:Hide() end
        end
        detail.approve=C.Button(detail,"Approve",160,18,-256,function() Review("approved") end,true)
        detail.decline=C.Button(detail,"Decline",160,190,-256,function() Review("declined") end)
        C.Tooltip(detail.approve,"Approve suggestion","Add the suggested player or guild to the shared blacklist. An existing blacklist reason is preserved.")
        C.Tooltip(detail.decline,"Decline suggestion","Record this decision for the submitter without adding a blacklist entry.")
    end
    detail.id,detail.guildKey=id,W.guildKey
    detail.name:SetText(W.DisplayName(r.name,r.kind)..(r.kind=="guild" and " (Guild)" or " (Player)"))
    detail.meta:SetText("Suggested by "..W.DisplayName(r.member).." | "..C.DateText(r.createdAt))
    detail.reason:SetText(r.reason);detail:Show();W.RefreshSuggestions()
end
function W.OpenSuggestions()
    if not W.ModuleEnabled("blacklist") then return false end
    if W.CombatUIBlocked() or not Member() then return false end
    local owner=Owner();if not owner then return false end
    if not inbox then
        inbox=Popup("WendigoGamingSuggestions","Blacklist suggestions",700,470,owner)
        inbox.offset=0;inbox.reviewed=false;inbox.rows={}
        inbox.filter=C.Button(inbox,"Pending",180,20,-58,function(self)
            C.Pick(self,{{false,"Pending"},{true,"Reviewed"}},inbox.reviewed,function(value,label)
                inbox.reviewed=value;inbox.offset=0;self:SetText(label);W.RefreshSuggestions()
            end)
        end);C.Dropdown(inbox.filter)
        inbox.scope=Label(inbox,"",220,-66,260)
        C.Button(inbox,"New suggestion",180,500,-58,function() W.ShowBlacklistSuggestion() end)
        local list=CreateFrame("Frame",nil,inbox,"BackdropTemplate")
        list:SetPoint("TOPLEFT",20,-104);list:SetSize(660,302);C.Backdrop(list,0,0,0,.9)
        inbox.scroll=CreateFrame("Slider","WendigoGamingSuggestionsScroll",list,"UIPanelScrollBarTemplate")
        inbox.scroll:SetPoint("TOPRIGHT",-2,-14);inbox.scroll:SetPoint("BOTTOMRIGHT",-2,14);inbox.scroll:SetWidth(16)
        inbox.scroll:SetOrientation("VERTICAL");inbox.scroll:SetValueStep(1);inbox.scroll:SetObeyStepOnDrag(true)
        inbox.scroll:SetScript("OnValueChanged",function(self,value) if not self.updating then inbox.offset=math.floor(value+.5);W.RefreshSuggestions() end end)
        list:EnableMouseWheel(true);list:SetScript("OnMouseWheel",function(_,delta) inbox.scroll:SetValue(inbox.offset-delta*3) end)
        for i=1,7 do
            local row=CreateFrame("Button",nil,list,"BackdropTemplate");row:SetPoint("TOPLEFT",4,-6-(i-1)*40);row:SetSize(634,38)
            C.Backdrop(row,.04,.04,.05,i%2==0 and .85 or .45)
            row.name=Label(row,"",8,-5,320);row.meta=Label(row,"",8,-22,470);row.status=Label(row,"",492,-12,134)
            row:SetScript("OnClick",function() if row.record then ShowDetail(row.record.id) end end)
            C.Tooltip(row,function() return row.record and W.DisplayName(row.record.name,row.record.kind) end,function() return row.record and row.record.reason end)
            inbox.rows[i]=row
        end
        inbox.empty=Label(list,"",16,-60,620);inbox.empty:SetWordWrap(true)
        inbox.notice=Label(inbox,"",20,-424,660);inbox.notice:SetWordWrap(true)
        inbox:SetScript("OnHide",function() if detail then detail:Hide() end end)
    end
    inbox.guildKey=W.guildKey;inbox.notice:SetText("");inbox:Show();W.RefreshSuggestions();return true
end
function W.RefreshSuggestions()
    if form and form:IsShown() and (form.guildKey~=W.guildKey or not Member()) then form:Hide() end
    if inbox and inbox:IsShown() then
        if inbox.guildKey~=W.guildKey or not Member() then inbox:Hide();return end
        inbox.scope:SetText(W.CanEdit() and "All guild suggestions" or "Your suggestions")
        local list=W.FilterSuggestions(inbox.reviewed);local range=math.max(0,#list-#inbox.rows)
        inbox.offset=math.max(0,math.min(inbox.offset,range))
        inbox.scroll.updating=true;inbox.scroll:SetMinMaxValues(0,range);inbox.scroll:SetValue(inbox.offset);inbox.scroll.updating=false;inbox.scroll:SetShown(range>0)
        inbox.empty:SetText(#list==0 and (inbox.reviewed and "No reviewed suggestions." or "No suggestions awaiting review.") or "")
        for i,row in ipairs(inbox.rows) do
            local r=list[inbox.offset+i];row.record=r;row:SetShown(r~=nil)
            if r then
                local review=W.SuggestionReview(r.id)
                row.name:SetText(W.DisplayName(r.name,r.kind)..(r.kind=="guild" and " (Guild)" or ""))
                row.meta:SetText(W.DisplayName(r.member).." | "..C.DateText(r.createdAt))
                row.status:SetText(review and (review.decision=="approved" and "Approved" or "Declined") or "Pending")
            end
        end
    end
    if detail and detail:IsShown() then
        local r=W.data and W.data.blacklistSuggestions[detail.id]
        if detail.guildKey~=W.guildKey or not r or not (W.CanEdit() or r.member==W.player) then detail:Hide();return end
        local review=W.SuggestionReview(detail.id)
        detail.status:SetText(review and ((review.decision=="approved" and "Approved" or "Declined").." by "..W.DisplayName(review.actor).." | "..C.DateText(review.updatedAt)) or "Awaiting guild review")
        detail.approve:SetShown(W.CanEdit() and not review);detail.decline:SetShown(W.CanEdit() and not review)
    end
end
