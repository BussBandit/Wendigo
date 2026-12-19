local _, W = ...
local marks = setmetatable({}, { __mode = "k" })
local scrolls = setmetatable({}, { __mode = "k" })
local browseHooked = false
local tooltip, tooltipMarker, refreshGeneration = nil, nil, 0
W.LFGMarks = marks

local function Readable(value)
    return W.IsPublic(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function PublicString(value)
    return W.IsPublic(value) and type(value) == "string" and value ~= ""
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result = pcall(fn, ...)
    if ok then return result end
end

function W.FindLFGMatch(name, guild, faction)
    if not W.ModuleEnabled("blacklist") or not W.settings.lfgHighlight then return end
    local ownFaction = W.UnitFaction("player")
    if not ownFaction or not W.IsPublic(faction) or faction ~= ownFaction then return end
    local key = PublicString(name) and W.Normalize(name)
    local guildKey = PublicString(guild) and W.NormalizeGuild(guild)
    return W.DetectionMatch(key,guildKey)
end

local function HideTooltip(marker)
    if tooltipMarker == marker then tooltip:Hide(); tooltipMarker = nil end
end

local function ShowTooltip(marker)
    if not marker:IsVisible() or not marker.record or not W.settings.lfgHighlight then HideTooltip(marker); return end
    local record = marker.record.scope=="personal" and W.FindPersonal(marker.record.name,W.Kind(marker.record)) or W.Find(marker.record.name, W.Kind(marker.record))
    if not record then HideTooltip(marker); return end
    if not tooltip then
        tooltip = CreateFrame("GameTooltip", "WendigoGamingLFGTooltip", UIParent, "GameTooltipTemplate,BackdropTemplate")
        if tooltip.NineSlice then tooltip.NineSlice:Hide() end
        tooltip:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        tooltip:SetBackdropColor(0.025, 0.025, 0.03, 0.98)
        tooltip:SetBackdropBorderColor(unpack(W.Theme.crimson))
    end
    tooltipMarker = marker
    tooltip:SetOwner(marker.warning, "ANCHOR_RIGHT")
    tooltip:SetText("Wendigo Gaming: Blacklist warning", unpack(W.Theme.bone))
    if W.Kind(record) == "guild" then
        if marker.playerName then tooltip:AddLine("Player: " .. W.DisplayName(marker.playerName), 1, 1, 1) end
        tooltip:AddLine("This player's guild is blacklisted: " .. W.DisplayName(record.name, "guild"), 1, 0.3, 0.3, true)
    else
        tooltip:AddLine("This player is blacklisted: " .. W.DisplayName(record.name), 1, 0.3, 0.3, true)
    end
    tooltip:AddLine("Reason: " .. (record.reason ~= "" and record.reason or "No reason recorded"), 1, 1, 1, true)
    tooltip:AddLine(record.scope=="personal" and "Your personal blacklist" or "Guild blacklist",0.8,0.8,0.8)
    tooltip:Show()
end

local function HideMarker(marker)
    HideTooltip(marker)
    marker.record, marker.playerName = nil, nil
    marker:Hide()
end

local function Paint(row, record, playerName, kind)
    if not row or (row.IsForbidden and row:IsForbidden()) then return end
    local marker = marks[row]
    if not record then if marker then HideMarker(marker) end; return end
    if not marker then
        marker = CreateFrame("Frame", nil, row, "BackdropTemplate")
        marker:SetPoint("TOPLEFT", 1, -1)
        marker:SetPoint("BOTTOMRIGHT", -1, 1)
        marker:EnableMouse(false)
        marker:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        marker:SetBackdropColor(0.5, 0.01, 0.03, 0.12)
        marker:SetBackdropBorderColor(unpack(W.Theme.crimson))
        local stripe = marker:CreateTexture(nil, "OVERLAY")
        stripe:SetPoint("TOPLEFT")
        stripe:SetPoint("BOTTOMLEFT")
        stripe:SetWidth(3)
        stripe:SetColorTexture(unpack(W.Theme.crimson))
         
        local warning = CreateFrame("Frame", nil, marker)
        warning:SetSize(18, 18)
        warning:SetPoint("RIGHT", row, "RIGHT", -17, 0)
        warning:EnableMouse(true)
        local icon = warning:CreateTexture(nil, "OVERLAY")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
        marker.warning = warning
        marker.record, marker.playerName = nil, nil
        warning:SetScript("OnEnter", function()
             
            if marker.kind == "who" then W.UpdateLFGWhoRow(row) else W.UpdateLFGBrowseRow(row) end
            ShowTooltip(marker)
        end)
        warning:SetScript("OnLeave", function() HideTooltip(marker) end)
        warning:SetScript("OnHide", function() HideTooltip(marker) end)
        row:HookScript("OnHide", function() HideMarker(marker) end)
        marks[row] = marker
    end
    marker.record, marker.playerName, marker.kind = record, PublicString(playerName) and playerName or nil, kind
    marker.refreshGeneration = refreshGeneration
    marker:Show()
    if tooltipMarker == marker then ShowTooltip(marker) end
end

local function PoolFaction(info, ownFaction, crossFaction)
    local faction = info.factionGroup
    if not W.IsPublic(faction) then return end
    if faction ~= nil then return faction end
     
     
    if not crossFaction then return ownFaction end
end

function W.UpdateLFGBrowseRow(row)
    if not row or (row.IsForbidden and row:IsForbidden()) then return end
    local id = row.resultID
    if not W.settings.lfgHighlight or not W.IsPublic(id) or type(id) ~= "number" or not C_LFGList then Paint(row); return end
    local info = SafeCall(C_LFGList.GetSearchResultInfo, id)
    if not Readable(info) then Paint(row); return end
    local ownFaction = W.UnitFaction("player")
    local cross = info.isCrossFactionListing
    if not W.IsPublic(cross) then Paint(row); return end
    local faction = PoolFaction(info, ownFaction, cross)
    local record = W.FindLFGMatch(info.leaderName, nil, faction)
    local matchedName = info.leaderName
    local count = info.numMembers
    if not record and W.IsPublic(count) and type(count) == "number" and count >= 1 and count <= 40 and count == math.floor(count) then
        for index = 1, count do
            local member = SafeCall(C_LFGList.GetSearchResultPlayerInfo, id, index)
            if Readable(member) then
                record = W.FindLFGMatch(member.name, nil, PoolFaction(member, ownFaction, cross))
                if record then matchedName = member.name; break end
            end
        end
    end
    Paint(row, record, matchedName, "browse")
end

function W.UpdateLFGWhoRow(row)
    if not row or (row.IsForbidden and row:IsForbidden()) then return end
    local data = SafeCall(row.GetElementData, row)
    local info = Readable(data) and data.info
    if not Readable(info) then Paint(row); return end
    Paint(row, W.FindLFGMatch(info.fullName, info.fullGuildName, PoolFaction(info, W.UnitFaction("player"), false)), info.fullName, "who")
end

function W.RefreshLFG()
    refreshGeneration = refreshGeneration + 1
    if not W.settings or not W.settings.lfgHighlight then
        for _, marker in pairs(marks) do HideMarker(marker) end
        return
    end
    for scroll, kind in pairs(scrolls) do
        if scroll:IsVisible() then
            scroll:ForEachFrame(kind == "browse" and W.UpdateLFGBrowseRow or W.UpdateLFGWhoRow)
        end
    end
     
    for _, marker in pairs(marks) do
        if marker.refreshGeneration ~= refreshGeneration then HideMarker(marker) end
    end
end

local function AttachScroll(scroll, kind)
    if not scroll or scrolls[scroll] or type(scroll.ForEachFrame) ~= "function" then return end
    scrolls[scroll] = kind
    hooksecurefunc(scroll, "Update", W.RefreshLFG)
    scroll:HookScript("OnShow", W.RefreshLFG)
end

function W.InstallLFGHooks()
    if not hooksecurefunc then return end
    if not browseHooked and type(LFGBrowseSearchEntry_Update) == "function" then
        hooksecurefunc("LFGBrowseSearchEntry_Update", W.UpdateLFGBrowseRow)
        browseHooked = true
    end
    AttachScroll(LFGBrowseFrameScrollBox or (LFGBrowseFrame and LFGBrowseFrame.ScrollBox), "browse")
    AttachScroll(LFGWhoListFrame and LFGWhoListFrame.ScrollBox, "who")
    W.RefreshLFG()
end

function W.StartLFG()
    local events = CreateFrame("Frame")
    for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "UNIT_FACTION", "WHO_LIST_UPDATE", "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then W.InstallLFGHooks()
        else W.RefreshLFG() end
    end)
    W.InstallLFGHooks()
    C_Timer.NewTicker(2, W.RefreshLFG)
end
