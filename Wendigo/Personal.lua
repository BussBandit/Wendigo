local _,W=...
 
W.MAX_PERSONAL_RECORDS=2000
W.MAX_PERSONAL_DEATHS=100
local function Store()
    if not WendigoGamingDB then return end
    if type(WendigoGamingDB.personalBlacklist)~="table" then WendigoGamingDB.personalBlacklist={} end
    local store=WendigoGamingDB.personalBlacklist
    if type(store.records)~="table" then store.records={} end
    return store
end
local function History()
    if not WendigoGamingDB or not W.player then return end
    if type(WendigoGamingDB.personalDeaths)~="table" then WendigoGamingDB.personalDeaths={} end
    local histories=WendigoGamingDB.personalDeaths
    if type(histories[W.player])~="table" then histories[W.player]={sequence=0,entries={}} end
    local history=histories[W.player]
    if type(history.entries)~="table" then history.entries={} end
    if type(history.sequence)~="number" or history.sequence<0 or history.sequence%1~=0 then history.sequence=0 end
    return history
end
local function ValidEntry(record)
    if type(record)~="table" or record.scope~="personal" or (record.kind~="player" and record.kind~="guild") then return false end
    local name=record.kind=="guild" and W.NormalizeGuild(record.name) or W.Normalize(record.name)
    return name~=nil and name==record.name and type(record.reason)=="string" and W.Clean(record.reason,160)==record.reason
        and #record.reason<=160 and type(record.updatedAt)=="number" and record.updatedAt>0
end
function W.FindPersonal(name,kind)
    local store=Store();kind=kind or "player"
    name=kind=="guild" and W.NormalizeGuild(name) or W.Normalize(name)
    local record=store and name and store.records[W.RecordKey(name,kind)]
    if ValidEntry(record) then return record end
