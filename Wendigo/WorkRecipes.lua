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
local function Escape(v) return tostring(v):gsub("%%","%%25"):gsub("|","%%7C") end
local function Split(text)
    local out={}; for v in (text.."|"):gmatch("(.-)|") do out[#out+1]=v:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end) end; return out
end
function W.SerializeWorkRecipePage(r)
    local fields={r.member,r.professionID,r.revision,r.scannedAt,r.page,r.total}
    for _,recipe in ipairs(r.recipes) do
        fields[#fields+1]=recipe.recipeID; fields[#fields+1]=recipe.itemID
        fields[#fields+1]=recipe.title; fields[#fields+1]=recipe.category or "Other recipes"; fields[#fields+1]=recipe.icon or ""
    end
    local out={}; for _,v in ipairs(fields) do out[#out+1]=Escape(v) end
    return table.concat(out,"|")
end
function W.ValidWorkRecipePage(r)
    if type(r)~="table" or W.Normalize(r.member)~=r.member or type(r.member)~="string"
        or W.WorkProfessionName(r.professionID)=="Unknown profession" or not Integer(r.revision,1,1099511627776)
        or not Integer(r.scannedAt,1,GetServerTime()+300) or not Integer(r.page,1,512)
        or not Integer(r.total,r.page,512) or type(r.recipes)~="table" or #r.recipes>24 then return false end
    for _,v in ipairs(r.recipes) do
        if not Integer(v.recipeID,0,100000000) or not Integer(v.itemID,0,100000000) or not Text(v.title,120) or v.title==""
            or not Text(v.category,120) or not Text(tostring(v.icon or ""),128) then return false end
    end
    return #W.SerializeWorkRecipePage(r)<=2000
end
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
function W.MergeWorkRecipePage(r)
    if not W.ValidWorkRecipePage(r) then return false end
    local books,pending=Store(); if not books then return false end
    local key=r.member..":"..r.professionID
    local complete,book=books[key],pending[key]
    if complete and r.revision<=complete.revision then return false end
    if book and r.revision<book.revision then return false end
    if #W.WorkRecipePageList()>=W.MAX_RECIPE_PAGES and not (complete and not book) then return false end
    if not book or r.revision>book.revision then
        if not books[key] and not pending[key] then
            local n=0; for _ in pairs(books) do n=n+1 end; for _ in pairs(pending) do n=n+1 end
            if n>=1000 then return false end
        end
        book={member=r.member,professionID=r.professionID,revision=r.revision,scannedAt=r.scannedAt,total=r.total,pages={}}
        pending[key]=book
    end
    if book.total~=r.total or book.scannedAt~=r.scannedAt or book.pages[r.page] then return false end
    book.pages[r.page]=r
    W.data.clock=math.max(W.data.clock or 0,r.revision)
    for i=1,book.total do if not book.pages[i] then return true end end
    book.recipes={}
    for i=1,book.total do for _,recipe in ipairs(book.pages[i].recipes) do book.recipes[#book.recipes+1]=recipe end end
    books[key],pending[key]=book,nil
    if W.RefreshWorkOrdersUI then W.RefreshWorkOrdersUI() end
    if W.RefreshGuildDashboard then W.RefreshGuildDashboard() end
    return true
end
local function Content(recipes)
    local list={}
    for _,r in ipairs(recipes) do list[#list+1]=table.concat({r.recipeID,r.itemID,r.title,r.category or "Other recipes",tostring(r.icon or "")},"~") end
    return table.concat(list,"\n")
end
function W.PublishWorkKnowledge()
    local books=Store()
    if not books or not W.player or not W.roster[W.player] then return end
    local cache=W.GetLocalWorkKnowledge()
    local owned=W.GetWorkProfessions()
    for _,profession in ipairs(W.WorkProfessions) do
        local id=profession[1]
        local old=books[W.player..":"..id]
        local entry=cache and cache[id]
        if entry or (old and not owned[id]) then
            local recipes={}
            if owned[id] and entry then
                for _,r in pairs(entry.recipes) do
                    if r.learned and W.LocalWorkRecipeLearned(r) then
                        recipes[#recipes+1]={recipeID=r.recipeID,itemID=r.itemID,title=r.title,category=W.Clean(W.WorkRecipeCategory(r),120),icon=r.icon or ""}
                    end
                end
            end
            table.sort(recipes,function(a,b) if a.recipeID~=b.recipeID then return a.recipeID<b.recipeID end; return a.title<b.title end)
            if not old or Content(recipes)~=Content(old.recipes) or GetServerTime()-old.scannedAt>=86400 then
                local pages,revision={{}},(W.data.clock or 0)+1
                local stamp=GetServerTime()
                for _,recipe in ipairs(recipes) do
                    local page=pages[#pages]; page[#page+1]=recipe
                    local test={member=W.player,professionID=id,revision=revision,scannedAt=stamp,page=512,total=512,recipes=page}
                    if #page>24 or #W.SerializeWorkRecipePage(test)>1800 then page[#page]=nil; pages[#pages+1]={recipe} end
                end
                if #pages<=512 then
                    for index,page in ipairs(pages) do
                        local r={member=W.player,professionID=id,revision=revision,scannedAt=stamp,page=index,total=#pages,recipes=page}
                        if W.MergeWorkRecipePage(r) and W.BroadcastWorkRecipePage then W.BroadcastWorkRecipePage(r) end
                    end
                end
            end
        end
    end
end
function W.GuildWorkRecipes(profession)
    local books=Store(); local recipes,byKey={},{}
    if not books then return recipes end
    for _,book in pairs(books) do
        if book.professionID==profession and W.roster[book.member] then
            for _,r in ipairs(book.recipes) do
                local key=r.recipeID>0 and ("r:"..r.recipeID) or (r.itemID>0 and ("i:"..r.itemID) or ("n:"..string.lower(r.title)))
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
    local out={}
    for _,r in ipairs(W.GuildWorkRecipes(recipe.professionID)) do
        if (recipe.recipeID>0 and r.recipeID==recipe.recipeID) or (recipe.recipeID==0 and recipe.itemID>0 and r.itemID==recipe.itemID)
            or (recipe.recipeID==0 and recipe.itemID==0 and string.lower(r.title)==string.lower(recipe.title)) then return r.crafters end
    end
    return out
end
