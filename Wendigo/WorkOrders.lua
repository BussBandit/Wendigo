local _, W = ...
 
 
W.MAX_WORK_ORDERS, W.MAX_WORK_CLAIMS = 2000, 8000
W.WorkProfessions = {
    {171, "Alchemy"}, {164, "Blacksmithing"}, {333, "Enchanting"},
    {202, "Engineering"}, {165, "Leatherworking"}, {197, "Tailoring"},
    {185, "Cooking"}, {129, "First Aid"}, {186, "Mining"}, {755, "Jewelcrafting"}, {773, "Inscription"},
}
local professions, urgency = {}, {low = 1, normal = 2, high = 3, urgent = 4}
for _, info in ipairs(W.WorkProfessions) do professions[info[1]] = info[2] end
local DAY, RETAIN = 86400, 30 * 86400
local notified, scanQueued = {}, false
local learnedRecently={}
local claimIndex, indexedData = nil, nil
local function Now() return GetServerTime() end
local function Int(n, min, max) return type(n) == "number" and n == math.floor(n) and n >= min and n <= max end
local function Text(s, limit, empty)
    return type(s) == "string" and #s <= limit and (empty or #s > 0) and W.Clean(s, limit) == s
end
local function Member(s) return type(s) == "string" and W.Normalize(s) == s end
local function State()
    if not W.data then return end
    W.data.workOrders = W.data.workOrders or {}
    W.data.workClaims = W.data.workClaims or {}
    return W.data
end
local function Identity(id)
    if type(id) ~= "string" or #id > 145 then return end
    local owner, created, nonce = id:match("^([^:]+):(%d+):(%d+)$")
    created, nonce = tonumber(created), tonumber(nonce)
    if not Member(owner) or not Int(created, Now() - RETAIN, Now() + 300) or not Int(nonce, 1, 1099511627776) then return end
    return owner, created
end
local function Revision() return (W.data.clock or 0) + 1 end
local function Copy(t) local out = {}; for k,v in pairs(t) do out[k] = v end; return out end
local function Count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
function W.WorkProfessionName(id) return professions[id] or "Unknown profession" end
function W.WorkOrderVisible(r)
    return r and (not r.recipient or r.recipient=="" or r.owner==W.player or r.recipient==W.player)
end

function W.ValidWorkOrder(r)
    if type(r) ~= "table" then return false end
    local owner, stamp = Identity(r.id)
    return owner ~= nil and owner == r.owner and stamp == r.createdAt and professions[r.professionID] ~= nil
        and (r.kind == "craft" or r.kind == "enchant") and Text(r.title, 120)
        and Text(r.notes, 240, true) and Int(r.recipeID, 0, 100000000) and Int(r.itemID, 0, 100000000)
        and Int(r.quantity, 1, 200) and Int(r.tipCopper, 0, 1000000000) and type(r.materials) == "boolean"
        and urgency[r.urgency] ~= nil and Int(r.expiresAt, r.createdAt + 3600, r.createdAt + 7 * DAY)
        and Int(r.updatedAt, r.createdAt, Now() + 300) and Int(r.revision, 1, 1099511627776)
        and Int(r.generation, 1, 1000000) and (r.status == "open" or r.status == "completed" or r.status == "cancelled")
        and (r.recipient==nil or r.recipient=="" or Member(r.recipient))
        and ((r.status == "completed" and Member(r.completedFor))
            or (r.status ~= "completed" and r.completedFor == ""))
end

function W.ValidWorkClaim(r)
    if type(r) ~= "table" then return false end
    local owner, stamp = Identity(r.orderID)
    return owner ~= nil and Member(r.member) and professions[r.professionID] ~= nil
        and Int(r.generation, 1, 1000000) and Int(r.revision, 1, 1099511627776)
        and type(r.active) == "boolean" and type(r.ready) == "boolean" and (r.active or not r.ready)
        and Int(r.claimedAt, stamp, stamp + 7 * DAY) and Int(r.updatedAt, r.claimedAt, Now() + 300)
end

function W.PruneWorkOrders()
    local data = State(); if not data then return end
    for id, r in pairs(data.workOrders) do if not W.ValidWorkOrder(r) then data.workOrders[id] = nil;W.SyncChanged("workOrders",id) end end
    for key, r in pairs(data.workClaims) do if not W.ValidWorkClaim(r) then data.workClaims[key] = nil; claimIndex = nil;W.SyncChanged("workClaims",key) end end
