local _,W=...
local C,T=W.UIComponents,W.Theme
local P={};W.PersonalUI=P
local personal,killed,editor
local function Text(parent,value,x,y,width)
    local text=C.Label(parent,value,x,y,"GameFontHighlightSmall")
    text:SetWidth(width);text:SetJustifyH("LEFT");text:SetWordWrap(false);return text
end
local function Feedback(panel,ok,message) C.Feedback(panel.notice,message,ok and "success" or "error") end
local function Make(parent,name,title)
    local panel=CreateFrame("Frame",name,parent)
    panel:SetPoint("TOPLEFT",24,-93);panel:SetSize(802,588);panel:Hide();panel.offset=0
    C.Label(panel,title,0,0,"GameFontNormalLarge")
    Text(panel,"Private to your account",552,0,240)
    local list=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    list:SetPoint("TOPLEFT",0,-76);list:SetSize(342,476);list.flatSurface=true;C.Backdrop(list,0,0,0,.85)
    panel.list=list;panel.rows={}
    panel.scroll=CreateFrame("Slider",name.."Scroll",list,"UIPanelScrollBarTemplate")
    panel.scroll:SetPoint("TOPRIGHT",-3,-38);panel.scroll:SetPoint("BOTTOMRIGHT",-3,18);panel.scroll:SetWidth(16)
    panel.scroll:SetOrientation("VERTICAL");panel.scroll:SetValueStep(1);panel.scroll:SetObeyStepOnDrag(true)
    panel.scroll:SetScript("OnValueChanged",function(self,value)
        if self.syncing then return end
        panel.offset=math.floor(value+.5);P.Refresh()
    end)
    local function Wheel(_,delta) panel.scroll:SetValue(panel.offset-delta*3) end
    list:EnableMouseWheel(true);list:SetScript("OnMouseWheel",Wheel)
    for i=1,13 do
        local row=CreateFrame("Button",nil,list,"BackdropTemplate")
        row:SetPoint("TOPLEFT",4,-30-(i-1)*34);row:SetSize(314,34)
        row.flatSurface=true;C.Backdrop(row,.035,.035,.04,i%2==0 and .8 or .4)
        row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",Wheel)
        panel.rows[i]=row
    end
    panel.empty=Text(list,"",20,-130,282);panel.empty:SetWordWrap(true)
    panel.notice=Text(panel,"",0,-566,800)
    return panel
