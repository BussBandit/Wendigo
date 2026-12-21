local _,W=...
W.MAX_SUGGESTIONS=2000
local function Int(n,a,b) return type(n)=="number" and n==math.floor(n) and n>=a and n<=b end
local function Member(n) return type(n)=="string" and W.Normalize(n)==n end
local function Identity(id)
    if type(id)~="string" or #id>145 then return end
    local member,stamp,serial=id:match("^([^:]+):(%d+):(%d+)$")
    stamp,serial=tonumber(stamp),tonumber(serial)
    if Member(member) and Int(stamp,1,GetServerTime()+300) and Int(serial,1,1099511627776) then return member,stamp end
end
local function Store()
    if not W.data then return end
    for _,key in ipairs({"blacklistSuggestions","suggestionReviews"}) do
        if type(W.data[key])~="table" then W.data[key]={} end
    end
    return W.data
end
local function Count(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function Changed()
    if W.receivingSync then W.SyncRefresh("suggestions");return end
    if W.RefreshSuggestions then W.RefreshSuggestions() end
    if W.RefreshUI then W.RefreshUI() end
end
function W.ValidSuggestion(r)
    if type(r)~="table" then return false end
    local member,stamp=Identity(r.id)
    if not member or member~=r.member or r.createdAt~=stamp or (r.kind~="player" and r.kind~="guild")
        or type(r.name)~="string" or type(r.reason)~="string" or #r.reason<1 or #r.reason>160 or W.Clean(r.reason,160)~=r.reason then return false end
    local normalized
    if r.kind=="guild" then normalized=W.NormalizeGuild(r.name) else normalized=W.Normalize(r.name) end
    return normalized==r.name
end
function W.ValidSuggestionReview(r)
    if type(r)~="table" then return false end
    local _,stamp=Identity(r.id)
    return stamp~=nil and Member(r.actor) and type(r.rank)=="string" and #r.rank<=40 and W.AllowedRank(r.rank)
        and W.Clean(r.rank,40)==r.rank and (r.decision=="approved" or r.decision=="declined")
        and Int(r.updatedAt,stamp,GetServerTime()+300) and Int(r.revision,1,1099511627776)
end
function W.MergeSuggestion(r)
    local data=Store()
    if not data or not W.ValidSuggestion(r) or data.blacklistSuggestions[r.id] then return false end
    if (W.SyncCount("blacklistSuggestions") or Count(data.blacklistSuggestions))>=W.MAX_SUGGESTIONS then return W.SyncFull("blacklistSuggestions") end
    data.blacklistSuggestions[r.id]=r;W.SyncChanged("blacklistSuggestions",r.id);Changed();return true
end
function W.MergeSuggestionReview(r)
    local data=Store();if not data or not W.ValidSuggestionReview(r) then return false end
    local old=data.suggestionReviews[r.id]
    if old then
         
         
        if old.decision~=r.decision then if old.decision=="approved" then return false end
        elseif old.revision>r.revision or old.revision==r.revision and old.actor>=r.actor then return false end
    end
    if not old and (W.SyncCount("suggestionReviews") or Count(data.suggestionReviews))>=W.MAX_SUGGESTIONS then return W.SyncFull("suggestionReviews") end
    data.suggestionReviews[r.id]=r;W.SyncChanged("suggestionReviews",r.id);data.clock=math.max(data.clock or 0,r.revision);Changed();return true
end
function W.RecoverSuggestionStore(source)
    if type(source)~="table" or source==W.data then return end
    if Int(source.suggestionSerial,0,1099511627776) then
        W.data.suggestionSerial=math.max(tonumber(W.data.suggestionSerial) or 0,source.suggestionSerial)
    end
    for _,entry in ipairs({{"blacklistSuggestions",W.MergeSuggestion},{"suggestionReviews",W.MergeSuggestionReview}}) do
        if type(source[entry[1]])=="table" then for _,r in pairs(source[entry[1]]) do entry[2](r) end end
    end
end
function W.SuggestionReview(id) local data=Store();return data and data.suggestionReviews[id] end
function W.SuggestionList()
    local list={};local data=Store()
    for _,r in pairs(data and data.blacklistSuggestions or {}) do if W.ValidSuggestion(r) then list[#list+1]=r end end
    table.sort(list,function(a,b) return a.id<b.id end);return list
end
function W.SuggestionReviewList()
    local list={};local data=Store()
    for _,r in pairs(data and data.suggestionReviews or {}) do if W.ValidSuggestionReview(r) then list[#list+1]=r end end
    table.sort(list,function(a,b) return a.id<b.id end);return list
end
function W.FilterSuggestions(reviewed)
    local list={}
    for _,r in ipairs(W.SuggestionList()) do
        if (W.CanEdit() or r.member==W.player) and (W.SuggestionReview(r.id)~=nil)==(reviewed==true) then list[#list+1]=r end
    end
    table.sort(list,function(a,b) if a.createdAt~=b.createdAt then return a.createdAt>b.createdAt end;return a.id>b.id end)
    return list
end
function W.SubmitSuggestion(name,reason,kind,expectedGuild)
    local data=Store()
    if not data or not W.roster[W.player] or expectedGuild~=W.guildKey then return false,"Your guild roster is unavailable or changed." end
    kind=kind or "player"
    if kind~="player" and kind~="guild" then return false,"Choose a player or guild." end
    if kind=="guild" then name=W.NormalizeGuild(name) else name=W.Normalize(name) end
    reason=W.Clean(type(reason)=="string" and reason or "",160)
    if not name or reason=="" then return false,"Enter a valid name and a reason." end
    if W.Find(name,kind) then return false,"That entry is already on the guild blacklist." end
    local pending=0
    for _,r in ipairs(W.SuggestionList()) do
        if r.member==W.player and not W.SuggestionReview(r.id) then
            pending=pending+1
            if r.kind==kind and r.name==name then return false,"You already have a pending suggestion for that entry." end
        end
    end
    if pending>=20 then return false,"You already have 20 suggestions awaiting review." end
    data.suggestionSerial=math.max(tonumber(data.suggestionSerial) or 0,0)+1
    local stamp=GetServerTime()
    local r={id=W.player..":"..stamp..":"..data.suggestionSerial,member=W.player,name=name,kind=kind,reason=reason,createdAt=stamp}
    if not W.MergeSuggestion(r) then return false,"The suggestion inbox is full or the entry could not be saved." end
    W.BroadcastSuggestion(r)
    return true,"Suggestion submitted for guild review."
end
function W.ReviewSuggestion(id,decision,expectedGuild)
    local data=Store()
    if not data or expectedGuild~=W.guildKey or not W.CanEdit() then return false,"Only Warchief, Chieftain and High Overlord can review suggestions." end
    local suggestion=data.blacklistSuggestions[id]
    if not suggestion or W.SuggestionReview(id) then return false,"This suggestion has already been reviewed or is unavailable." end
    if decision~="approved" and decision~="declined" then return false,"Choose approve or decline." end
    if Count(data.suggestionReviews)>=W.MAX_SUGGESTIONS then return false,"Suggestion review storage is full." end
    if decision=="approved" and not W.Find(suggestion.name,suggestion.kind) then
        if not W.Edit(suggestion.name,suggestion.reason,false,suggestion.kind) then return false,"The blacklist entry could not be saved." end
    end
    local review={id=id,actor=W.player,rank=W.roster[W.player].rank,decision=decision,updatedAt=GetServerTime(),revision=(data.clock or 0)+1}
    if not W.MergeSuggestionReview(review) then return false,"The review could not be saved." end
    W.BroadcastSuggestionReview(review)
    return true,decision=="approved" and "Suggestion approved." or "Suggestion declined."
end
function W.PruneSuggestions()
    local data=Store();if not data then return end
    for _,entry in ipairs({{"blacklistSuggestions",W.ValidSuggestion},{"suggestionReviews",W.ValidSuggestionReview}}) do
        for id,r in pairs(data[entry[1]]) do if not entry[2](r) or id~=r.id then data[entry[1]][id]=nil;W.SyncChanged(entry[1],id) end end
    end
end
local function Escape(v) return tostring(v):gsub("%%","%%25"):gsub("|","%%7C") end
local function Split(text)
    local fields={};for value in (text.."|"):gmatch("(.-)|") do fields[#fields+1]=value:gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end) end;return fields
end
function W.SerializeSuggestion(r) return table.concat({Escape(r.id),Escape(r.member),Escape(r.name),r.kind,Escape(r.reason),r.createdAt},"|") end
function W.DeserializeSuggestion(text)
    if type(text)~="string" or #text>1800 then return end
    local f=Split(text);if #f~=6 then return end
    local r={id=f[1],member=f[2],name=f[3],kind=f[4],reason=f[5],createdAt=tonumber(f[6])}
    if W.ValidSuggestion(r) then return r end
end
function W.SerializeSuggestionReview(r) return table.concat({Escape(r.id),Escape(r.actor),Escape(r.rank),r.decision,r.updatedAt,r.revision},"|") end
function W.DeserializeSuggestionReview(text)
    if type(text)~="string" or #text>600 then return end
    local f=Split(text);if #f~=6 then return end
    local r={id=f[1],actor=f[2],rank=f[3],decision=f[4],updatedAt=tonumber(f[5]),revision=tonumber(f[6])}
    if W.ValidSuggestionReview(r) then return r end
end