end
local function List(field)
    W.PruneWorkOrders()
    local list, data = {}, State()
    if data then for _, r in pairs(data[field]) do list[#list + 1] = r end end
    table.sort(list, function(a,b)
        local ak, bk = a.id or (a.orderID .. "|" .. a.member), b.id or (b.orderID .. "|" .. b.member)
        return ak < bk
    end)
    return list
end
function W.WorkOrderList() return List("workOrders") end
function W.WorkClaimList() return List("workClaims") end
function W.PublicWorkOrderList()
    local list={}; for _,r in ipairs(W.WorkOrderList()) do if not r.recipient or r.recipient=="" then list[#list+1]=r end end; return list
end
function W.PublicWorkClaimList()
    local list={}
    for _,r in ipairs(W.WorkClaimList()) do
        local order=W.data.workOrders[r.orderID]
        if order and (not order.recipient or order.recipient=="") then list[#list+1]=r end
    end
    return list
end

function W.WorkOrderView(order)
    if type(order) == "string" then order = State() and W.data.workOrders[order] end
    if not order then return end
    if order.status ~= "open" then return order.status, order.completedFor ~= "" and order.completedFor or nil end
    if order.expiresAt <= Now() then return "expired" end
    if not claimIndex or indexedData ~= W.data then
        claimIndex, indexedData = {}, W.data
        for _, r in pairs(W.data.workClaims) do
            claimIndex[r.orderID] = claimIndex[r.orderID] or {}
            table.insert(claimIndex[r.orderID],r)
        end
    end
    local best
    for _, r in ipairs(claimIndex[order.id] or {}) do
        if r.orderID == order.id and r.active and r.generation == order.generation and r.professionID == order.professionID
            and r.claimedAt >= order.createdAt and r.claimedAt < order.expiresAt
            and (not best or r.claimedAt < best.claimedAt or (r.claimedAt == best.claimedAt and r.member < best.member)) then best = r end
    end
    return best and (best.ready and "ready" or "accepted") or "open", best and best.member, best
end
function W.WorkOrderActive(order)
    local status = W.WorkOrderView(order)
    return status == "open" or status == "accepted" or status == "ready"
end

local function Changed(order, oldStatus, oldMember, live, isNew)
    local status, member = W.WorkOrderView(order)
    local own = W.data.workClaims[order.id .. "|" .. W.player]
    if own and own.active and own.generation == order.generation and member and member ~= W.player and order.status == "open" then
         
         
        local withdrawn = Copy(own)
        withdrawn.active, withdrawn.ready, withdrawn.revision, withdrawn.updatedAt = false, false, Revision(), Now()
        if W.MergeWorkClaim(withdrawn) then W.BroadcastWorkClaim(withdrawn) end
    end
    if W.receivingSync then W.SyncRefresh("orders")
    else
        if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
        if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    end
    if not live or not W.settings or not W.ModuleEnabled("work_orders") then return end
    if isNew and order.owner ~= W.player and status == "open" and Now() - order.createdAt <= 600
        and W.settings.woNotify and W.HasWorkProfession(order.professionID)
        and (not W.settings.woNotifyKnownOnly or W.KnowsWorkRecipe(order)) then
        local key = W.guildKey .. ":" .. order.id
        if not notified[key] then
            notified[key] = true
            local parts={}
            if W.settings.woDisplayRecipe then parts[#parts+1]=order.title.." x"..order.quantity end
            if W.settings.woDisplayRequester then parts[#parts+1]="Requested by "..W.DisplayName(order.owner) end
            if W.settings.woDisplayTip then parts[#parts+1]="Tip "..W.WorkMoneyIcons(order.tipCopper) end
            W.Print("Work order: "..(#parts>0 and table.concat(parts," | ") or "A new request is available."))
            if W.settings.woNotifySound then W.PlayAlertSound(true) end
            if W.settings.woToast and W.ShowWorkOrderToast then W.ShowWorkOrderToast(order.id) end
        end
    elseif not isNew and W.settings.woNotifyChanges and (order.owner == W.player or oldMember == W.player or member == W.player)
        and (oldStatus ~= status or oldMember ~= member) then
        W.Print("Work order " .. order.title .. ": " .. status .. (member and (" - " .. W.DisplayName(member)) or "") .. ".")
    end
end

function W.MergeWorkOrder(r, live)
    if not State() or not W.ValidWorkOrder(r) or not W.WorkOrderVisible(r) then return false end
    local old = W.data.workOrders[r.id]
    if old then
        if (old.recipient or "")~=(r.recipient or "") then return false end
         
        if old.status ~= "open" and r.status == "open" then return false end
        if r.generation < old.generation then return false end
        if r.revision < old.revision or (r.revision == old.revision and W.SerializeWorkOrder(r) <= W.SerializeWorkOrder(old)) then return false end
    elseif (W.SyncCount("workOrders") or Count(W.data.workOrders)) >= W.MAX_WORK_ORDERS then return W.SyncFull("workOrders") end
    local status, member = W.WorkOrderView(old)
    W.data.workOrders[r.id] = Copy(r)
    W.SyncChanged("workOrders",r.id)
    W.data.clock = math.max(W.data.clock or 0, r.revision)
    Changed(r, status, member, live, not old)
    return true
end
function W.MergeWorkClaim(r, live)
    if not State() or not W.ValidWorkClaim(r) then return false end
    local key = r.orderID .. "|" .. r.member
    local old, order = W.data.workClaims[key], W.data.workOrders[r.orderID]
    if order and order.recipient and order.recipient~="" and r.member~=order.recipient then return false end
    if order and (order.professionID ~= r.professionID or r.claimedAt >= order.expiresAt) then return false end
    if old then
        if r.generation < old.generation or (r.generation == old.generation and (r.revision < old.revision
            or (r.revision == old.revision and W.SerializeWorkClaim(r) <= W.SerializeWorkClaim(old)))) then return false end
    elseif (W.SyncCount("workClaims") or Count(W.data.workClaims)) >= W.MAX_WORK_CLAIMS then return W.SyncFull("workClaims") end
    local status, member = W.WorkOrderView(order)
    W.data.workClaims[key] = Copy(r)
    W.SyncChanged("workClaims",key)
    claimIndex = nil
    W.data.clock = math.max(W.data.clock or 0, r.revision)
    if order then Changed(order, status, member, live, false) end
    return true
end

local orderFields = {"id", "owner", "professionID", "kind", "title", "recipeID", "itemID", "quantity", "tipCopper", "materials", "urgency", "notes", "createdAt", "expiresAt", "updatedAt", "revision", "generation", "status", "completedFor", "recipient"}
local claimFields = {"orderID", "member", "professionID", "generation", "revision", "active", "ready", "claimedAt", "updatedAt"}
local numeric = {professionID=true,recipeID=true,itemID=true,quantity=true,tipCopper=true,createdAt=true,expiresAt=true,updatedAt=true,revision=true,generation=true,claimedAt=true}
local boolean = {materials=true,active=true,ready=true}
local function Serialize(r, fields)
    local out = {}
    for _, k in ipairs(fields) do
        local value = boolean[k] and (r[k] and "1" or "0") or tostring(k=="recipient" and (r[k] or "") or r[k])
        out[#out + 1] = value:gsub("%%", "%%25"):gsub("|", "%%7C")
    end
    return table.concat(out, "|")
end
local function Deserialize(text, fields, valid)
    if type(text) ~= "string" or #text > 2160 then return end
    local values = {}; for value in (text .. "|"):gmatch("(.-)|") do values[#values + 1] = value end
    if #values ~= #fields then return end
    local r = {}
    for i,k in ipairs(fields) do
        local v = values[i]:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex,16)) end)
        if boolean[k] then if v ~= "0" and v ~= "1" then return end; r[k] = v == "1"
        elseif numeric[k] then r[k] = tonumber(v) else r[k] = v end
    end
    if valid(r) then return r end
end
function W.SerializeWorkOrder(r)
    local text=Serialize(r,orderFields)
     
     
    if not r.recipient or r.recipient=="" then return text:sub(1,-2) end
    return text
end
function W.DeserializeWorkOrder(text)
    if type(text)=="string" then
        local _,pipes=text:gsub("|",""); if pipes==18 then text=text.."|" end
    end
    return Deserialize(text, orderFields, W.ValidWorkOrder)
end
function W.SerializeWorkClaim(r) return Serialize(r, claimFields) end
function W.DeserializeWorkClaim(text) return Deserialize(text, claimFields, W.ValidWorkClaim) end

local function Authorized(guild)
    return W.ModuleEnabled("work_orders") and State() and W.player and W.roster[W.player] and (not guild or guild == W.guildKey)
end
local function SelfOrderBlocked(member)



    return member==W.player
end
function W.CreateWorkOrder(input, guild)
    if not Authorized(guild) then return false, "Your guild roster changed or is not ready." end
    W.PruneWorkOrders()
    local count = 0
    for _, r in pairs(W.data.workOrders) do if r.owner == W.player and W.WorkOrderActive(r) then count = count + 1 end end
    if count >= 25 then return false, "You can have up to 25 active orders." end
    local r, stamp = Copy(input), Now()
    r.owner, r.createdAt, r.updatedAt, r.revision = W.player, stamp, stamp, Revision()
    r.id = W.player .. ":" .. stamp .. ":" .. r.revision
    r.generation, r.status, r.completedFor = 1, "open", ""
    r.expiresAt = stamp + (r.durationDays or 3) * DAY; r.durationDays = nil
    r.title, r.notes = W.Clean(r.title or "",120), W.Clean(r.notes or "",240)
    r.recipeID, r.itemID = r.recipeID or 0, r.itemID or 0
    r.quantity, r.tipCopper, r.materials, r.urgency = r.quantity or 1, r.tipCopper or 0, r.materials == true, r.urgency or "normal"
    r.kind = r.kind or (r.professionID == 333 and "enchant" or "craft")
    r.recipient=r.recipient or ""
    if SelfOrderBlocked(r.recipient) then return false,"Choose another guild member for a private request." end
    if r.recipient~="" and not W.roster[r.recipient] then return false,"Choose a current guild member for a private request." end
    if not W.ValidWorkOrder(r) then return false, "Check the profession, request, quantity, tip and expiry." end
    if not W.MergeWorkOrder(r) then return false, "The work order ledger is full. Old records expire after 30 days." end
    W.BroadcastWorkOrder(r)
    return true, r.id
end

function W.CanAcceptWorkOrder(order, owned)
    if type(order) == "string" then order = State() and W.data.workOrders[order] end
    if not Authorized() or not order then return false, "Order unavailable." end
    if SelfOrderBlocked(order.owner) then return false,"You cannot accept your own work order." end
    if order.recipient and order.recipient~="" and order.recipient~=W.player then return false,"This request is addressed to another member." end
    if W.WorkOrderView(order) ~= "open" then return false, "This order is already assigned or closed." end
    if not (owned or W.GetWorkProfessions())[order.professionID] then return false, "Requires " .. W.WorkProfessionName(order.professionID) .. "." end
    return true
end
function W.ActOnWorkOrder(id, action, guild)
    if not Authorized(guild) then return false, "Your guild roster changed or is not ready." end
    local r = W.data.workOrders[id]
    if not r then return false, "Order unavailable." end
    local status, member, claim = W.WorkOrderView(r)
    if action == "accept" then
        local ok, err = W.CanAcceptWorkOrder(r); if not ok then return false, err end
        local c = {orderID=id, member=W.player, professionID=r.professionID, generation=r.generation,
            revision=Revision(), active=true, ready=false, claimedAt=Now(), updatedAt=Now()}
        if not W.MergeWorkClaim(c) then return false, "The work order claim ledger is full." end
        W.BroadcastWorkClaim(c)
    elseif action == "release" or action == "ready" then
         
        claim = W.data.workClaims[id .. "|" .. W.player]
        if not W.WorkOrderActive(r) or not claim or not claim.active or claim.generation ~= r.generation
            or (action == "ready" and member ~= W.player) then return false, "Only the assigned crafter can do this." end
        local c = Copy(claim)
        c.active, c.ready = action ~= "release", action == "ready"
        c.revision, c.updatedAt = Revision(), Now()
        if not W.MergeWorkClaim(c) then return false, "This claim could not be updated." end
        W.BroadcastWorkClaim(c)
    elseif action == "cancel" or action == "complete" or action == "reopen" then
        if r.owner ~= W.player or not W.WorkOrderActive(r) then return false, "Only the requester can change an active order." end
        if action == "complete" and status ~= "ready" then return false, "The crafter must mark this order ready first." end
        if action == "reopen" and not member then return false, "This order is already open." end
        local n = Copy(r)
        if action == "reopen" then n.generation = n.generation + 1
        else n.status = action == "cancel" and "cancelled" or "completed"; n.completedFor = action == "complete" and member or "" end
        n.revision, n.updatedAt = Revision(), Now()
        if not W.MergeWorkOrder(n) then return false, "This order could not be updated." end
        W.BroadcastWorkOrder(n)
    else return false, "Unknown order action." end
    return true
end

function W.WorkGold(copper)
    return string.format("%dg %ds %dc", math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end
function W.WorkGoldToCopper(value)
    if type(value) ~= "string" or not value:match("^%d+%.?%d*$") then return end
    local fraction = value:match("%.(%d*)$")
    if fraction and #fraction > 4 then return end
    local n = tonumber(value)
    if n and n >= 0 and n <= 100000 then return math.floor(n * 10000 + 0.5) end
end
function W.WorkMoneyToCopper(gold, silver, copper)
    local values = {gold, silver, copper}
    for i = 1, 3 do
        local value = values[i]
        if type(value) ~= "string" or (value ~= "" and not value:match("^%d+$")) then return end
        values[i] = value == "" and 0 or tonumber(value)
    end
    if not Int(values[1],0,100000) or not Int(values[2],0,99) or not Int(values[3],0,99) then return end
    local total = values[1] * 10000 + values[2] * 100 + values[3]
    if total <= 1000000000 then return total end
end
function W.CanCraftOrder(r,owned)
    return W.WorkOrderVisible(r) and W.CanAcceptWorkOrder(r,owned) and W.KnowsWorkRecipe(r,owned)
end
local function Newest(a,b)
    if a.createdAt~=b.createdAt then return a.createdAt>b.createdAt end
    return a.id<b.id
end
function W.WorkOrderClosedAt(r)
     
    return r.status=="open" and r.expiresAt or r.updatedAt
end

 
 
function W.HomeWorkOrders(owned,limit)
    local rows,count={},0
    local data=State()
    if not data then return rows,count end
    local now=Now()
    for _,r in pairs(data.workOrders) do
        if r.status=="open" and r.expiresAt>now and W.WorkOrderVisible(r) and W.WorkOrderView(r)=="open" then
            if owned and W.CanCraftOrder(r,owned) then count=count+1 end
            if #rows<limit or Newest(r,rows[limit]) then
                local pos=#rows+1
                while pos>1 and Newest(r,rows[pos-1]) do pos=pos-1 end
                table.insert(rows,pos,r)
                rows[limit+1]=nil
            end
        end
    end
    return rows,count
end
function W.FilterWorkOrders(tab, search, profession, knownOnly, sort, owned)
    local list = {}
    if not owned and (knownOnly or tab=="craftable") then owned=W.GetWorkProfessions() end
    search = string.lower(search or "")
    local data=State()
    if not data then return list end
    local cutoff=Now()-RETAIN
    for _, r in pairs(data.workOrders) do
        local status, assigned = W.WorkOrderView(r)
        local active = status=="open" or status=="accepted" or status=="ready"
        if r.createdAt>=cutoff and W.WorkOrderVisible(r) and ((tab == "history" and not active) or (tab ~= "history" and active
            and (tab ~= "mine" or r.owner == W.player or assigned == W.player)))
            and (not profession or profession == 0 or r.professionID == profession)
            and (tab~="craftable" or W.CanCraftOrder(r,owned))
            and (tab~="accepted" or assigned==W.player)
            and (not knownOnly or W.KnowsWorkRecipe(r,owned))
            and (search=="" or string.lower(r.title .. " " .. r.notes .. " " .. W.DisplayName(r.owner) .. " " .. W.WorkProfessionName(r.professionID)):find(search,1,true)) then list[#list + 1] = r end
    end
    table.sort(list,function(a,b)
        if sort == "tip" and a.tipCopper ~= b.tipCopper then return a.tipCopper > b.tipCopper end
        if sort == "urgency" and urgency[a.urgency] ~= urgency[b.urgency] then return urgency[a.urgency] > urgency[b.urgency] end
        if tab == "history" and sort~="newest" then
            local left,right=W.WorkOrderClosedAt(a),W.WorkOrderClosedAt(b)
            if left~=right then return left>right end
        end
        return Newest(a,b)
    end)
    return list
end

 
local function Pack(...) return {n=select("#",...),...} end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local results = Pack(pcall(fn, ...))
    if results[1] then return unpack(results,2,results.n) end
end
local function ReadProfessions()
    local out,readable = {},false
    if GetProfessions and GetProfessionInfo then
        local result = Pack(pcall(GetProfessions))
        readable=result[1] and result.n>1
        for i = 2, 7 do
            if not W.IsPublic(result[i]) then readable=false
            elseif result[1] and result[i] then
                local name, _, _, _, _, _, id = Call(GetProfessionInfo, result[i])
                if not W.IsPublic(id) or type(id)~="number" or id<=0 then readable=false
                elseif professions[id] then out[id] = W.IsPublic(name) and name or professions[id] end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local count=Call(GetNumSkillLines)
        if not W.IsPublic(count) or type(count)~="number" then count=0 end
        if not (GetProfessions and GetProfessionInfo) then readable=count>0 end
        for i = 1, math.min(count, 1000) do
            local name, header, _, rank = Call(GetSkillLineInfo,i)
            if not W.IsPublic(name) or not name or not W.IsPublic(header) or not W.IsPublic(rank) then readable=false
            elseif not header and type(rank) == "number" and rank > 0 then
                for id, label in pairs(professions) do if name == label then out[id] = name end end
            end
        end
    end
    return out,readable
end
function W.GetWorkProfessions() return (ReadProfessions()) end
function W.HasWorkProfession(id) return W.GetWorkProfessions()[id] ~= nil end
function W.OpenWorkProfession(id)
    if not W.ModuleEnabled("work_orders") or W.CombatUIBlocked() then return false,"Open professions after combat ends." end
    if type(InCombatLockdown)=="function" then
        local ok,combat=pcall(InCombatLockdown)
        if not ok or not W.IsPublic(combat) or combat then return false,"Open professions after combat ends." end
    end
    if not W.GetWorkProfessions()[id] then return false,"This character no longer knows that profession." end
    local modern=C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill
    if type(modern)=="function" then
        local ok,opened=pcall(modern,id)
        if ok and W.IsPublic(opened) and (opened==true or opened==1) then return true end
    end
    if type(OpenTradeSkill)=="function" then
        local ok,opened=pcall(OpenTradeSkill,id)
        if ok and W.IsPublic(opened) and opened~=false then return true end
    end
    return false,"The client could not open this profession. Open it from your spellbook instead."
end
function W.LocalWorkRecipeLearned(recipe)
    if recipe.learned and type(recipe.confirmedLearnedUntil)=="number" and GetTime()<=recipe.confirmedLearnedUntil then return true end
    if (recipe.recipeID or 0)>0 then
        local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        local known=Call(C_SpellBook and C_SpellBook.IsSpellKnown,recipe.recipeID,bank)
        if W.IsPublic(known) and type(known)=="boolean" then return known end
    end
    return recipe.learned==true
end
local function Cache()
    if not WendigoGamingDB or not W.player then return end
    WendigoGamingDB.workKnowledge = WendigoGamingDB.workKnowledge or {}
    local caches = WendigoGamingDB.workKnowledge
    caches[W.player] = caches[W.player] or {}
    return caches[W.player]
end
function W.GetLocalWorkKnowledge() return Cache() end
function W.NeedsRecipeSetup(owned)
    if not owned or not next(owned) then return false end
    local cache=Cache() or {}
    for id in pairs(owned) do if cache[id] then return false end end
    return true
end
local professionIcons = {
    [171]="Trade_Alchemy", [164]="Trade_BlackSmithing", [333]="Trade_Engraving", [202]="Trade_Engineering",
    [165]="Trade_LeatherWorking", [197]="Trade_Tailoring", [185]="INV_Misc_Food_15", [129]="Spell_Holy_SealOfSacrifice",
    [186]="Trade_Mining", [755]="INV_Misc_Gem_01", [773]="INV_Inscription_Tradeskill01",
}
local function Texture(value)
    if not W.IsPublic(value) then return end
    if type(value)=="number" and value>0 then return value end
    if type(value)=="string" and value~="" and not value:find("[|%c]") then return value end
end
function W.WorkProfessionIcon(id) return "Interface\\Icons\\" .. (professionIcons[id] or "INV_Misc_QuestionMark") end
function W.WorkRecipeIcon(recipe)
    local icon = Texture(recipe.icon)
    if icon then return icon end
    if recipe.itemID and recipe.itemID>0 then
        icon = Texture(Call(C_Item and C_Item.GetItemIconByID,recipe.itemID)) or Texture(Call(GetItemIcon,recipe.itemID))
        if icon then return icon end
    end
    if recipe.recipeID and recipe.recipeID>0 then
        icon = Texture(Call(C_Spell and C_Spell.GetSpellTexture,recipe.recipeID)) or Texture(Call(GetSpellTexture,recipe.recipeID))
        if icon then return icon end
    end
    local cache = Cache()
    local entry = cache and cache[recipe.professionID]
    if entry then
        for _, r in pairs(entry.recipes) do
            if ((recipe.recipeID or 0)>0 and recipe.recipeID==r.recipeID)
                or ((recipe.itemID or 0)>0 and recipe.itemID==r.itemID)
                or (recipe.title and string.lower(recipe.title)==string.lower(r.title)) then
                icon=Texture(r.icon); if icon then return icon end
            end
        end
    end
    return W.WorkProfessionIcon(recipe.professionID)
end
function W.WorkRecipeCategory(recipe)
    local category=recipe.category
    if type(category)=="string" and category~="" and category~="Other recipes" and category~="Guild requests"
        and category~=W.WorkProfessionName(recipe.professionID) then return category end
    if (recipe.itemID or 0)>0 then
        local _,_,_,_,_,itemType,itemSubType,_,equipLoc=Call((C_Item and C_Item.GetItemInfo) or GetItemInfo,recipe.itemID)
        if type(equipLoc)=="string" and type(_G[equipLoc])=="string" and _G[equipLoc]~="" then return _G[equipLoc] end
        if type(itemSubType)=="string" and itemSubType~="" then return itemSubType end
        if type(itemType)=="string" and itemType~="" then return itemType end
    end
    local title=recipe.title or ""
    if recipe.professionID==333 then
        local target=title:match("^Enchant (.-) %- ") or title:match("^Enchant (.-):")
        if target then return target .. " enchants" end
        if title:find("^Runed .- Rod$") then return "Enchanting rods" end
        if title:find("^.- Oil$") then return "Oils" end
    elseif recipe.professionID==171 then
        if title:find("^Transmute") then return "Transmutes" end
        if title:find("Flask",1,true) then return "Flasks" end
        if title:find("Elixir",1,true) then return "Elixirs" end
        if title:find("Potion",1,true) then return "Potions" end
    end
    return category or "Other recipes"
end
local function Recipe(cache, id, name, itemID, learned, category, icon)
    if type(name) ~= "string" or not W.IsPublic(name) or #name == 0 then return end
    name = W.Clean(name,120)
    if name=="" then return end
    local key = id and id > 0 and tostring(id) or ("name:" .. string.lower(name))
    local old = cache[key]
    cache[key] = {recipeID=id or 0, title=name, itemID=itemID or 0, learned=learned == true,
        category=category or (old and old.category) or "Other recipes", icon=Texture(icon) or (old and old.icon),
        confirmedLearnedUntil=old and old.confirmedLearnedUntil}
    return true
end
local function ModernCategory(api, id)
    local names, seen = {}, {}
    for _ = 1, 8 do
        if not id or id==0 or seen[id] then break end
        seen[id] = true
        local info = Call(api.GetCategoryInfo,id)
        if type(info)~="table" then break end
        if type(info.name)=="string" and W.IsPublic(info.name) then table.insert(names,1,W.Clean(info.name,60)) end
        id = info.parentCategoryID
    end
    if #names>0 then return table.concat(names," / ") end
    return "Other recipes"
end
local function ApplyNewRecipeEvents(caches,owned)
    for id,deadline in pairs(learnedRecently) do if GetTime()>deadline then learnedRecently[id]=nil end end
    if not next(learnedRecently) then return end
    owned=owned or W.GetWorkProfessions()
    for id,deadline in pairs(learnedRecently) do
        local found
        for profession,entry in pairs(caches or {}) do
            if owned[profession] then
                for _,r in pairs(entry.recipes or {}) do if r.recipeID==id then found=true;break end end
            end
        end
        if not found then
            local api=C_TradeSkillUI
            local profession=Call(api and api.GetProfessionInfoByRecipeID,id)
            local professionID=type(profession)=="table" and profession.professionID
            if not (W.IsPublic(professionID) and owned[professionID]) then professionID=type(profession)=="table" and profession.parentProfessionID end
            if W.IsPublic(professionID) and owned[professionID] then
                local info=Call(api and api.GetRecipeInfo,id)
                local spell=Call(C_Spell and C_Spell.GetSpellInfo,id)
                local name=type(info)=="table" and info.name or type(spell)=="table" and spell.name
                if W.IsPublic(name) and type(name)=="string" then
                    local link=Call(api and api.GetRecipeItemLink,id)
                    local entry=caches[professionID] or {recipes={},scannedAt=Now()};caches[professionID]=entry
                    Recipe(entry.recipes,id,name,type(link)=="string" and tonumber(link:match("item:(%d+)")) or 0,true,
                        api and ModernCategory(api,type(info)=="table" and info.categoryID),type(info)=="table" and info.icon or type(spell)=="table" and spell.iconID)
                    entry.scannedAt=Now()
                end
            end
        end
    end
    for _,entry in pairs(caches or {}) do
        for _,r in pairs(entry.recipes or {}) do
            if learnedRecently[r.recipeID] then r.learned=true;r.confirmedLearnedUntil=learnedRecently[r.recipeID] end
        end
    end
end
function W.NoteLearnedWorkRecipe(id)
    if not W.ModuleEnabled("work_orders") or not W.IsPublic(id) or type(id)~="number" or id<1 or id%1~=0 then return end
    learnedRecently[id]=GetTime()+5
    ApplyNewRecipeEvents(Cache())
    if W.PublishWorkKnowledge then W.PublishWorkKnowledge() end
end
 
 
local professionState={}
function W.WorkProfessionRetired(id)
    return professionState.player==W.player and professionState.retired and professionState.retired[id]==true
end
local function CheckMissingProfessions(caches,owned,readable)
    if professionState.player~=W.player then
        professionState={player=W.player,seen={},missing={},retired={}}
    end
    local state=professionState
    local books=W.data and W.data.workRecipeBooks
    local now,checkAt=GetTime()
    for id in pairs(professions) do
        local old=books and books[W.player..":"..id]
        if owned[id] then
            state.seen[id],state.missing[id],state.retired[id]=true,nil,nil
        elseif not readable or (not state.seen[id] and not next(owned)) then
            state.missing[id]=nil
        elseif not state.retired[id] and (caches[id] or (old and #old.recipes>0)) then
            local due=state.missing[id] or now+(state.seen[id] and 2 or 10)
            if now>=due then
                state.retired[id],state.missing[id],caches[id]=true,nil,nil
            else
                state.missing[id]=due
                checkAt=math.min(checkAt or due,due)
            end
        end
    end
    if checkAt and checkAt~=state.nextCheck then
        C_Timer.After(checkAt-now+.1,function()
            if state==professionState and state.player==W.player and state.nextCheck==checkAt then
                state.nextCheck=nil
                W.ScanWorkKnowledge()
            end
        end)
    end
    state.nextCheck=checkAt
end
function W.ScanWorkKnowledge(skipPublish)
    if not W.ModuleEnabled("work_orders") then return end
    local caches = Cache(); if not caches then return end
    local owned,readable = ReadProfessions()
    CheckMissingProfessions(caches,owned,readable)
    local scanned
    local api = C_TradeSkillUI
    if api and not Call(api.IsTradeSkillLinked) and not Call(api.IsTradeSkillGuild) then
        local info = Call(api.GetBaseProfessionInfo)
        local id = type(info) == "table" and info.professionID
        if not professions[id] and api.GetTradeSkillLine then id = Call(api.GetTradeSkillLine) end
        local ids = Call(api.GetAllRecipeIDs)
         
         
        if owned[id] and Call(api.IsTradeSkillReady)~=false and type(ids) == "table" and #ids>0 then
            local recipes,complete = {},true
            for index, recipeID in ipairs(ids) do
                if index > 20000 then complete=false;break end
                local r = Call(api.GetRecipeInfo,recipeID)
                if type(r) == "table" and W.IsPublic(r.learned) and type(r.learned)=="boolean"
                    and W.IsPublic(r.name) and type(r.name)=="string" and r.name~="" then
                    local link = Call(api.GetRecipeItemLink,recipeID)
                    Recipe(recipes,recipeID,r.name,type(link)=="string" and tonumber(link:match("item:(%d+)")) or 0,r.learned,
                        ModernCategory(api,r.categoryID),r.icon)
                else complete=false end
            end
            if next(recipes) then
                if not complete and caches[id] then
                    for key,previous in pairs(caches[id].recipes) do recipes[key]=recipes[key] or previous end
                end
                caches[id] = {recipes=recipes, scannedAt=Now()}
                scanned=id
            end
        end
    end
     
    for _, craft in ipairs({false,true}) do
        local name, countFn, infoFn, itemFn, recipeFn, iconFn
        if craft then
            name = Call(GetCraftDisplaySkillLine)
            countFn, infoFn, itemFn, recipeFn = GetNumCrafts, GetCraftInfo, GetCraftItemLink, GetCraftRecipeLink
            iconFn = GetCraftIcon
        else
            name = Call(GetTradeSkillLine)
            countFn, infoFn, itemFn, recipeFn = GetNumTradeSkills, GetTradeSkillInfo, GetTradeSkillItemLink, GetTradeSkillRecipeLink
            iconFn = GetTradeSkillIcon
        end
        local id
        for pid,label in pairs(owned) do
            local smelting = pid == 186 and C_Spell and Call(C_Spell.GetSpellInfo,2656)
            if name == label or name == professions[pid] or (pid == 186 and (name == "Smelting" or (type(smelting) == "table" and name == smelting.name))) then id = pid end
        end
        local linked = not craft and Call(IsTradeSkillLinked)
        if id and not linked then
            local count = Call(countFn)
            if type(count) == "number" and count > 0 then
                local recipes = caches[id] and caches[id].recipes or {}
                local category, header, captured = "Other recipes", "", false
                for index = 1, math.min(count,20000) do
                    local title, second, third = Call(infoFn,index)
                    local kind = craft and third or second
                    if (kind=="header" or kind=="subheader") and type(title)=="string" then
                        if kind=="header" then header=W.Clean(title,60); category=header
                        else category=(header~="" and (header .. " / ") or "") .. W.Clean(title,60) end
                    else
                        local link = Call(itemFn,index)
                        local spell = Call(recipeFn,index)
                        if type(spell) ~= "string" then spell = link end
                        local recipeID=type(spell)=="string" and tonumber(spell:match("enchant:(%d+)") or spell:match("spell:(%d+)")) or 0
                        local itemID=type(link)=="string" and tonumber(link:match("item:(%d+)")) or 0
                        if Recipe(recipes,recipeID,title,itemID,true,category,Call(iconFn,index)) then captured=true end
                    end
                end
                if captured then caches[id] = {recipes=recipes,scannedAt=Now()};scanned=id end
            end
        end
    end
    ApplyNewRecipeEvents(caches,owned)
    if not skipPublish and W.PublishWorkKnowledge then W.PublishWorkKnowledge(false,owned) end
    if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions() end
    if W.RefreshOnboarding then W.RefreshOnboarding() end
    return scanned
end
function W.WorkRecipeSuggestions(profession, search)
    local list={}; search=string.lower(search or "")
    if not W.GuildWorkRecipes then return list end
    for _,recipe in ipairs(W.GuildWorkRecipes(profession)) do
        if string.lower(recipe.title):find(search,1,true) then list[#list+1]=recipe end
    end
    return list
end
function W.WorkRecipeCategories(profession)
    local recipes, categories, byName = W.WorkRecipeSuggestions(profession,""), {}, {}
    local prefix=W.WorkProfessionName(profession):lower()
    for _, recipe in ipairs(recipes) do
        local name=recipe.category
        local parent,child=name:match("^([^/]-)%s*/%s*(.+)$")
        if parent and parent:lower()==prefix then name=child end
        recipe.category=name
        local category=byName[name]
        if not category then category={name=name,icon=recipe.icon,recipes={}}; byName[name]=category; categories[#categories+1]=category end
        category.recipes[#category.recipes+1]=recipe
    end
    table.sort(categories,function(a,b) return a.name<b.name end)
    table.insert(categories,1,{name="All recipes",icon=W.WorkProfessionIcon(profession),recipes=recipes})
    return categories
end
function W.KnowsWorkRecipe(order, owned)
    if not (owned or W.GetWorkProfessions())[order.professionID] then return false end
    local cache = Cache()
    local entry = cache and cache[order.professionID]
    if not entry then return false end
    for _, r in pairs(entry.recipes) do
        if r.learned and W.LocalWorkRecipeLearned(r) and ((order.recipeID > 0 and r.recipeID == order.recipeID)
            or (order.recipeID == 0 and order.itemID > 0 and r.itemID == order.itemID)
            or (order.recipeID == 0 and order.itemID == 0 and string.lower(r.title) == string.lower(order.title))) then return true end
    end
    return false
end
function W.StartWorkOrders()
    local events = CreateFrame("Frame")
    events:SetScript("OnEvent",function(_,event,recipeID)
        if not W.ModuleEnabled("work_orders") then return end
        if event=="NEW_RECIPE_LEARNED" or event=="LEARNED_SPELL_IN_TAB" then W.NoteLearnedWorkRecipe(recipeID) end
        if event=="TRADE_SKILL_SHOW" or event=="CRAFT_SHOW" or event=="TRADE_SKILL_CLOSE" or event=="CRAFT_CLOSE" then
            W.ScanWorkKnowledge()
        end
        if scanQueued then return end
        scanQueued = true
        C_Timer.After(0.5,function() scanQueued = false; W.ScanWorkKnowledge() end)
    end)
    for _, event in ipairs({"PLAYER_ENTERING_WORLD","TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_DATA_SOURCE_CHANGED","CRAFT_SHOW","CRAFT_CLOSE","CRAFT_UPDATE","SKILL_LINES_CHANGED","SPELLS_CHANGED","NEW_RECIPE_LEARNED","LEARNED_SPELL_IN_TAB"}) do pcall(events.RegisterEvent,events,event) end
    W.ScanWorkKnowledge()
    C_Timer.NewTicker(30,function() if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end end)
end
