local _,W=...
local C,T=W.UIComponents,W.Theme
local P={};W.PersonalUI=P
local personal,killed,editor,encounters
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
    local capacity=panel==killed and killed.capacity or #panel.rows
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
local function RemovePersonal(r)
    if not r or W.FindPersonal(r.name,r.kind)~=r then return end
    local ok,message=W.EditPersonal(r.name,"",true,r.kind)
    if ok then
        personal.undo:Show()
        message="Removed "..W.DisplayName(r.name,r.kind).." from your personal list."
    end
    Feedback(personal,ok,message)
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
    personal.search:HookScript("OnTextChanged",function() personal.offset=0;P.Refresh() end)
    personal.add=C.Button(personal,"Add personal player",210,582,-26,function() OpenEditor(personal.kind) end,true)
    Text(personal.list,"NAME",10,-8,225)
    local pane=CreateFrame("Frame",nil,personal);pane:SetSize(434,476);pane:SetPoint("TOPLEFT",364,-76)
    personal.directory=pane;personal.selected=false
    C.Divider(pane,0,0,1,476)
    pane.title=C.DirectoryLabel(pane,"",22,-12,398,"GameFontNormalLarge")
    pane.date=Text(pane,"",22,-50,398)
    C.Label(pane,"Reason",22,-82)
    pane.reason=C.DirectoryLabel(pane,"",22,-106,398);pane.reason:SetHeight(112);pane.reason:SetWordWrap(true);pane.reason:SetJustifyV("TOP")
    pane.edit=C.Button(pane,"Edit entry",132,22,-154,function()
        if pane.entry then OpenEditor(pane.entry.kind,pane.entry) end
    end)
    pane.remove=C.Button(pane,"Remove entry",134,168,-154,function()
        local r=pane.entry
        RemovePersonal(r)
    end)
    personal.notice:SetWidth(666)
    personal.undo=C.Button(personal,"Undo",106,686,-558,function(self)
        local ok,message,record=W.UndoPersonalRemoval()
        if ok then
            self:Hide()
            personal.kind,personal.selected=record.kind,record.name
            personal.filter:SetText(record.kind=="guild" and "Guilds" or "Players")
            personal.search:SetText("")
            for i,r in ipairs(W.PersonalList(record.kind)) do
                if r==record then personal.offset=i-1;break end
            end
            P.Refresh()
        end
        Feedback(personal,ok,message)
    end)
    personal.undo:Hide()
    for _,row in ipairs(personal.rows) do
        row.name=Text(row,"",8,-10,292)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(_,button)
            if button=="RightButton" and row.record then
                local r=row.record
                W.OpenPlayerActions(row,{
                    {function() if W.FindPersonal(r.name,r.kind)==r then OpenEditor(r.kind,r) end end,"Edit entry"},
                    {function() RemovePersonal(r) end,"Remove from personal list"},
                })
                return
            end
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
    killed.search:HookScript("OnTextChanged",function() killed.offset=0;P.Refresh() end)
    killed.list=CreateFrame("Frame",nil,killed);killed.list:SetPoint("TOPLEFT",4,-36);killed.list:SetSize(794,76)
    killed.scroll=CreateFrame("Slider","WendigoGamingRecentAttackersScroll",killed.list,"UIPanelScrollBarTemplate")
    killed.scroll:SetPoint("TOPRIGHT",-3,-18);killed.scroll:SetPoint("BOTTOMRIGHT",-3,18);killed.scroll:SetWidth(16)
    killed.scroll:SetOrientation("VERTICAL");killed.scroll:SetValueStep(1);killed.scroll:SetObeyStepOnDrag(true)
    killed.scroll:SetScript("OnValueChanged",function(self,value) if not self.syncing then killed.offset=math.floor(value+.5);P.Refresh() end end)
    local function Wheel(_,delta) killed.scroll:SetValue(killed.offset-delta) end
    killed.list:EnableMouseWheel(true);killed.list:SetScript("OnMouseWheel",Wheel)
    killed.capacity=2
    for i=1,6 do
        local row=CreateFrame("Frame",nil,killed.list,"BackdropTemplate");row:SetPoint("TOPLEFT",0,-(i-1)*38);row:SetSize(768,34)
        row.flatSurface=true;C.Backdrop(row,.035,.035,.04,i%2==0 and .7 or .35);row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",Wheel)
        killed.rows[i]=row
    end
    killed.empty=Text(killed.list,"",12,-14,742);killed.empty:SetWordWrap(true)
    killed.notice=Text(killed,"",16,-116,770)
    for _,row in ipairs(killed.rows) do
        row.name=C.DirectoryLabel(row,"",10,-2,242)
        row.guild=Text(row,"",10,-19,242)
        row.count=Text(row,"",260,-10,84)
        row.status=Text(row,"",352,-10,128);row.status:SetJustifyH("CENTER")
        row.date=Text(row,"",488,-10,160);row.date:SetJustifyH("RIGHT")
        C.Divider(row,10,-35,752,1)
        row.actions=C.Button(row,"Actions",100,662,-4,function()
            row:Actions()
        end)
        C.Dropdown(row.actions)
        row:EnableMouse(true)
        C.Tooltip(row,"Recent encounters",function()
            local lines={}
            for _,e in ipairs(row.record and row.record.events or {}) do
                lines[#lines+1]=date("%d/%m/%y  %H:%M",e.timestamp)..(e.guild~="" and "   "..W.DisplayName(e.guild,"guild") or "")
                if #lines>=10 then break end
            end
            return table.concat(lines,"\n").."\nClick for full history."
        end,nil,parent)
        function row:Actions()
            local r,owner,guild=self.record,self.owner,W.guildKey
            if not r or owner~=W.player then return end
            local function View() if owner==W.player then P.Encounters(r.killer) end end
            local choices={{View,"Encounter history"}}
            local old=W.FindPersonal(r.killer)
            if old then
                choices[#choices+1]={function() RemovePersonal(old);W.OpenPersonalList() end,"Remove from personal list"}
            else
                choices[#choices+1]={function() Feedback(killed,W.AddRecentAttacker(r.sequence,"personal",owner)) end,"Personal blacklist"}
            end
            if not W.Find(r.killer) then
                if W.CanEdit() then
                    choices[#choices+1]={function()
                        if guild==W.guildKey then Feedback(killed,W.AddRecentAttacker(r.sequence,"guild",owner)) end
                    end,"Guild blacklist"}
                elseif W.data and W.roster[owner] then
                    choices[#choices+1]={function()
                        if owner==W.player and guild==W.guildKey then
                            W.ShowBlacklistSuggestion(r.killer,"player","Killed "..W.DisplayName(owner).." on "..date("%d/%m/%y",r.timestamp)..".")
                        end
                    end,"Suggest to guild"}
                end
            end
            W.OpenPlayerActions(row.actions,choices)
        end
        row:SetScript("OnMouseUp",function(self,button)
            if button=="RightButton" then self:Actions()
            elseif self.record and self.owner==W.player then P.Encounters(self.record.killer) end
        end)
    end
    personal:SetScript("OnHide",function() if editor then editor:Hide() end;personal.search:ClearFocus();C.HideMenu() end)
    killed:SetScript("OnHide",function() killed.search:ClearFocus();C.HideMenu() end)
end
function P.FocusRecent()
    if killed then killed.search:SetText("");killed.offset=0;P.Refresh() end
end
function P.Encounters(name)
    local f=encounters
    if not f then
        f=CreateFrame("Frame","WendigoGamingEncounterHistory",killed,"BackdropTemplate")
        encounters=f;f:SetPoint("CENTER",killed:GetParent(),"CENTER");f:SetSize(400,410)
        f:SetFrameStrata("DIALOG");f:EnableMouse(true);C.Backdrop(f,.025,.025,.03,1);W.TrackAddonWindow(f)
        f.title=C.DirectoryLabel(f,"",18,-18,324,"GameFontNormalLarge")
        C.Button(f,"X",26,356,-12,function() f:Hide() end)
        f.rows={}
        for i=1,10 do
            local line=Text(f,"",18,-55-(i-1)*22,364)
            f.rows[i]=line
        end
        local function Scroll(delta)
            f.offset=math.max(0,math.min(f.offset+delta,math.max(0,#f.lines-10)))
            for i,line in ipairs(f.rows) do
                local value=f.lines[f.offset+i]
                line:SetShown(value~=nil);line:SetText(value or "")
            end
            f.previous:SetEnabled(f.offset>0);f.next:SetEnabled(f.offset+10<#f.lines)
            f.range:SetText((f.offset+1).." - "..math.min(#f.lines,f.offset+10).." of "..#f.lines)
        end
        f.range=Text(f,"",18,-290,160)
        f.previous=C.Button(f,"Previous",94,180,-281,function() Scroll(-10) end)
        f.next=C.Button(f,"Next",94,286,-281,function() Scroll(10) end)
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) Scroll(-d) end)
        f.reason=C.Input(f,364,18,-328,160)
        f.reason:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        f:SetScript("OnHide",function() f.reason:ClearFocus() end)
        f.add=C.Button(f,"Add to personal blacklist",226,156,-366,function()
            local ok,message=W.AddRecentAttacker(f.sequence,"personal",f.owner,f.reason:GetText())
            Feedback(killed,ok,message);f:Hide()
        end,true)
        C.Tooltip(f.reason,"Private reason","Edit this reason before adding the player to your personal blacklist.")
        f.update=Scroll
        killed:HookScript("OnHide",function() f:Hide() end)
        table.insert(UISpecialFrames,"WendigoGamingEncounterHistory")
    end
    f.lines={};f.offset=0;f.owner=W.player;f.sequence=false
    for _,r in ipairs(W.RecentAttackers()) do
        if r.killer==name and not f.sequence then
            f.sequence=r.sequence
            f.reason:SetText("Killed "..W.DisplayName(W.player).." on "..date("%d/%m/%y %H:%M",r.timestamp)..".")
        end
        if r.killer==name then f.lines[#f.lines+1]=date("%H:%M   %d %b %Y",r.timestamp)..(r.guild~="" and "     "..W.DisplayName(r.guild,"guild") or "") end
    end
    if #f.lines==0 then return end
    f.title:SetText(W.DisplayName(name).."  ("..#f.lines..")")
    local listed=W.FindPersonal(name)~=nil
    local paged=#f.lines>10
    f.range:SetShown(paged);f.previous:SetShown(paged);f.next:SetShown(paged)
    local top=paged and 328 or 64+#f.lines*22
    f.reason:ClearAllPoints();f.reason:SetPoint("TOPLEFT",18,-top)
    f.add:ClearAllPoints();f.add:SetPoint("TOPLEFT",156,-top-38)
    f.reason:SetShown(not listed);f.add:SetShown(not listed);f:SetHeight(top+(listed and 0 or 82))
    f.update(0);f:Show()
end
function P.ResizeAttackers(extra)
    if not killed then return end
    killed.capacity=math.min(#killed.rows,2+math.floor(extra/38))
    killed:ClearAllPoints();killed:SetPoint("TOPLEFT",0,-448+extra)
    killed:SetHeight(136+extra);killed.list:SetHeight(38*killed.capacity)
    killed.notice:ClearAllPoints();killed.notice:SetPoint("TOPLEFT",16,-116-extra)
    P.Refresh()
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
            pane.reason:SetHeight(0)
            pane.reason:SetText(entry.reason~="" and entry.reason or "No reason recorded")
            local h=math.min(294,math.max(24,tonumber((pane.reason:GetStringHeight())) or 24))
            pane.reason:SetHeight(h)
            pane.edit:ClearAllPoints();pane.edit:SetPoint("TOPLEFT",22,-126-h)
            pane.remove:ClearAllPoints();pane.remove:SetPoint("TOPLEFT",168,-126-h)
        end
        personal.add:SetText("Add personal "..personal.kind)
        personal.empty:SetText(#data==0 and "No personal entries. Add a name above or use Recently killed me on Overview." or "")
        for i,row in ipairs(personal.rows) do
            local record=data[personal.offset+i];row.record=record;row:SetShown(record~=nil)
            if record then C.DirectoryRow(row,entry==record);row.name:SetText(W.DisplayName(record.name,record.kind)) end
        end
    end
    if killed:IsShown() then
        local data=W.GroupedAttackers(killed.search:GetText());Range(killed,data)
        killed.empty:SetText(#data==0 and (killed.search:GetText()~="" and "No attackers match your search."
            or "No recent player killing blows recorded. Deaths appear here when the client provides a readable death recap.") or "")
        for i,row in ipairs(killed.rows) do
            local record=i<=killed.capacity and data[killed.offset+i] or nil;row.record=record;row.owner=W.player;row:SetShown(record~=nil)
            if record then
                local hasGuild=record.guild~=""
                row.name:ClearAllPoints();row.name:SetPoint("TOPLEFT",10,hasGuild and -2 or -9)
                row.name:SetText(W.DisplayName(record.killer));row.guild:SetText(hasGuild and W.DisplayName(record.guild,"guild") or "")
                row.count:SetText(#record.events==1 and "1 death" or #record.events.." deaths")
                row.date:SetText(date("%d %b %Y   %H:%M",record.timestamp))
                local listed=W.FindPersonal(record.killer)~=nil
                local shared=W.Find(record.killer)~=nil
                row.status:SetText(listed and shared and "Personal + guild" or listed and "On personal list" or shared and "On guild list" or "")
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