end
function W.PersonalList(kind,query)
    local store=Store();local list={};query=string.lower(query or "")
    for _,record in pairs(store and store.records or {}) do
        if ValidEntry(record) and (not kind or record.kind==kind)
            and (query=="" or string.lower(W.DisplayName(record.name,record.kind).." "..record.reason):find(query,1,true)) then list[#list+1]=record end
    end
    table.sort(list,function(a,b) return a.name<b.name end);return list
end
local removed
function W.UndoPersonalRemoval()
    local store=Store()
    if not removed or not store or removed.store~=store or not ValidEntry(removed.record) then
        return false,"Nothing to restore."
    end
    if store.records[removed.key] then return false,"An entry with this name already exists." end
    if #W.PersonalList()>=W.MAX_PERSONAL_RECORDS then return false,"Your personal blacklist is full." end
    local restored=removed.record
    store.records[removed.key]=restored
    removed=nil
    W.Notify()
    return true,"Restored the original entry.",restored
end
function W.EditPersonal(name,reason,deleted,kind,original)
    kind=kind or "player"
    if kind~="player" and kind~="guild" then return false,"Choose a player or guild." end
    name=kind=="guild" and W.NormalizeGuild(name) or W.Normalize(name)
    local store=Store()
    if not store or not W.player or not name then return false,"Enter a valid "..kind.." name." end
    local key=W.RecordKey(name,kind);local originalKey=original and W.RecordKey(original,kind) or key
    local old=store.records[originalKey]
    if deleted then
        if not old then return false,"That entry is no longer on your personal list." end
        removed={key=originalKey,store=store,record=old}
        store.records[originalKey]=nil
    else
        if original and not old then return false,"That entry is no longer on your personal list." end
        if originalKey~=key and store.records[key] then return false,"That name is already on your personal list." end
        if not old and #W.PersonalList()>=W.MAX_PERSONAL_RECORDS then return false,"Your personal blacklist is full." end
        local stamp=GetServerTime()
        local record={name=name,kind=kind,reason=W.Clean(reason or "",160),scope="personal",rank="Personal",
            actor=W.player,createdBy=old and old.createdBy or W.player,createdAt=old and old.createdAt or stamp,updatedAt=stamp}
        if not ValidEntry(record) then return false,"Could not validate this entry." end
        store.records[originalKey]=nil;store.records[key]=record
    end
    W.Notify();return true,deleted and "Removed from your personal blacklist." or "Saved to your personal blacklist."
end
function W.DetectionMatch(name,guild)
    if not W.ModuleEnabled("blacklist") then return end
    return (name and (W.Find(name) or W.FindPersonal(name)))
        or (guild and (W.Find(guild,"guild") or W.FindPersonal(guild,"guild")))
end
function W.RecentAttackers(query)
    local history=History();local list={};query=string.lower(query or "")
    for _,record in pairs(history and history.entries or {}) do
        if type(record)=="table" and type(record.killer)=="string" and W.Normalize(record.killer)==record.killer and type(record.timestamp)=="number"
            and type(record.sequence)=="number" and type(record.fingerprint)=="string"
            and (query=="" or string.lower(W.DisplayName(record.killer).." "..W.DisplayName(record.guild,"guild")):find(query,1,true)) then list[#list+1]=record end
    end
    table.sort(list,function(a,b) return a.timestamp~=b.timestamp and a.timestamp>b.timestamp or a.timestamp==b.timestamp and a.sequence>b.sequence end)
    return list
end
function W.GroupedAttackers(query)
    local groups,byName={},{}
    for _,entry in ipairs(W.RecentAttackers(query)) do
        local group=byName[entry.killer]
        if not group then
            group={killer=entry.killer,sequence=entry.sequence,timestamp=entry.timestamp,guild=entry.guild,events={}}
            byName[entry.killer]=group
            groups[#groups+1]=group
        end
        group.events[#group.events+1]=entry
    end
    return groups
end
function W.RecordPersonalDeath(identity,timestamp,fingerprint)
    if type(identity)~="table" or not W.IsPublic(identity.name) or W.Normalize(identity.name)~=identity.name
        or not identity.name or identity.name==W.player or type(timestamp)~="number" or timestamp<1 or timestamp%1~=0
        or timestamp>GetServerTime()+5 or not W.IsPublic(fingerprint) or type(fingerprint)~="string" or #fingerprint>180 then return false end
    local history=History();if not history then return false end
    for _,record in ipairs(W.RecentAttackers()) do if record.fingerprint==fingerprint then return false end end
    history.sequence=history.sequence+1
    local guild=identity.guild and W.NormalizeGuild(identity.guild) or ""
    history.entries[tostring(history.sequence)]={killer=identity.name,guild=guild or "",timestamp=timestamp,
        sequence=history.sequence,fingerprint=fingerprint,source="recap"}
    local recent=W.RecentAttackers()
    for i=W.MAX_PERSONAL_DEATHS+1,#recent do history.entries[tostring(recent[i].sequence)]=nil end
    if W.RefreshUI then W.RefreshUI() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    return true
end
function W.InitPersonal()
    local store=Store();if not store then return end
    for key,record in pairs(store.records) do
        if not ValidEntry(record) or key~=W.RecordKey(record.name,record.kind) then store.records[key]=nil end
    end
    History()
end
function W.AddRecentAttacker(sequence,scope,owner,customReason)
    if owner and owner~=W.player then return false,"Your character changed. Open the list again." end
    local record
    for _,entry in ipairs(W.RecentAttackers()) do if entry.sequence==sequence then record=entry;break end end
    if not record then return false,"That recent attacker is no longer available." end
    local reason="Killed "..W.DisplayName(W.player).." on "..W.DisplayDate("%d/%m/%y %H:%M",record.timestamp).."."
    if scope=="personal" then
        if W.FindPersonal(record.killer) then return false,"Already on your personal blacklist." end
        if type(customReason)=="string" and customReason:find("%S") then reason=customReason end
        return W.EditPersonal(record.killer,reason,false)
    elseif scope=="guild" then
        if not W.CanEdit() then return false,"Only Warchief, Chieftain and High Overlord can edit the guild blacklist." end
        if W.Find(record.killer) then return false,"Already on the guild's player blacklist." end
        local ok=W.Edit(record.killer,reason,false)
        return ok,ok and "Added to the shared guild blacklist." or "Could not add this player to the guild blacklist."
    end
    return false,"Choose personal or guild blacklist."
end