end
local function Range(panel,data)
    local capacity=#panel.rows
    panel.offset=math.max(0,math.min(panel.offset,math.max(0,#data-capacity)))
    panel.scroll.syncing=true;panel.scroll:SetMinMaxValues(0,math.max(0,#data-capacity));panel.scroll:SetValue(panel.offset);panel.scroll.syncing=false
    panel.scroll:SetShown(#data>capacity)
end
local function OpenEditor(kind,record)
    if not editor then
        editor=CreateFrame("Frame","WendigoGamingPersonalEditor",personal,"BackdropTemplate")
        editor:SetSize(540,244);editor:SetPoint("CENTER",personal:GetParent(),"CENTER")
        editor:SetFrameStrata("DIALOG");editor:SetFrameLevel(personal:GetParent():GetFrameLevel()+40)
        editor:EnableMouse(true);C.Backdrop(editor,.025,.025,.03,1);W.TrackAddonWindow(editor)
        editor.title=C.Label(editor,"",18,-18,"GameFontNormalLarge")
        C.Label(editor,"Name",18,-56);editor.name=C.Input(editor,504,18,-76,160)
        C.Label(editor,"Reason (up to 160 characters)",18,-118);editor.reason=C.Input(editor,504,18,-138,160)
        editor.error=Text(editor,"",18,-172,504)
        editor.save=C.Button(editor,"Save personal entry",170,18,-210,function()
            local ok,message=W.EditPersonal(editor.name:GetText(),editor.reason:GetText(),false,editor.kind,editor.original)
            if ok then editor:Hide();Feedback(personal,ok,message) else C.Feedback(editor.error,message,"error") end
        end,true)
        C.Button(editor,"Cancel",104,418,-210,function() editor:Hide() end)
        C.Tooltip(editor.reason,"Personal reason","Saved only on your account. This reason is never sent to guild peers.")
        editor:SetScript("OnHide",function() editor.name:ClearFocus();editor.reason:ClearFocus() end)
        table.insert(UISpecialFrames,"WendigoGamingPersonalEditor");editor:Hide()
    end
    editor.kind,editor.original=kind,record and record.name or false
    editor.title:SetText((record and "Edit personal " or "Add personal ")..kind)
    editor.name:SetText(record and W.DisplayName(record.name,kind) or "")
    editor.reason:SetText(record and record.reason or "");editor.error:SetText("")
    editor:Show();editor.name:SetFocus()
end
function P.Build(parent,overview)
    personal=Make(parent,"WendigoGamingPersonalBlacklist","Personal blacklist");personal.kind="player"
    personal.filter=C.Button(personal,"Players",120,0,-26,function()
        C.Pick(personal.filter,{{"player","Players"},{"guild","Guilds"}},personal.kind,function(kind,label)
            personal.kind,personal.offset=kind,0;personal.filter:SetText(label);P.Refresh()
        end)
    end);C.Dropdown(personal.filter)
    personal.search=C.Input(personal,430,136,-26,160)
    C.Search(personal.search,"Search your personal list...","Search player or guild names and reasons in your personal blacklist.")
    personal.search:SetScript("OnTextChanged",function() personal.offset=0;P.Refresh() end)
    personal.add=C.Button(personal,"Add personal player",210,582,-26,function() OpenEditor(personal.kind) end,true)
    Text(personal.list,"NAME",10,-8,225)
    local pane=CreateFrame("Frame",nil,personal);pane:SetSize(434,476);pane:SetPoint("TOPLEFT",364,-76)
    personal.directory=pane;personal.selected=false
    C.Divider(pane,0,0,1,476)
    pane.title=C.DirectoryLabel(pane,"",22,-12,398,"GameFontNormalLarge")
    pane.date=Text(pane,"",22,-50,398)
    C.Label(pane,"Reason",22,-112)
    pane.reason=C.DirectoryLabel(pane,"",22,-142,398);pane.reason:SetHeight(112);pane.reason:SetWordWrap(true);pane.reason:SetJustifyV("TOP")
    C.Button(pane,"Edit entry",132,22,-276,function()
        if pane.entry then OpenEditor(pane.entry.kind,pane.entry) end
    end)
    C.Button(pane,"Remove entry",134,168,-276,function()
        local r=pane.entry
        if r then local ok,message=W.EditPersonal(r.name,"",true,r.kind);Feedback(personal,ok,message) end
    end)
    for _,row in ipairs(personal.rows) do
        row.name=Text(row,"",8,-10,165);row.reason=Text(row,"",8,-10,165);row.reason:Hide()
        row.edit=C.Button(row,"Edit",52,176,-4,function() if row.record then OpenEditor(row.record.kind,row.record) end end)
        row.remove=C.Button(row,"Remove",80,232,-4,function()
            if row.record then local ok,message=W.EditPersonal(row.record.name,"",true,row.record.kind);Feedback(personal,ok,message) end
        end)
        row:SetScript("OnClick",function()
            if row.record then personal.selected=row.record.name;P.Refresh() end
        end)
        C.Tooltip(row,function() return row.record and W.DisplayName(row.record.name,row.record.kind) or "" end,function()
            local record=row.record
            return record and ((record.reason~="" and record.reason or "No reason recorded").."\nPersonal blacklist | Updated "..date("%H:%M %d/%m/%y",record.updatedAt)) or ""
        end)
    end
    killed=CreateFrame("Frame","WendigoGamingRecentAttackers",overview,"BackdropTemplate")
    killed:SetPoint("TOPLEFT",0,-448);killed:SetSize(802,136);C.Backdrop(killed,0,0,0,.8);killed.offset=0;killed.rows={}
    C.Label(killed,"RECENTLY KILLED ME",16,-12,"GameFontNormal")
    killed.search=C.Input(killed,358,428,-6,160)
    C.Search(killed.search,"Search your attackers...","Private to this character. Search the latest 100 confirmed player killing blows by attacker or guild.")
    killed.search:SetScript("OnTextChanged",function() killed.offset=0;P.Refresh() end)
    killed.list=CreateFrame("Frame",nil,killed);killed.list:SetPoint("TOPLEFT",4,-36);killed.list:SetSize(794,76)
    killed.scroll=CreateFrame("Slider","WendigoGamingRecentAttackersScroll",killed.list,"UIPanelScrollBarTemplate")
    killed.scroll:SetPoint("TOPRIGHT",-3,-18);killed.scroll:SetPoint("BOTTOMRIGHT",-3,18);killed.scroll:SetWidth(16)
    killed.scroll:SetOrientation("VERTICAL");killed.scroll:SetValueStep(1);killed.scroll:SetObeyStepOnDrag(true)
    killed.scroll:SetScript("OnValueChanged",function(self,value) if not self.syncing then killed.offset=math.floor(value+.5);P.Refresh() end end)
    local function Wheel(_,delta) killed.scroll:SetValue(killed.offset-delta) end
    killed.list:EnableMouseWheel(true);killed.list:SetScript("OnMouseWheel",Wheel)
    for i=1,2 do
        local row=CreateFrame("Frame",nil,killed.list,"BackdropTemplate");row:SetPoint("TOPLEFT",0,-(i-1)*38);row:SetSize(314,34)
        row.flatSurface=true;C.Backdrop(row,.035,.035,.04,i%2==0 and .7 or .35);row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",Wheel)
        killed.rows[i]=row
    end
    killed.empty=Text(killed.list,"",12,-14,742);killed.empty:SetWordWrap(true)
    killed.notice=Text(killed,"",16,-116,770)
    for _,row in ipairs(killed.rows) do
        row.name=Text(row,"",8,-3,266);row.guild=Text(row,"",8,-19,266);row.date=Text(row,"",284,-10,160)
        row.personal=C.Button(row,"Personal blacklist",148,450,-4,function()
            if row.record then local ok,message=W.AddRecentAttacker(row.record.sequence,"personal",row.owner);Feedback(killed,ok,message) end
        end,true)
        row.guildAdd=C.Button(row,"Guild blacklist",156,606,-4,function()
            if row.record then local ok,message=W.AddRecentAttacker(row.record.sequence,"guild",row.owner);Feedback(killed,ok,message) end
        end)
        C.Tooltip(row.personal,"Add to personal blacklist","Add this player with the death date as its reason. This entry stays on your account.")
        C.Tooltip(row.guildAdd,"Add player to guild blacklist","Add this player to the shared guild player blacklist. Available to Warchief, Chieftain and High Overlord.")
        row.suggest=C.Button(row,"Suggest to guild",156,606,-4,function()
            if row.record and row.owner==W.player then W.ShowBlacklistSuggestion(row.record.killer,"player","Killed "..W.DisplayName(W.player).." on "..date("%d/%m/%y",row.record.timestamp)..".") end
        end)
        C.Tooltip(row.suggest,"Suggest for guild blacklist","Prefill a suggestion with this player and the recorded death date. A guild blacklist editor must approve it.")
    end
    personal:SetScript("OnHide",function() if editor then editor:Hide() end;personal.search:ClearFocus();C.HideMenu() end)
    killed:SetScript("OnHide",function() killed.search:ClearFocus() end)
end
function P.Refresh()
    if not personal then return end
    if personal:IsShown() then
        local data=W.PersonalList(personal.kind,personal.search:GetText());Range(personal,data)
        local pane=personal.directory
        local entry=data[personal.offset+1]
        for _,r in ipairs(data) do if r.name==personal.selected then entry=r;break end end
        pane.entry=entry;pane:SetShown(entry~=nil)
        if entry then
            personal.selected=entry.name
            pane.title:SetText(W.DisplayName(entry.name,entry.kind))
            pane.date:SetText("Updated "..C.DateText(entry.updatedAt))
            pane.reason:SetText(entry.reason~="" and entry.reason or "No reason recorded")
        end
        personal.add:SetText("Add personal "..personal.kind)
        personal.empty:SetText(#data==0 and "No personal entries. Add a name above or use Recently killed me on Overview." or "")
        for i,row in ipairs(personal.rows) do
            local record=data[personal.offset+i];row.record=record;row:SetShown(record~=nil)
            if record then C.DirectoryRow(row,entry==record);row.name:SetText(W.DisplayName(record.name,record.kind));row.reason:SetText(record.reason~="" and record.reason or "No reason recorded") end
        end
    end
    if killed:IsShown() then
        local data=W.RecentAttackers(killed.search:GetText());Range(killed,data)
        killed.empty:SetText(#data==0 and "No recent player killing blows recorded. Deaths appear here when the client provides a readable death recap." or "")
        for i,row in ipairs(killed.rows) do
            local record=data[killed.offset+i];row.record=record;row.owner=W.player;row:SetShown(record~=nil)
            if record then
                row.name:SetText(W.DisplayName(record.killer));row.guild:SetText(record.guild~="" and W.DisplayName(record.guild,"guild") or "Guild not observed")
                row.date:SetText(date("%H:%M %d/%m/%y",record.timestamp))
                local listed=W.FindPersonal(record.killer)~=nil
                row.personal:SetText(listed and "On personal list" or "Personal blacklist");row.personal:SetEnabled(not listed)
                local shared=W.Find(record.killer)~=nil;row.guildAdd:SetText(shared and "On guild list" or "Guild blacklist")
                row.guildAdd:SetShown(W.CanEdit());row.guildAdd:SetEnabled(W.CanEdit() and not shared)
                local canSuggest=W.data~=nil and W.roster[W.player]~=nil and not W.CanEdit()
                row.suggest:SetShown(canSuggest);row.suggest:SetEnabled(not shared)
                row.personal:SetWidth((W.CanEdit() or canSuggest) and 148 or 312)
            end
        end
    end
end
function P.Show(tab)
    personal:SetShown(tab=="personal");killed:SetShown(tab=="dashboard")
    P.Refresh()
end
function P.Hide()
    if editor then editor:Hide() end
    if personal then personal:Hide();killed:Hide() end
end
