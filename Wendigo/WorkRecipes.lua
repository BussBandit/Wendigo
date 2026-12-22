local _, W = ...
 
 
W.MAX_RECIPE_PAGES = 16000
local function Store()
    if not W.data then return end
    W.data.workRecipeBooks=W.data.workRecipeBooks or {}
    W.data.workRecipePending=W.data.workRecipePending or {}
    return W.data.workRecipeBooks,W.data.workRecipePending
end
local function Integer(v,min,max) return type(v)=="number" and v==math.floor(v) and v>=min and v<=max end
local function Text(v,limit) return type(v)=="string" and #v<=limit and W.Clean(v,limit)==v end
local function Escape(v)
    if type(v)=="number" then return tostring(v) end
    if not v:find("[%%|]") then return v end
    return (v:gsub("%%","%%25"):gsub("|","%%7C"))
end
local function Split(text)
    local out={}; for v in (text.."|"):gmatch("(.-)|") do out[#out+1]=v:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end) end; return out
end
local function RecipeText(r)
    return table.concat({r.recipeID,r.itemID,Escape(r.title),Escape(r.category or "Other recipes"),Escape(r.icon or "")},"|")
end
function W.SerializeWorkRecipePage(r)
    local fields={Escape(r.member),r.professionID,r.revision,r.scannedAt,r.page,r.total}
    for _,recipe in ipairs(r.recipes) do fields[#fields+1]=RecipeText(recipe) end
    return table.concat(fields,"|")
end
function W.CheckedRecipePage(r)
    if type(r)~="table" or W.Normalize(r.member)~=r.member or type(r.member)~="string"
        or W.WorkProfessionName(r.professionID)=="Unknown profession" or not Integer(r.revision,1,1099511627776)
        or not Integer(r.scannedAt,1,GetServerTime()+300) or not Integer(r.page,1,512)
        or not Integer(r.total,r.page,512) or type(r.recipes)~="table" or #r.recipes>24 then return false end
    for _,v in ipairs(r.recipes) do
        if type(v)~="table" or v.icon and type(v.icon)~="number" and type(v.icon)~="string"
            or not Integer(v.recipeID,0,100000000) or not Integer(v.itemID,0,100000000) or not Text(v.title,120) or v.title==""
            or not Text(v.category,120) or not Text(tostring(v.icon or ""),128) then return false end
    end
    local text=W.SerializeWorkRecipePage(r)
    return #text<=2000 and text
end
function W.ValidWorkRecipePage(r) return W.CheckedRecipePage(r) and true or false end
function W.DeserializeWorkRecipePage(text)
    if type(text)~="string" or #text>2000 then return end
    local f=Split(text); if #f<6 or (#f-6)%5~=0 then return end
    local r={member=f[1],professionID=tonumber(f[2]),revision=tonumber(f[3]),scannedAt=tonumber(f[4]),page=tonumber(f[5]),total=tonumber(f[6]),recipes={}}
    for i=7,#f,5 do r.recipes[#r.recipes+1]={recipeID=tonumber(f[i]),itemID=tonumber(f[i+1]),title=f[i+2],category=f[i+3],icon=tonumber(f[i+4]) or f[i+4],learned=true,professionID=r.professionID} end
    if W.ValidWorkRecipePage(r) then return r end
end
function W.WorkRecipePageList()
    local books,pending=Store(); local list={}
    if not books then return list end
    for _,store in ipairs({books,pending}) do
        for key,book in pairs(store) do
            if store==pending or not pending[key] then for _,page in pairs(book.pages) do list[#list+1]=page end end
        end
    end
    table.sort(list,function(a,b)
        local ak,bk=a.member..":"..a.professionID,b.member..":"..b.professionID
        if ak~=bk then return ak<bk end
        if a.revision~=b.revision then return a.revision<b.revision end
        return a.page<b.page
    end)
    return list
end
local pageData,pageCount
local function PageCount(book)
    local count=0
    if book then for _ in pairs(book.pages) do count=count+1 end end
    return count
end
local function CurrentPages(books,pending)
    if pageData~=W.data then
        pageData,pageCount=W.data,0
        for key,book in pairs(books) do if not pending[key] then pageCount=pageCount+PageCount(book) end end
        for _,book in pairs(pending) do pageCount=pageCount+PageCount(book) end
    end
    return pageCount
end
local function MergeChecked(r,received,text)
    if not text then return false end
    local books,pending=Store(); if not books then return false end
    local key=r.member..":"..r.professionID
    local complete,book=books[key],pending[key]
    if complete and r.revision<=complete.revision then return false end
    if book and r.revision<book.revision then return false end
    local replacing=not book or r.revision>book.revision
    local replaced=replacing and PageCount(book or complete) or 0
    if CurrentPages(books,pending)-replaced>=W.MAX_RECIPE_PAGES then return W.SyncFull("workRecipeBooks") end
    if not book or r.revision>book.revision then
        if not books[key] and not pending[key] then
            local n=0
            for _ in pairs(books) do n=n+1 end
            for id in pairs(pending) do if not books[id] then n=n+1 end end
            if n>=1000 then return W.SyncFull("workRecipeBooks") end
        end
        book={member=r.member,professionID=r.professionID,revision=r.revision,scannedAt=r.scannedAt,total=r.total,pages={}}
        pending[key]=book
    end
    if book.total~=r.total or book.scannedAt~=r.scannedAt or book.pages[r.page] then return false end
    book.pages[r.page]=r
    pageCount=pageCount-replaced+1
    W.SyncChanged("workRecipeBooks",key,r,text)
    W.data.clock=math.max(W.data.clock or 0,r.revision)
    for i=1,book.total do if not book.pages[i] then return true end end
    book.recipes={}
    for i=1,book.total do for _,recipe in ipairs(book.pages[i].recipes) do book.recipes[#book.recipes+1]=recipe end end
    books[key],pending[key]=book,nil
    if received~=nil and W.MarkRecipeSync then W.MarkRecipeSync("received") end
    if W.receivingSync then W.SyncRefresh("recipes");return true end
    if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    if W.RefreshOnboarding then W.RefreshOnboarding() end
    return true
end
function W.MergeWorkRecipePage(r,received)
    return MergeChecked(r,received,W.CheckedRecipePage(r))
end
local function Content(recipes)
    local list={}
    for _,r in ipairs(recipes) do list[#list+1]=table.concat({r.recipeID,r.itemID,r.title,r.category or "Other recipes",tostring(r.icon or "")},"~") end
    return table.concat(list,"\n")
end
function W.RecipeSharingAllowed()
    return W.ModuleEnabled("work_orders") and WendigoGamingDB and WendigoGamingDB.recipeSharingEnabled~=false
end
function W.AutomaticRecipeSyncEnabled()
    return W.RecipeSharingAllowed() and W.settings.autoRecipeSync
end
function W.EnableAutomaticRecipeSync()
    if not W.ModuleEnabled("work_orders") or not W.settings.autoRecipeSync then return false end
    WendigoGamingDB.recipeSharingEnabled=true
    return W.PublishWorkKnowledge()
end
function W.LocalRecipeSummary()
    local out,total,scanned={},0,0
    local cache=W.GetLocalWorkKnowledge() or {}
    local owned=W.GetWorkProfessions()
    for _,profession in ipairs(W.WorkProfessions) do
        local id=profession[1]
        if owned[id] then
            local entry=cache[id];local count=0
            if entry then
                scanned=scanned+1
                for _,r in pairs(entry.recipes or {}) do if r.learned and W.LocalWorkRecipeLearned(r) then count=count+1 end end
            end
            total=total+count;out[#out+1]={id=id,name=profession[2],count=count,scanned=entry~=nil}
        end
    end
    return out,total,scanned
end
function W.MarkRecipeSync(direction)
    if not W.data or not W.player then return end
    if type(W.data.recipeSync)~="table" then W.data.recipeSync={} end
    local status=W.data.recipeSync
    if type(status.sent)~="table" then status.sent={} end
    if direction=="sent" then status.sent[W.player]=GetServerTime() else status.receivedAt=GetServerTime() end
    if W.receivingSync then W.SyncRefresh("recipes");return end
    if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions(true) end
    if W.RefreshOnboarding then W.RefreshOnboarding() end
end
function W.RecipeSyncStatus()
    local status=W.data and W.data.recipeSync
    if type(status)~="table" then return end
    local sent=type(status.sent)=="table" and status.sent[W.player]
    local received=status.receivedAt
    local function Valid(v) return type(v)=="number" and v>=1 and v<=GetServerTime()+300 and v%1==0 end
    return Valid(sent) and sent or nil,Valid(received) and received or nil
end
function W.SyncWorkRecipes()
    if not W.ModuleEnabled("work_orders") then return false,"Enable Work Orders before sharing recipes." end
    if not W.data or not W.roster[W.player] then return false,"Join a guild and wait for its roster before syncing recipes." end
    W.ScanWorkKnowledge(true)
    local _,_,scanned=W.LocalRecipeSummary()
    if scanned==0 then return false,"Open your profession windows first to load their recipes." end
    WendigoGamingDB.recipeSharingEnabled=true
    W.recipeSyncError=nil
    local queued=W.PublishWorkKnowledge(true)
    if W.RefreshRecipeSyncOptions then W.RefreshRecipeSyncOptions() end
    if W.RefreshOnboarding then W.RefreshOnboarding() end
    if queued==0 then return false,"Recipes could not be queued. Please try again." end
    if W.RequestRecipeSync then W.RequestRecipeSync() end
    return true,W.settings.autoRecipeSync and "Recipes queued for guild sharing. New recipes will sync automatically."
        or "Recipes queued for guild sharing. Automatic recipe syncing is off."
end
local function ByRecipe(a,b)
    if a.recipeID~=b.recipeID then return a.recipeID<b.recipeID end
    if a.title~=b.title then return a.title<b.title end
    return a.itemID<b.itemID
end
local function Pages(member,id,revision,stamp,recipes)
    local pages={{}}
    local test={member=member,professionID=id,revision=revision,scannedAt=stamp,page=512,total=512,recipes={}}
    local base=#W.SerializeWorkRecipePage(test)
    local size=base
    for _,recipe in ipairs(recipes) do
        local length=#RecipeText(recipe)+1
        if #pages[#pages]==24 or size+length>1800 then pages[#pages+1]={};size=base end
        local page=pages[#pages]
        page[#page+1]=recipe
        size=size+length
    end
    if #pages>512 then return end
    for index,page in ipairs(pages) do
        pages[index]={member=member,professionID=id,revision=revision,scannedAt=stamp,page=index,total=#pages,recipes=page}
    end
    return pages
end
local function CheckPages(pages)
    local checked={}
    for i,page in ipairs(pages) do
        checked[i]=W.CheckedRecipePage(page)
        if not checked[i] then return end
    end
    return checked
end
local function Delta(old,pages,recipes)
    if not old or not W.SyncEngine.CanDelta() or W.RecipeSyncPending() then return end
    local present,removed,added={},{},{}
    for i,r in ipairs(old.recipes) do present[Content({r})]=i end
    for _,r in ipairs(recipes) do
        local key=Content({r})
        if present[key] then present[key]=nil else added[#added+1]=r end
        if #added>3 then return end
    end
    for _,i in pairs(present) do
        removed[#removed+1]=i
        if #removed>20 then return end
    end
    if #added==0 and #removed==0 then return end
    table.sort(removed)
    local first=pages[1]
    local patch={member=first.member,professionID=first.professionID,revision=first.revision,
        scannedAt=first.scannedAt,page=1,total=1,recipes=added}
    local message=table.concat({"4","ZX",old.revision,W.SyncIndex.Token(Content(recipes)),
        #removed>0 and table.concat(removed,",") or "-",W.SerializeWorkRecipePage(patch)},"|")
    if #message<=255 then return message end
end
function W.ReceiveRecipeDelta(sender,f)
    if #f<11 or #f[4]~=12 or not f[4]:match("^%x+$") then return end
    local r=W.DeserializeWorkRecipePage(table.concat(f,"|",6))
    if not r or r.member~=sender or r.page~=1 or r.total~=1 or #r.recipes>3 then return end
    local books,pending=Store()
    local key=sender..":"..r.professionID
    local old=books[key]
    if old and old.revision>=r.revision then return end
    if not old or pending[key] or old.revision~=tonumber(f[3]) then W.ScheduleSyncCheck(0);return end
    local remove,recipes={},{}
    if f[5]~="-" then
        if not f[5]:match("^[%d,]+$") then return end
        for n in f[5]:gmatch("%d+") do
            local index=tonumber(n)
            if not old.recipes[index] or remove[index] then return end
            remove[index]=true
        end
    end
    for i,recipe in ipairs(old.recipes) do if not remove[i] then recipes[#recipes+1]=recipe end end
    for _,recipe in ipairs(r.recipes) do recipes[#recipes+1]=recipe end
    table.sort(recipes,ByRecipe)
    if W.SyncIndex.Token(Content(recipes))~=f[4] then W.ScheduleSyncCheck(0);return end
    local pages=Pages(sender,r.professionID,r.revision,r.scannedAt,recipes)
    if not pages then return end
    if CurrentPages(books,pending)-PageCount(old)+#pages>W.MAX_RECIPE_PAGES then return W.SyncFull("workRecipeBooks") end
    local checked=CheckPages(pages)
    if not checked then return end
    for i,page in ipairs(pages) do if not MergeChecked(page,true,checked[i]) then return end end
    return true
end
function W.PublishWorkKnowledge(force,owned,once)
    if not W.RecipeSharingAllowed() then return 0 end
    if not force and not once and not W.settings.autoRecipeSync then return 0 end
    local books=Store()
    if not books or not W.player or not W.roster[W.player] then return 0 end
    local queued=0
    local cache=W.GetLocalWorkKnowledge()
    owned=owned or W.GetWorkProfessions()
    for _,profession in ipairs(W.WorkProfessions) do
        local id=profession[1]
        local old=books[W.player..":"..id]
        local entry=cache and cache[id]
        if (owned[id] and entry) or (old and not owned[id] and W.WorkProfessionRetired(id)) then
            local recipes={}
            if owned[id] and entry then
                for _,r in pairs(entry.recipes) do
                    if r.learned and W.LocalWorkRecipeLearned(r) then
                        recipes[#recipes+1]={recipeID=r.recipeID,itemID=r.itemID,title=r.title,category=W.Clean(W.WorkRecipeCategory(r),120),icon=r.icon or ""}
                    end
                end
            end
            table.sort(recipes,ByRecipe)
            if force or not old or Content(recipes)~=Content(old.recipes) then
                local pages=Pages(W.player,id,(W.data.clock or 0)+1,GetServerTime(),recipes)
                local pending=W.data.workRecipePending
                local checked=pages and CheckPages(pages)
                if checked and CurrentPages(books,pending)-PageCount(pending[W.player..":"..id] or old)+#pages<=W.MAX_RECIPE_PAGES then
                    local delta=not force and Delta(old,pages,recipes)
                    local complete=true
                    for i,r in ipairs(pages) do
                        if not MergeChecked(r,nil,checked[i]) then complete=false;break end
                    end
                    if complete then
                        if delta and W.BroadcastRecipeDelta(pages[1],delta) then queued=queued+1
                        else
                            for i,r in ipairs(pages) do
                                if W.BroadcastWorkRecipePage(r,checked[i]) then queued=queued+1 end
                            end
                        end
                    end
                else
                    W.recipeSyncError="Recipe storage is full. The previous collection is still available."
                end
            end
        end
    end
    return queued
end
local function RecipeKey(r)
    if r.recipeID>0 then return r.recipeID end
    if r.itemID>0 then return -r.itemID end
    return string.lower(r.title)
end

 
 
local countedBooks,bookCount,recipeCounts={},0,{}
function W.GuildWorkRecipeCounts()
    local books=Store()
    local n,changed=0,false
    for key,book in pairs(books or {}) do
        if W.roster[book.member] then
            n=n+1
            if countedBooks[key]~=book then changed=true end
        end
    end
    if changed or n~=bookCount then
        countedBooks,bookCount,recipeCounts=setmetatable({},{__mode="v"}),n,{}
        local seen={}
        for key,book in pairs(books or {}) do
            if W.roster[book.member] then
                countedBooks[key]=book
                local id=book.professionID
                if not seen[id] then seen[id]={};recipeCounts[id]=0 end
                for _,r in ipairs(book.recipes) do
                    local k=RecipeKey(r)
                    if not seen[id][k] then
                        seen[id][k]=true
                        recipeCounts[id]=recipeCounts[id]+1
                    end
                end
            end
        end
    end
    return recipeCounts
end
function W.GuildWorkRecipes(profession)
    local books=Store(); local recipes,byKey={},{}
    if not books then return recipes end
    for _,book in pairs(books) do
        if book.professionID==profession and W.roster[book.member] then
            for _,r in ipairs(book.recipes) do
                local key=RecipeKey(r)
                local recipe=byKey[key]
                if not recipe then
                    recipe={recipeID=r.recipeID,itemID=r.itemID,title=r.title,category=r.category,icon=r.icon~="" and r.icon or nil,professionID=profession,crafters={}}
                    recipe.category=W.WorkRecipeCategory(recipe); recipe.icon=W.WorkRecipeIcon(recipe)
                    byKey[key]=recipe; recipes[#recipes+1]=recipe
                end
                recipe.crafters[#recipe.crafters+1]={member=book.member,scannedAt=book.scannedAt}
            end
        end
    end
    for _,r in ipairs(recipes) do table.sort(r.crafters,function(a,b) return a.member<b.member end) end
    table.sort(recipes,function(a,b) return a.title<b.title end)
    return recipes
end
function W.WorkRecipeCrafters(recipe)
     
    local out,books={},Store()
    if not books then return out end
    local id,item=recipe.recipeID or 0,recipe.itemID or 0
    local title=id==0 and item==0 and string.lower(recipe.title)
    for _,book in pairs(books) do
        if book.professionID==recipe.professionID and W.roster[book.member] then
            for _,r in ipairs(book.recipes) do
                if id>0 and r.recipeID==id or id==0 and item>0 and r.itemID==item
                    or title and string.lower(r.title)==title then
                    out[#out+1]={member=book.member,scannedAt=book.scannedAt}
                    break
                end
            end
        end
    end
    table.sort(out,function(a,b) return a.member<b.member end)
    return out
end
