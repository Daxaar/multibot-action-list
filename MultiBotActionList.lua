-- Window positions are shared across this WoW account; character settings stay separate.
local function layoutSettings()
    if type(MultiBotActionListLayout) ~= "table" then MultiBotActionListLayout = {} end
    return MultiBotActionListLayout
end
local function validPosition(p)
    return type(p) == "table" and type(p.x) == "number" and type(p.y) == "number"
end
local function restorePosition(window, key, defaultX, defaultY)
    local layout = layoutSettings()
    -- Adopt the first available old per-character roster position on upgrade, without overriding shared positions.
    if key == "roster" and not validPosition(layout[key]) and type(MultiBotActionListSettings) == "table" then
        local legacy = MultiBotActionListSettings.dockPosition
        if validPosition(legacy) then layout[key] = {x=legacy.x, y=legacy.y} end
    end
    local p = layout[key]
    window:ClearAllPoints()
    if validPosition(p) then
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
    else
        window:SetPoint("CENTER", UIParent, "CENTER", defaultX or 0, defaultY or 0)
    end
end
local function savePosition(window, key)
    local left, top = window:GetLeft(), window:GetTop()
    local parentLeft, parentBottom = UIParent:GetLeft(), UIParent:GetBottom()
    if left and top and parentLeft and parentBottom then
        local p = {x=left-parentLeft, y=top-parentBottom}
        layoutSettings()[key] = p
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
        window:SetUserPlaced(false)
    end
end
local frame = CreateFrame("Frame", "MultiBotActionListFrame", UIParent)
frame:SetSize(420, 408)
frame:SetPoint("CENTER")
frame:SetFrameStrata("DIALOG")
frame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 8, right = 8, top = 8, bottom = 8 },
})
frame:EnableMouse(true)
frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:Hide()

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -5, -5)

local grip = CreateFrame("Frame", nil, frame)
grip:SetPoint("TOPLEFT", 18, -8)
grip:SetSize(360, 33)
grip:EnableMouse(true)
grip:RegisterForDrag("LeftButton")
grip:SetScript("OnDragStart", function() frame:StartMoving() end)
grip:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); savePosition(frame, frame.layoutKey or "main") end)

local title = grip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetAllPoints()
title:SetText("MultiBot Action List")

local character = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
character:SetPoint("TOPLEFT", 24, -52)

local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("BOTTOMLEFT", 25, 20)
status:SetPoint("RIGHT", frame, "RIGHT", -25, 0)
status:SetJustifyH("LEFT")

local back = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
back:SetSize(70, 22)
back:SetPoint("TOPRIGHT", -22, -48)
back:SetText("Back")

local inspect = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
inspect:SetPoint("TOPLEFT", 23, -253)
inspect:SetSize(24, 24)
local inspectLabel = inspect:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
inspectLabel:SetPoint("LEFT", inspect, "RIGHT", 4, 0)
inspectLabel:SetText("Open character pane with bags")
inspect:SetScript("OnClick", function(self)
    MultiBotActionListSettings.openInspect = not not self:GetChecked()
end)

local scroll = CreateFrame("ScrollFrame", "MultiBotActionListScroll", frame, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 23, -82)
scroll:SetPoint("BOTTOMRIGHT", -41, 43)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(356, 1)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local offset = math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 56))
    self:SetVerticalScroll(offset)
    MultiBotActionListScrollScrollBar:SetValue(offset)
end)

local pages = {
    main = {
        {"Inventory", "Open bags, personal bank or guild bank.", "inventory"},
        {"Commands", "Send movement and combat orders to a bot or party.", "commands"},
        {"Quests", "Open the existing MultiBot quest log.", "Toggle"},
        {"Spellbook", "Browse the selected bot's spells.", "Spellbook"},
        {"Role Selection", "Open the bot's specialization and build choices.", "RoleSelection"},
    },
    inventory = {
        {"Bags", "Open the existing inventory and item controls.", "RequestBotInventory"},
        {"Personal bank", "Open the existing personal bank window.", "OpenBotBank"},
        {"Guild bank", "Open the existing guild bank window.", "OpenBotGuildBank"},
    },
    commands = {
        {"Follow me", "Ask the selected bot to follow its master.", "follow"},
        {"Stay here", "Ask the selected bot to hold position.", "stay"},
        {"Attack my target", "Resume following, then attack your current target.", "attack"},
        {"Flee", "Ask the selected bot to flee toward its master.", "flee"},
        {"List combat strategies", "Ask the selected bot to list its strategies.", "co ?"},
    },
}

local page, selected = "characters", nil
local roster, rows, tiles = {}, {}, {}
local partyCommands = false
local lightweight = false
local reopenCompact = false
local partyShortcut = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
partyShortcut:SetSize(115, 22)
partyShortcut:SetPoint("TOPRIGHT", -22, -44)
partyShortcut:SetText("Party commands")

local function refreshRoster()
    local current = {}
    local function add(unit)
        local name = UnitName(unit)
        if name and name ~= UNKNOWNOBJECT and not UnitIsUnit(unit, "player")
            and UnitIsConnected(unit) then
            local _, class = UnitClass(unit)
            current[#current + 1] = {name = name, class = class, unit = unit}
        end
    end
    local raid = GetNumRaidMembers()
    local prefix = raid > 0 and "raid" or "party"
    for i = 1, raid > 0 and raid or GetNumPartyMembers() do
        add(prefix .. i)
    end
    table.sort(current, function(a, b) return a.name < b.name end)
    roster = current
    for _, member in ipairs(roster) do
        if member.name == selected then return end
    end
    if selected then
        selected = nil
        if page ~= "commands" then page = "characters" end
        status:SetText("")
    end
end

local party = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
party:SetSize(24, 24)
party:SetPoint("RIGHT", back, "LEFT", -63, 0)
local partyLabel = party:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
partyLabel:SetPoint("LEFT", party, "RIGHT", 2, 0)
partyLabel:SetText("Party")

local compactButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
compactButton:SetSize(72, 22)
compactButton:SetPoint("RIGHT", party, "LEFT", -8, 0)
compactButton:SetText("Compact")

local compactClose = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
compactClose:SetSize(22, 22)
compactClose:SetPoint("LEFT", back, "RIGHT", 1, 0)
compactClose:Hide()
compactClose:SetScript("OnClick", function()
    reopenCompact = true
    frame:Hide()
end)

local function updateWindowLayout(small)
    frame:SetFrameStrata(small and "BACKGROUND" or "DIALOG")
    local width = small and 188 or 420
    local padding = small and 6 or 23
    frame:SetSize(width, small and 158 or 408)
    local layoutKey = small and "commands" or "main"
    if frame.layoutKey ~= layoutKey then
        frame.layoutKey = layoutKey
        restorePosition(frame, layoutKey, small and -110 or 0, 0)
    end
    frame:SetBackdropColor(1, 1, 1, small and 0 or 1)
    frame:SetBackdropBorderColor(1, 1, 1, small and 0 or 1)
    grip:ClearAllPoints()
    grip:SetPoint("TOPLEFT", small and 4 or 18, small and 0 or -8)
    grip:SetSize(small and 91 or 360, small and 24 or 33)
    character:ClearAllPoints()
    character:SetPoint("TOPLEFT", small and 6 or 24, small and -7 or -52)
    back:ClearAllPoints()
    back:SetPoint("TOPRIGHT", small and -3 or -22, small and -3 or -48)
    back:SetSize(small and 42 or 70, 22)
    party:ClearAllPoints()
    party:SetPoint("RIGHT", back, "LEFT", small and -34 or -63, 0)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", padding, small and -30 or -82)
    scroll:SetPoint("BOTTOMRIGHT", small and -6 or -41, small and 5 or 43)
    content:SetWidth(small and 176 or 356)
    if small then
        compactClose:Show()
        close:Hide()
        title:Hide()
        status:Hide()
    else
        compactClose:Hide()
        close:Show()
        title:Show()
        status:Show()
    end
end

local renderedPage
local function render()
    local choosing = page == "characters"
    local small = page == "commands" and lightweight
    updateWindowLayout(small)
    if page == "commands" and not small then compactButton:Show() else compactButton:Hide() end
    if choosing then partyShortcut:Show() else partyShortcut:Hide() end
    if choosing then
        character:SetText(#roster == 0 and "No online group members" or "Choose a character")
    else
        character:SetText((page == "commands" and partyCommands and "") or selected
            or (small and "No character" or "No character selected"))
    end
    for i, tile in ipairs(tiles) do
        local member = choosing and roster[i]
        if member then
            local color = RAID_CLASS_COLORS[member.class] or {r = 0.4, g = 0.4, b = 0.4}
            tile:SetBackdropColor(color.r * 0.52, color.g * 0.52, color.b * 0.52, 1)
            tile:SetBackdropBorderColor(color.r, color.g, color.b, 1)
            tile.label:SetText(member.name)
            tile:Show()
        else
            tile:Hide()
        end
    end
    if page == "inventory" then
        inspect:SetChecked(MultiBotActionListSettings.openInspect == true)
        inspect:Show()
    else
        inspect:Hide()
    end
    if page == "commands" then
        party:SetChecked(partyCommands)
        party:Show()
    else
        party:Hide()
    end
    if choosing then
        back:Hide()
    else
        back:SetText(page == "main" and "Characters" or "Back")
        back:Show()
    end
    title:SetText((choosing or page == "main") and "MultiBot Action List" or
        (page == "inventory" and "Inventory" or "Commands"))
    local actions = pages[page]
    local compact = page == "commands" and (partyCommands or small)
    local rowHeight = small and 26 or (compact and 28 or 51)
    local rowStep = rowHeight + 5
    local count = actions and #actions or 0
    if small then count = count - 1 end
    content:SetHeight(count > 0 and (count * rowStep - 5) or 1)
    local layout = small and "lightweight" or (compact and "partyCommands" or page)
    if layout ~= renderedPage then
        scroll:SetVerticalScroll(0)
        MultiBotActionListScrollScrollBar:SetValue(0)
        renderedPage = layout
    end
    if choosing then scroll:Hide() else scroll:Show() end
    local bar = MultiBotActionListScrollScrollBar
    if small then bar:Hide() else bar:Show() end
    for i, button in ipairs(rows) do
        local action = i <= count and actions[i]
        if action then
            button.label:SetText(action[1])
            button:SetPoint("TOPLEFT", 0, -(i - 1) * rowStep)
            button:SetSize(small and 176 or 356, rowHeight)
            if compact then
                button.detail:Hide()
            else
                button.detail:SetText(action[2])
                button.detail:Show()
            end
            button:Show()
        else
            button:Hide()
        end
    end
end

compactButton:SetScript("OnClick", function()
    lightweight = true
    render()
end)

partyShortcut:SetScript("OnClick", function()
    page, partyCommands = "commands", true
    status:SetText("")
    render()
end)

party:SetScript("OnClick", function(self)
    partyCommands = not not self:GetChecked()
    if not partyCommands then
        refreshRoster()
        for _, member in ipairs(roster) do
            if UnitIsUnit("target", member.unit) then
                selected = member.name
                break
            end
        end
    end
    status:SetText("")
    render()
end)

local function openBags(name)
    if not MultiBot.RequestBotInventory then return false end
    if MultiBotActionListSettings.openInspect or not InspectUnit then
        return MultiBot.RequestBotInventory(name)
    end

    -- MultiBot opens the character pane synchronously inside its bag opener.
    local originalInspect = InspectUnit
    local botUnit = MultiBot.toUnit and MultiBot.toUnit(name)
    if not botUnit then return MultiBot.RequestBotInventory(name) end
    InspectUnit = function(unit, ...)
        if unit ~= botUnit and not UnitIsUnit(unit, botUnit) then
            return originalInspect(unit, ...)
        end
    end
    local ok, result = pcall(MultiBot.RequestBotInventory, name)
    InspectUnit = originalInspect
    if not ok then error(result, 0) end
    return result
end

local pendingAttack = {}

local function sendCommand(action, name)
    pendingAttack[name] = nil
    if action ~= "attack" then
        SendChatMessage(action, "WHISPER", nil, name)
        status:SetText("Whisper sent to " .. name .. ".")
        return
    end

    local target = UnitGUID("target")
    if not target or not UnitCanAttack("player", "target") then
        status:SetText("Select an attackable target first.")
        return
    end

    local order = {}
    pendingAttack[name] = order
    SendChatMessage("follow", "WHISPER", nil, name)
    status:SetText("Resuming follow for " .. name .. "...")
    MultiBot.TimerAfter(1, function()
        if pendingAttack[name] ~= order then return end
        pendingAttack[name] = nil
        if UnitGUID("target") ~= target or not UnitCanAttack("player", "target") then
            if selected == name then status:SetText("Attack cancelled because the target changed.") end
            return
        end
        SendChatMessage("attack", "WHISPER", nil, name)
        if selected == name then status:SetText("Attack sent to " .. name .. ".") end
    end)
end

local pendingPartyAttack
local function sendPartyCommand(action)
    pendingPartyAttack = nil
    if GetNumPartyMembers() == 0 or GetNumRaidMembers() > 0 then
        status:SetText("Party commands require a regular party.")
        return
    end
    if action == "co ?" then
        SendChatMessage(action, "PARTY")
        status:SetText("Asked the party for combat strategies.")
        return
    end
    if not MultiBot.ActionToGroup then return end
    if action ~= "attack" then
        local sent = MultiBot.ActionToGroup(action)
        status:SetText(sent and "Party order sent." or "Party order unavailable.")
        return
    end

    local target = UnitGUID("target")
    if not target or not UnitCanAttack("player", "target") then
        status:SetText("Select an attackable target first.")
        return
    end
    local order = {}
    pendingPartyAttack = order
    if not MultiBot.ActionToGroup("follow", function(result)
        if pendingPartyAttack ~= order then return end
        pendingPartyAttack = nil
        if type(result) ~= "table" or result.status ~= "ok" or (tonumber(result.succeeded) or 0) == 0 then
            status:SetText("Party follow was not confirmed.")
            return
        end
        if GetNumPartyMembers() == 0 or GetNumRaidMembers() > 0 or
            UnitGUID("target") ~= target or not UnitCanAttack("player", "target") then
            status:SetText("Party attack cancelled because the party or target changed.")
            return
        end
        local sent = MultiBot.ActionToGroup("do attack my target")
        status:SetText(sent and "Party attack sent." or "Party attack unavailable.")
    end) then
        pendingPartyAttack = nil
        status:SetText("Party follow unavailable.")
    end
end

local function activate(index, button)
    local action = pages[page][index][3]
    if pages[action] then
        page = action
        status:SetText("")
        render()
        return
    end
    if action == "Toggle" then
        if MultiBot.QuestLogFrame and MultiBot.QuestLogFrame.Toggle then
            MultiBot.QuestLogFrame:Toggle()
        else
            status:SetText("The MultiBot quest log is unavailable.")
        end
        return
    end
    refreshRoster()
    render()
    if page == "commands" then
        if partyCommands or IsAltKeyDown() then
            sendPartyCommand(action)
        elseif selected then
            sendCommand(action, selected)
        end
        return
    end
    if not selected then
        status:SetText("Choose your bot from the group list first.")
        return
    end
    if action == "Spellbook" then
        local comm = MultiBot.Comm
        if comm and comm.RequestSpellbook and comm.RequestSpellbook(selected) then
            status:SetText("Requested spellbook for " .. selected .. ".")
        else
            status:SetText("The spellbook requires an active MultiBot Bridge connection.")
        end
    elseif action == "RoleSelection" then
        local spec = MultiBot.spec
        local unit = MultiBot.toUnit and MultiBot.toUnit(selected)
        local _, class
        if unit then _, class = UnitClass(unit) end
        local anchor = type(button) == "table" and button[0] or button
        if not spec or not spec.RequestList or not class or type(anchor) ~= "userdata" then
            status:SetText("MultiBot's specialization picker is unavailable.")
        elseif spec.busy then
            status:SetText("MultiBot is busy applying a build.")
        else
            local name = selected
            local className = class == "DEATHKNIGHT" and "DeathKnight" or class:lower()
            spec:RequestList(name, { anchor, getClass = function() return className end })
            local request = spec.pending
            if not request then
                status:SetText("Could not request builds. Check MultiBot Bridge.")
                return
            end
            status:SetText("Requesting builds for " .. name .. "...")
            MultiBot.TimerAfter(8, function()
                if selected ~= name or page ~= "main" then return end
                if spec.dropdown and spec.dropdown:IsShown() then
                    status:SetText("")
                elseif spec.pending == request or #request.specs == 0 then
                    status:SetText("No builds returned for " .. name .. ".")
                end
            end)
        end
    elseif action == "RequestBotInventory" then
        if openBags(selected) ~= false then
            status:SetText("Opened bags for " .. selected .. ".")
        else
            status:SetText("MultiBot could not load those bags.")
        end
    elseif MultiBot[action] and MultiBot[action](selected) ~= false then
        status:SetText("")
    else
        status:SetText("MultiBot could not open that window.")
    end
end

local rowCount = 0
for _, actions in pairs(pages) do
    rowCount = math.max(rowCount, #actions)
end
for i = 1, rowCount do
    local index = i
    local button = CreateFrame("Button", nil, content)
    button:SetPoint("TOPLEFT", 0, -(i - 1) * 56)
    button:SetSize(356, 51)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    button:SetBackdropColor(0.20, 0.15, 0.09, 0.65)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.label:SetPoint("TOPLEFT", 10, -8)
    button.detail = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.detail:SetPoint("TOPLEFT", button.label, "BOTTOMLEFT", 0, -5)
    button:SetScript("OnClick", function(self) activate(index, self) end)
    rows[i] = button
end

for i = 1, 40 do
    local index = i
    local tile = CreateFrame("Button", nil, frame)
    tile:SetPoint("TOPLEFT", 24 + math.floor((i - 1) / 10) * 94, -72 - ((i - 1) % 10) * 27)
    tile:SetSize(88, 22)
    tile:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    tile:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    tile.label = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tile.label:SetPoint("TOPLEFT", 2, -2)
    tile.label:SetPoint("BOTTOMRIGHT", -2, 2)
    tile:SetScript("OnEnter", function(self)
        local member = roster[index]
        if member then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(member.name)
            GameTooltip:Show()
        end
    end)
    tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tile:SetScript("OnClick", function()
        local member = roster[index]
        if not member then return end
        selected = member.name
        page = "main"
        GameTooltip:Hide()
        status:SetText("")
        render()
    end)
    tiles[i] = tile
end

back:SetScript("OnClick", function()
    if lightweight and page == "commands" then
        lightweight = false
    else
        page = (page == "main" or not selected) and "characters" or "main"
    end
    status:SetText("")
    render()
end)

local syncAutoDock, checkAutoDockAfterGroupChange, refreshCompactControls, refreshRosterAppearance
local autoOpened = false
local healthBarDimensions = {
    healthBarWidth = {default = 104, min = 64, max = 240},
    healthBarHeight = {default = 22, min = 14, max = 48},
}
local function settings()
    if type(MultiBotActionListSettings) ~= "table" then
        MultiBotActionListSettings = {}
    end
    if MultiBotActionListSettings.autoTarget == nil then
        MultiBotActionListSettings.autoTarget = true
    end
    if MultiBotActionListSettings.autoRoster == nil then MultiBotActionListSettings.autoRoster = true end
    if MultiBotActionListSettings.keepCompactTogether == nil then MultiBotActionListSettings.keepCompactTogether = true end
    return MultiBotActionListSettings
end

local function healthBarDimension(key, value)
    local limits = healthBarDimensions[key]
    local number = tonumber(value)
    if not number then return limits.default end
    return math.max(limits.min, math.min(limits.max, math.floor(number + 0.5)))
end

local function syncTarget()
    if not settings().autoTarget then return end
    if UnitExists("target") and not UnitCanAttack("player", "target") then
        for _, member in ipairs(roster) do
            if UnitIsUnit("target", member.unit) then
                selected = member.name
                partyCommands = false
                return
            end
        end
    end
    partyCommands = true
end

local options = CreateFrame("Frame", "MultiBotActionListOptions", UIParent)
options.name = "MultiBot Action List"
local optionsTitle = options:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
optionsTitle:SetPoint("TOPLEFT", 16, -16)
optionsTitle:SetText(options.name)

local autoTarget = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
autoTarget:SetPoint("TOPLEFT", 16, -55)
autoTarget:SetSize(24, 24)
local autoTargetLabel = autoTarget:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
autoTargetLabel:SetPoint("LEFT", autoTarget, "RIGHT", 5, 0)
autoTargetLabel:SetText("Use my friendly target for commands")
local explanation = options:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
explanation:SetPoint("TOPLEFT", 45, -84)
explanation:SetPoint("RIGHT", options, "RIGHT", -20, 0)
explanation:SetJustifyH("LEFT")
explanation:SetText("Target an online group member to command them. Other targets, or no target, switch commands to Party.")

local autoRoster = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
autoRoster:SetPoint("TOPLEFT", 16, -129)
autoRoster:SetSize(24, 24)
local autoRosterLabel = autoRoster:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
autoRosterLabel:SetPoint("LEFT", autoRoster, "RIGHT", 5, 0)
autoRosterLabel:SetText("Automatically open compact bot roster")
local rosterExplanation = options:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
rosterExplanation:SetPoint("TOPLEFT", 45, -158)
rosterExplanation:SetPoint("RIGHT", options, "RIGHT", -20, 0)
rosterExplanation:SetJustifyH("LEFT")
rosterExplanation:SetText("Open when a bot joins your party or raid, including after reload. Remembers the last position.")
autoRoster:SetScript("OnClick", function(self)
    settings().autoRoster = not not self:GetChecked()
    if checkAutoDockAfterGroupChange then checkAutoDockAfterGroupChange(true) end
end)

local keepTogether = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
keepTogether:SetPoint("TOPLEFT", 16, -202)
keepTogether:SetSize(24, 24)
local keepTogetherLabel = keepTogether:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
keepTogetherLabel:SetPoint("LEFT", keepTogether, "RIGHT", 5, 0)
keepTogetherLabel:SetText("Keep compact roster and commands open together")
local togetherExplanation = options:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
togetherExplanation:SetPoint("TOPLEFT", 45, -231)
togetherExplanation:SetPoint("RIGHT", options, "RIGHT", -20, 0)
togetherExplanation:SetJustifyH("LEFT")
togetherExplanation:SetText("Use Commands on the roster or /mbcommands to open the compact command window independently.")
keepTogether:SetScript("OnClick", function(self)
    settings().keepCompactTogether = not not self:GetChecked()
    if refreshCompactControls then refreshCompactControls() end
end)

local showLevel = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
showLevel:SetPoint("TOPLEFT", 16, -271)
showLevel:SetSize(24, 24)
local showLevelLabel = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
showLevelLabel:SetPoint("LEFT", showLevel, "RIGHT", 5, 0)
showLevelLabel:SetText("Show level next to roster role")
showLevel:SetScript("OnClick", function(self)
    settings().showRosterLevel = not not self:GetChecked()
    if refreshRosterAppearance then refreshRosterAppearance() end
end)

local showSelf = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
showSelf:SetPoint("TOPLEFT", 16, -365)
showSelf:SetSize(24, 24)
local showSelfLabel = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
showSelfLabel:SetPoint("LEFT", showSelf, "RIGHT", 5, 0)
showSelfLabel:SetText("Show my character first in the compact roster")
showSelf:SetScript("OnClick", function(self)
    settings().showSelf = not not self:GetChecked()
    if not settings().showSelf then StaticPopup_Hide("MULTIBOT_ACTION_LIST_SELF_DISCARD") end
    if refreshRosterAppearance then refreshRosterAppearance() end
end)

local function dimensionField(key, title, x)
    local label = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, -316)
    label:SetText(title)
    local input = CreateFrame("EditBox", nil, options, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 6, -7)
    input:SetSize(64, 23)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetMaxLetters(3)
    local function readSetting()
        input:SetText(tostring(healthBarDimension(key, settings()[key])))
    end
    input:SetScript("OnEditFocusLost", function(self)
        local value = tonumber(self:GetText())
        if value then
            settings()[key] = healthBarDimension(key, value)
            if refreshRosterAppearance then refreshRosterAppearance() end
        end
        readSetting()
    end)
    input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEscapePressed", function(self) readSetting(); self:ClearFocus() end)
    return readSetting
end

local loadHealthBarWidth = dimensionField("healthBarWidth", "Health bar width", 24)
local loadHealthBarHeight = dimensionField("healthBarHeight", "Health bar height", 170)
options:SetScript("OnShow", function()
    autoTarget:SetChecked(settings().autoTarget == true)
    autoRoster:SetChecked(settings().autoRoster == true)
    keepTogether:SetChecked(settings().keepCompactTogether == true)
    showLevel:SetChecked(settings().showRosterLevel == true)
    showSelf:SetChecked(settings().showSelf == true)
    loadHealthBarWidth()
    loadHealthBarHeight()
end)
autoTarget:SetScript("OnClick", function(self)
    settings().autoTarget = not not self:GetChecked()
    refreshRoster()
    syncTarget()
    if frame:IsShown() then render() end
end)
InterfaceOptions_AddCategory(options)

frame:RegisterEvent("PARTY_MEMBERS_CHANGED")
frame:RegisterEvent("RAID_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" and not settings().autoTarget then return end
    if frame:IsShown() then
        refreshRoster()
        syncTarget()
        render()
    end
end)

SLASH_MULTIBOTACTIONLIST1 = "/mbmenu"
SlashCmdList.MULTIBOTACTIONLIST = function(input)
    settings()

    lightweight = false
    local requested = (input or ""):match("^%s*(.-)%s*$")
    local explicit = requested ~= ""
    if reopenCompact and not explicit and not frame:IsShown() then
        reopenCompact = false
        refreshRoster()
        page, lightweight, partyCommands = "commands", true, true
        status:SetText("")
        render()
        frame:Show()
        return
    end
    local lookup = explicit and requested:lower()
    refreshRoster()
    if not explicit then syncTarget() end

    for _, member in ipairs(roster) do
        local matches = explicit and member.name:lower() == lookup
        if matches or (not explicit and UnitIsUnit("target", member.unit)) then
            selected, page = member.name, "main"
            if explicit and settings().autoTarget then partyCommands = false end
            status:SetText("")
            render()
            frame:Show()
            return
        end
    end

    if not explicit and frame:IsShown() then
        frame:Hide()
        return
    end

    page, selected = "characters", nil
    status:SetText(explicit and "No online group member by that name." or "")
    render()
    frame:Show()
end

SLASH_MULTIBOTACTIONLISTSETTINGS1 = "/mbmenusettings"
SlashCmdList.MULTIBOTACTIONLISTSETTINGS = function()
    InterfaceOptionsFrame_OpenToCategory(options)
    InterfaceOptionsFrame_OpenToCategory(options)
end

-- Small persistent roster using the same bridge as the full menu.
local dock = CreateFrame("Frame", "MultiBotCompactRoster", UIParent)
dock:SetPoint("CENTER", UIParent, "CENTER", 240, 0)
dock:SetFrameStrata("MEDIUM")
dock:SetMovable(true)
dock:SetClampedToScreen(true)
dock:Hide()

local handle = CreateFrame("Button", nil, dock)
handle:SetPoint("TOPLEFT")
handle:SetSize(150, 18)
handle:SetNormalFontObject(GameFontNormalSmall)
handle:SetText("Bot roster")
handle:RegisterForDrag("LeftButton")
handle:SetScript("OnDragStart", function() dock:StartMoving() end)
local positionRestored = false
local function restoreDockPosition()
    if positionRestored then return end
    positionRestored = true
    restorePosition(dock, "roster", 240, 0)
end
handle:SetScript("OnDragStop", function()
    dock:StopMovingOrSizing()
    savePosition(dock, "roster")
end)
local dockClose = CreateFrame("Button", nil, dock, "UIPanelCloseButton")
dockClose:SetPoint("TOPRIGHT", 3, 3)
dockClose:SetSize(21, 21)

local slots, snapshots, queued = {}, {}, {}
local active, sequence, nextSend, nextRoles = nil, 0, 0, 0
local discardRequest, destroyToken, bulkRequested
local refreshDiscardPreview
local function notice(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffedbf64MultiBot Action List:|r " .. message)
end

local function roleFor(name)
    local state = MultiBot.bridge and MultiBot.bridge.states
    local entry = state and state[name:lower()]
    if not entry or not entry.combat or entry.combat == "" then return "?" end
    local strategies = {}
    for value in entry.combat:lower():gmatch("[^,]+") do
        strategies[value:match("^%s*(.-)%s*$")] = true
    end
    if strategies.tank or strategies.bear or strategies.prot or strategies.protection or strategies["blood tank"] then return "T" end
    if strategies.heal or strategies.healer or strategies.holy or strategies.restoration or strategies["holy heal"] or strategies["discipline heal"] or strategies.resto then return "H" end
    return "D"
end

local function partyMember(name)
    for _, member in ipairs(roster) do
        if member.name == name and UnitName(member.unit) == name and UnitIsConnected(member.unit) then return true end
    end
    return false
end

local function forgetSnapshot(name)
    snapshots[name] = nil
    if partyMember(name) and dock:IsShown() then queued[name] = true end
end

local function queueSnapshot(name)
    if active and active.name == name or not partyMember(name) then return end
    queued[name] = true
end

local itemLookup = CreateFrame("GameTooltip", "MultiBotActionListItemLookup", UIParent, "GameTooltipTemplate")
-- Wrath tool-category items, fishing poles and profession kits, including plain rods.
local protectedTools = {}
for _, id in ipairs({
    756, 778, 1819, 1893, 1959, 2901, 4471, 5175, 5176, 5177, 5178, 5956,
    6217, 6218, 6219, 6256, 6338, 6339, 6365, 6366, 6367, 7005, 9149, 9465,
    10498, 11128, 11130, 11144, 11145, 12221, 12225, 12709, 13503, 15454,
    15846, 16206, 16207, 19022, 19901, 19970, 20723, 20815, 20824, 22461,
    22462, 22463, 23875, 23876, 23877, 25843, 25844, 25845, 25978, 30855,
    31080, 35748, 35749, 35750, 35751, 36726, 37358, 39505, 40772, 40892,
    40893, 41125, 41615, 41741, 41745, 43651, 44050, 44322, 44323, 44324,
    44451, 44452, 45120, 45858, 45991, 45992,
}) do protectedTools[id] = true end

local function cheapest(snapshot, greyStacks)
    local grey, white, unknown
    for _, item in ipairs(snapshot.items) do
        if not protectedTools[item.id] then
            local name, link, quality, _, _, category, _, _, equipSlot, _, price = GetItemInfo(item.id)
            if not name or quality == nil or price == nil then
                itemLookup:SetOwner(UIParent, "ANCHOR_NONE")
                itemLookup:SetHyperlink("item:" .. item.id)
                itemLookup:Hide()
                unknown = true
            elseif category ~= (ITEM_CLASS_QUEST or "Quest") and
                (quality == 0 or (quality == 1 and price > 0 and equipSlot == "")) then
                local value = price * item.count
                local candidate = {name = name, link = link, count = item.count, value = value, unitValue = price,
                                   bag = item.bag, slot = item.slot, id = item.id, slotLink = item.slotLink}
                if greyStacks and quality == 0 then greyStacks[#greyStacks + 1] = candidate end
                local best = white
                if quality == 0 then best = grey end
                if not best or value < best.value or (value == best.value and item.bag * 256 + item.slot < best.bag * 256 + best.slot) then
                    if quality == 0 then grey = candidate else white = candidate end
                end
            end
        end
    end
    if unknown then return nil, "Loading item details...", true end
    return grey or white, "No eligible grey or white bag items."
end

local function freshSnapshot(name)
    local snapshot = snapshots[name]
    if snapshot and GetTime() - snapshot.at < 15 then return snapshot end
end

local discardJob
local function coin(value)
    return value == 0 and "0 copper" or GetCoinTextureString(value)
end

local function finishDiscard(reason)
    local job = discardJob
    if not job then return end
    discardJob = nil
    if reason then notice("Discard stopped for " .. job.name .. ": " .. reason .. ".") end
    if job.bulk then
        notice(job.name .. ": discarded " .. job.count .. " item(s) in " .. job.stacks .. " stack(s). Total vendor value: " .. coin(job.total) .. ".")
    end
    forgetSnapshot(job.name)
    if refreshDiscardPreview then refreshDiscardPreview() end
end

local function sendNextDiscard()
    local job = discardJob
    if not job or destroyToken then return end
    local item = job.items[job.index]
    if not item then finishDiscard(); return end
    if job.cancelled or not dock:IsShown() or not partyMember(job.name) then finishDiscard("roster closed or bot left the group"); return end
    local comm = MultiBot.Comm
    if not comm or not comm.RunInventoryItemDestroy or protectedTools[item.id] then
        finishDiscard("item or bridge unavailable")
        return
    end
    destroyToken = comm.RunInventoryItemDestroy(job.name, item.bag, item.slot, item.id, item.count)
    if not destroyToken then finishDiscard("bridge rejected the request") end
end

local function executeDiscard(data)
    if not data or discardJob or not partyMember(data.name) or freshSnapshot(data.name) ~= data.snapshot then
        notice("The bag preview expired or the bot left your group. Try again.")
        return
    end
    discardJob = {name = data.name, items = data.items or {data.item}, bulk = data.items ~= nil,
                  index = 1, count = 0, stacks = 0, total = 0}
    sendNextDiscard()
end

StaticPopupDialogs.MULTIBOT_ACTION_LIST_DISCARD = {
    text = "Permanently discard %s from %s?",
    button1 = DELETE or "Delete",
    button2 = CANCEL,
    timeout = 15,
    hideOnEscape = true,
    OnAccept = function(_, data) executeDiscard(data) end,
}

local function confirmDiscard(data)
    local label = data.items and ("all " .. #data.items .. " eligible grey stacks") or (data.item.count .. " x " .. data.item.name)
    StaticPopup_Show("MULTIBOT_ACTION_LIST_DISCARD", label, data.name, data)
end

local function offerDiscard(snapshot, bulk)
    if not partyMember(snapshot.name) then return end
    if bulk then
        local greyStacks = {}
        local _, reason, loading = cheapest(snapshot, greyStacks)
        if loading then notice(reason .. " Right-click again once loaded."); return end
        if #greyStacks == 0 then notice("No eligible grey stacks for " .. snapshot.name .. "."); return end
        local data = {name = snapshot.name, items = greyStacks, snapshot = snapshot}
        if settings().confirmDiscard == false then executeDiscard(data) else confirmDiscard(data) end
        return
    end
    local item, reason = cheapest(snapshot)
    if not item then notice(reason); return end
    confirmDiscard({name = snapshot.name, item = item, snapshot = snapshot})
end

local function playerBags(includeItems)
    local snapshot = {name = UnitName("player"), items = {}, free = 0}
    for bag = 0, NUM_BAG_SLOTS do
        snapshot.free = snapshot.free + (GetContainerNumFreeSlots(bag) or 0)
        if includeItems then
            for slot = 1, GetContainerNumSlots(bag) do
                local link = GetContainerItemLink(bag, slot)
                local _, count, locked = GetContainerItemInfo(bag, slot)
                local id = link and tonumber(link:match("item:(%d+)"))
                if id and count and count > 0 and not locked then
                    snapshot.items[#snapshot.items + 1] = {
                        bag = bag, slot = slot, id = id, count = count, slotLink = link,
                    }
                end
            end
        end
    end
    return snapshot
end

local function discardPlayerItems(data)
    if not dock:IsShown() or not settings().showSelf or data.name ~= UnitName("player") then return end
    local stacks, count, total = 0, 0, 0
    for _, item in ipairs(data.items or {data.item}) do
        local _, currentCount, locked = GetContainerItemInfo(item.bag, item.slot)
        if GetCursorInfo() or locked or currentCount ~= item.count
            or GetContainerItemLink(item.bag, item.slot) ~= item.slotLink then
            notice("Discard stopped. Your cursor is occupied or the bag contents changed.")
            break
        end
        PickupContainerItem(item.bag, item.slot)
        local kind, id = GetCursorInfo()
        if kind ~= "item" or id ~= item.id then
            ClearCursor()
            notice("Discard stopped. Could not verify the item on the cursor.")
            break
        end
        DeleteCursorItem()
        if GetCursorInfo() then
            ClearCursor()
            notice("Discard stopped. The client did not delete the item.")
            break
        end
        stacks, count, total = stacks + 1, count + item.count, total + item.value
        if not data.items then
            notice("Discarded " .. item.count .. " x " .. item.name .. ". Vendor value: " .. coin(item.value) .. ".")
        end
    end
    if data.items then
        notice("Discarded " .. count .. " item(s) in " .. stacks .. " stack(s). Total vendor value: " .. coin(total) .. ".")
    end
end

StaticPopupDialogs.MULTIBOT_ACTION_LIST_SELF_DISCARD = {
    text = "Permanently discard %s from your bags?",
    button1 = DELETE or "Delete",
    button2 = CANCEL,
    timeout = 15,
    hideOnEscape = true,
    OnAccept = function(_, data) discardPlayerItems(data) end,
}

local discardHover
local function discardPlayer(mouseButton)
    if StaticPopup_Visible("MULTIBOT_ACTION_LIST_SELF_DISCARD") then return end
    local snapshot = playerBags(true)
    local bulk = mouseButton == "RightButton"
    local items = bulk and {} or nil
    local item, reason, loading = cheapest(snapshot, items)
    if loading then notice(reason); return end
    if bulk and #items == 0 then notice("No eligible grey stacks in your bags."); return end
    if not bulk then
        local hover = discardHover
        if hover and hover.isPlayer and hover.data then item = hover.data.item end
        if not item then notice(reason); return end
        if settings().confirmDiscard == false and not (hover and hover.isPlayer and hover.data) then
            notice("Wait for the item preview, then click again to discard.")
            return
        end
    end
    local data = {name = snapshot.name, items = items, item = item}
    if settings().confirmDiscard == false then
        discardPlayerItems(data)
    else
        local label = bulk and ("all " .. #items .. " eligible grey stacks") or (item.count .. " x " .. item.name)
        StaticPopup_Show("MULTIBOT_ACTION_LIST_SELF_DISCARD", label, nil, data)
    end
end
refreshDiscardPreview = function()
    local hover = discardHover
    if not hover or GameTooltip:GetOwner() ~= hover.button then return end
    if not hover.isPlayer and not partyMember(hover.name) then return end
    local snapshot = hover.isPlayer and playerBags(true) or freshSnapshot(hover.name)
    local item, reason, loading
    if snapshot then item, reason, loading = cheapest(snapshot) end
    hover.retryAt = loading and (GetTime() + 1) or nil
    hover.data = item and {name = hover.name, item = item, snapshot = snapshot} or nil
    if item then
        GameTooltip:SetHyperlink(item.link or ("item:" .. item.id))
        GameTooltip:AddLine("Discard " .. item.count .. " from " .. hover.name, 1, 0.72, 0.28)
        GameTooltip:AddLine(settings().confirmDiscard == false and "Click to discard immediately." or "Click to confirm discard.", 1, 1, 1)
    else
        GameTooltip:SetText(reason or "Reading bot bags...")
    end
    GameTooltip:AddLine("Right-click to discard eligible grey stacks.", 1, 1, 1)
    GameTooltip:Show()
end

local function discard(name, mouseButton)
    local comm = MultiBot.Comm
    if not comm or not comm.IsInventoryItemDestroyCapable or not comm.IsInventoryItemDestroyCapable() then
        notice("This bridge does not currently support discarding bot items.")
        return
    end
    if discardJob or discardRequest or StaticPopup_Visible("MULTIBOT_ACTION_LIST_DISCARD") then return end
    bulkRequested = mouseButton == "RightButton"
    if bulkRequested then
        discardRequest = name
        queueSnapshot(name)
        return
    end
    local preview = discardHover and discardHover.data
    if preview and preview.name == name and freshSnapshot(name) == preview.snapshot then
        if settings().confirmDiscard == false then executeDiscard(preview) else confirmDiscard(preview) end
    elseif settings().confirmDiscard == false then
        queueSnapshot(name)
        notice("Wait for the item preview, then click again to discard.")
    else
        discardRequest = name
        queueSnapshot(name)
    end
end

local function showQuests(name)
    local comm = MultiBot.Comm
    if not comm or not comm.RequestQuests or not comm.RequestQuests("ALL", name) then
        notice("The bridge could not request quests for " .. name .. ".")
    end
end

local rowsByUnit = {}
local function updateRosterLabel(row)
    local member = row.member
    local role = member.isPlayer and "You" or roleFor(member.name)
    if settings().showRosterLevel then
        local level = UnitLevel(member.unit)
        if level and level > 0 then role = role .. ":" .. level end
    end
    local text = member.name .. " (" .. role .. ")"
    if row.name.label:GetText() ~= text then row.name.label:SetText(text) end
end

local function updateHealth(row)
    if settings().showHealthBars == false then
        row.name.health:SetWidth(row.name:GetWidth() - 2)
        row.name.health:Show()
        return
    end
    local unit = row.member.unit
    local maximum = UnitHealthMax(unit)
    local fraction = maximum > 0 and math.min(1, math.max(0, UnitHealth(unit) / maximum)) or 0
    if fraction == 0 then
        row.name.health:Hide()
    else
        row.name.health:SetWidth((row.name:GetWidth() - 2) * fraction)
        row.name.health:Show()
    end
end

local function setRow(row, member)
    row.member = member
    if not member then row:Hide(); return end
    local color = RAID_CLASS_COLORS[member.class] or {r = 0.4, g = 0.4, b = 0.4}
    row.name:SetBackdropColor(color.r * 0.14, color.g * 0.14, color.b * 0.14, 1)
    row.name.health:SetVertexColor(color.r * 0.52, color.g * 0.52, color.b * 0.52, 1)
    rowsByUnit[member.unit] = row
    updateHealth(row)
    row.name:SetBackdropBorderColor(color.r, color.g, color.b, 1)
    updateRosterLabel(row)
    local snapshot = member.isPlayer and playerBags(false) or snapshots[member.name]
    row.bags.count:SetText(snapshot and tostring(snapshot.free) or "?")
    row:Show()
end

local function icon(row, index, texture, description, action)
    local button = CreateFrame("Button", nil, row)
    button:SetPoint("LEFT", row.name, "RIGHT", 3 + (index - 1) * 24, 0)
    button:SetSize(22, 22)
    button:SetNormalTexture("Interface\\Icons\\" .. texture)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    if index == 2 then button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    button:SetScript("OnClick", function(_, mouseButton)
        local member = row.member
        if not member then return end
        if member.isPlayer then
            if index == 1 then OpenAllBags()
            elseif index == 2 then discardPlayer(mouseButton)
            else ToggleFrame(QuestLogFrame) end
        elseif partyMember(member.name) then
            action(member.name, mouseButton)
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(description)
        local member = row.member
        if index == 2 and member then
            discardHover = {button = self, name = member.name, isPlayer = member.isPlayer}
            if not member.isPlayer and not freshSnapshot(member.name) then queueSnapshot(member.name) end
            refreshDiscardPreview()
            return
        end
        if index == 1 and member then
            local snapshot = member.isPlayer and playerBags(false) or snapshots[member.name]
            if not member.isPlayer and (not snapshot or GetTime() - snapshot.at >= 15) then queueSnapshot(member.name) end
            GameTooltip:AddLine(snapshot and snapshot.free .. " free slots at last scan" or "Inventory pending", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        if discardHover and discardHover.button == self then discardHover = nil end
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    return button
end

local function drawDock()
    local config = settings()
    local player
    if config.showSelf then
        local name = UnitName("player")
        local _, class = UnitClass("player")
        if name then player = {name = name, class = class, unit = "player", isPlayer = true} end
    end
    local offset = player and 1 or 0
    local length = math.min(40, #roster) + offset
    local width = healthBarDimension("healthBarWidth", config.healthBarWidth)
    local height = healthBarDimension("healthBarHeight", config.healthBarHeight)
    local columnWidth = width + 80
    local rowHeight = math.max(22, height) + 3
    dock:SetSize(math.max(180, math.ceil(length / 10) * columnWidth), 21 + math.max(1, math.min(length, 10)) * rowHeight)
    for i = 1, length do
        if not slots[i] then
            local row = CreateFrame("Frame", nil, dock)
            row.name = CreateFrame("Button", nil, row)
            row.name:SetPoint("LEFT")
            row.name:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
            row.name.health = row.name:CreateTexture(nil, "ARTWORK")
            row.name.health:SetTexture("Interface\\Buttons\\WHITE8X8")
            row.name.health:SetPoint("TOPLEFT", 1, -1)
            row.name.health:SetPoint("BOTTOMLEFT", 1, 1)
            row.name.label = row.name:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name.label:SetAllPoints()
            row.name:SetScript("OnClick", function()
                local member = row.member
                if member and not member.isPlayer then
                    selected, page, lightweight = member.name, "main", false
                    render()
                    frame:Show()
                end
            end)
            row.bags = icon(row, 1, "INV_Misc_Bag_08", "Open bags", function(name) openBags(name) end)
            row.bags.count = row.bags:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            row.bags.count:SetPoint("BOTTOMRIGHT", -1, 1)
            icon(row, 2, "INV_Misc_Bone_01", "Discard the lowest-value grey or eligible white stack", discard)
            icon(row, 3, "INV_Misc_Book_09", "Open quests", showQuests)
            slots[i] = row
        end
        local row = slots[i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", math.floor((i - 1) / 10) * columnWidth, -20 - ((i - 1) % 10) * rowHeight)
        row:SetSize(columnWidth - 4, rowHeight - 2)
        row.name:SetSize(width, height)
    end
    wipe(rowsByUnit)
    for i, row in ipairs(slots) do
        setRow(row, i <= length and ((player and i == 1 and player) or roster[i - offset]) or nil)
    end
    handle:SetText(length > 0 and "Bot roster" or "No group members")
end

refreshRosterAppearance = function()
    if dock:IsShown() then drawDock() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PARTY_MEMBERS_CHANGED")
events:RegisterEvent("RAID_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, prefix, message, channel, sender)
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local row = rowsByUnit[prefix]
        if row then updateHealth(row) end
        return
    end
    if event == "BAG_UPDATE" then
        local row = rowsByUnit.player
        if dock:IsShown() and row then row.bags.count:SetText(tostring(playerBags(false).free)) end
        return
    end
    if event ~= "CHAT_MSG_ADDON" then
        if event == "PLAYER_ENTERING_WORLD" then
            if discardJob then discardJob.cancelled = true end
            snapshots, queued, active, discardRequest = {}, {}, nil, nil
        end
        if checkAutoDockAfterGroupChange then checkAutoDockAfterGroupChange(false) end
        if not dock:IsShown() then return end
        refreshRoster()
        for _, member in ipairs(roster) do if not snapshots[member.name] then queueSnapshot(member.name) end end
        drawDock()
        nextRoles = 0
        return
    end
    if not active or prefix ~= "MBOT" or channel ~= "WHISPER" or not sender or sender:gsub("%-.*$", "") ~= UnitName("player") then return end
    local f = {}
    for field in (message .. "~"):gmatch("(.-)~") do f[#f + 1] = field end
    if f[2] ~= active.name or f[3] ~= active.token then return end
    local op = f[1]
    if op == "INV_EXACT_BEGIN" then
        if active.begun then active.invalid = true end
        active.begun = true
    elseif op == "INV_EXACT_ERROR" then
        active.invalid = true
    elseif op == "INV_BAG" and active.begun and (f[4] == "BACKPACK" or f[4] == "BAG") then
        local bag, first, size = tonumber(f[5]), tonumber(f[6]), tonumber(f[7])
        if not bag or not first or not size or first < 0 or size < 0 or first + size > 256 or active.bags[bag] then
            active.invalid = true
        else
            active.bags[bag] = {first = first, size = size}
            active.capacity = active.capacity + size
        end
    elseif op == "INV_ITEM_LOC" and active.begun then
        local bag, slot, id, count = tonumber(f[4]), tonumber(f[5]), tonumber(f[6]), tonumber(f[7])
        local range = bag and active.bags[bag]
        if range and slot and slot >= range.first and slot < range.first + range.size then
            local key = bag * 256 + (slot or 0)
            if not id or id <= 0 or not count or count <= 0 or active.seen[key] then
                active.invalid = true
            else
                active.seen[key] = true
                active.items[#active.items + 1] = {bag = bag, slot = slot, id = id, count = count}
            end
        end
    elseif op == "INV_EXACT_END" then
        local snapshot = active
        active = nil
        if snapshot.begun and not snapshot.invalid and snapshot.bags[255] and partyMember(snapshot.name) then
            snapshot.at = GetTime()
            snapshot.free = snapshot.capacity - #snapshot.items
            snapshots[snapshot.name] = snapshot
            if discardHover and discardHover.name == snapshot.name then refreshDiscardPreview() end
            if discardRequest == snapshot.name and dock:IsShown() then offerDiscard(snapshot, bulkRequested) end
        elseif discardRequest == snapshot.name then notice("Could not read that bot's bags.") end
        if discardRequest == snapshot.name then discardRequest = nil end
        if dock:IsShown() then drawDock() end
    end
end)

local previousDestroy = MultiBot.OnBridgeInventoryItemDestroyResult
MultiBot.OnBridgeInventoryItemDestroyResult = function(name, result, reason, bag, slot, id, request)
    if request and request.token == destroyToken then
        destroyToken = nil
        local job = discardJob
        local item = job and job.items[job.index]
        if item and result == "OK" then
            job.count = job.count + item.count
            job.stacks = job.stacks + 1
            job.total = job.total + item.value
            notice("Discarded " .. item.count .. " x " .. (item.link or item.name) .. " from " .. name
                .. " (" .. coin(item.unitValue) .. " each, " .. coin(item.value) .. " total).")
            job.index = job.index + 1
            if job.items[job.index] then
                MultiBot.TimerAfter(0.35, function() if discardJob == job then sendNextDiscard() end end)
            else
                finishDiscard()
            end
        elseif job then
            finishDiscard(tostring(reason or "bridge error"))
        end
    end
    if previousDestroy then previousDestroy(name, result, reason, bag, slot, id, request) end
end

local elapsed = 0
dock:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.25 then return end
    elapsed = 0
    local comm, now = MultiBot.Comm, GetTime()
    if discardHover and discardHover.retryAt and now >= discardHover.retryAt then
        discardHover.retryAt = nil
        refreshDiscardPreview()
    end
    if active and now >= active.deadline then
        if discardRequest == active.name then discardRequest = nil; notice("The bag request timed out.") end
        active = nil
    end
    if not MultiBot.bridge or not MultiBot.bridge.connected or not comm then return end
    if now >= nextRoles then
        nextRoles = now + 30
        if #roster > 0 and comm.RequestStates then comm.RequestStates() end
    end
    for _, row in ipairs(slots) do
        if row.member then updateRosterLabel(row) end
    end
    if active or now < nextSend then return end
    if not MultiBot.bridge.inventoryExactCapable then return end
    local name = discardRequest or next(queued)
    if not name then return end
    queued[name] = nil
    if not partyMember(name) then
        if discardRequest == name then discardRequest = nil end
        return
    end
    sequence = sequence + 1
    local token = "mbar" .. math.floor(now * 1000) .. "x" .. sequence
    active = {name = name, token = token, deadline = now + 5, capacity = 0, bags = {}, items = {}, seen = {}}
    nextSend = now + 0.85
    -- Keep roster scans private and match the WHISPER response listener.
    SendAddonMessage("MBOT", "GET~INVENTORY_EXACT~" .. name .. "~" .. token, "WHISPER", UnitName("player"))
end)

handle:SetScript("OnClick", function()
    if not settings().keepCompactTogether then dock:Hide() end
    refreshRoster()
    page, selected, lightweight = "characters", nil, false
    status:SetText("")
    render()
    frame:Show()
end)

dockClose:SetScript("OnClick", function() dock:Hide() end)
local function updateHealthEvents()
    if dock:IsShown() and settings().showHealthBars ~= false then
        events:RegisterEvent("UNIT_HEALTH")
        events:RegisterEvent("UNIT_MAXHEALTH")
    else
        events:UnregisterEvent("UNIT_HEALTH")
        events:UnregisterEvent("UNIT_MAXHEALTH")
    end
end

dock:SetScript("OnShow", updateHealthEvents)
dock:SetScript("OnHide", function()
    events:UnregisterEvent("UNIT_HEALTH")
    events:UnregisterEvent("UNIT_MAXHEALTH")
    if discardJob then discardJob.cancelled = true end
    queued, active, discardRequest = {}, nil, nil
    if discardHover and GameTooltip:GetOwner() == discardHover.button then GameTooltip:Hide() end
    discardHover = nil
    StaticPopup_Hide("MULTIBOT_ACTION_LIST_DISCARD")
    StaticPopup_Hide("MULTIBOT_ACTION_LIST_SELF_DISCARD")
end)

local function showDock(fromAuto)
    autoOpened = fromAuto == true
    restoreDockPosition()
    settings()
    refreshRoster()
    snapshots, nextRoles = {}, 0
    for _, member in ipairs(roster) do queueSnapshot(member.name) end
    drawDock()
    dock:Show()
    if refreshCompactControls then refreshCompactControls() end
end

-- The bridge roster identifies controlled bots; ordinary player-only groups never auto-open.
local previousBots = {}
syncAutoDock = function(reset)
    if reset then previousBots = {} end
    if not settings().autoRoster then previousBots = {}; return end
    refreshRoster()
    if #roster == 0 then
        previousBots = {}
        if autoOpened and dock:IsShown() then dock:Hide() end
        return GetNumPartyMembers() > 0 or GetNumRaidMembers() > 1
    end
    local bridge = MultiBot and MultiBot.bridge
    if not bridge or not bridge.connected or type(bridge.roster) ~= "table" then return true end
    local known = {}
    for _, entry in ipairs(bridge.roster) do
        if type(entry) == "table" and type(entry.name) == "string" then known[entry.name:lower()] = true end
    end
    local current, added, found, unknown = {}, false, false, false
    for _, member in ipairs(roster) do
        local key = member.name:lower()
        if known[key] then
            current[key], found = true, true
            if not previousBots[key] then added = true end
        else
            unknown = true
        end
    end
    previousBots = current
    if added and not dock:IsShown() then showDock(true)
    elseif not found and autoOpened and dock:IsShown() then dock:Hide() end
    return unknown
end

-- An invite can reach the party UI before the bridge knows the new member.
-- Retry the unit list once, and refresh the bridge roster only for unresolved members.
local groupCheck = 0
checkAutoDockAfterGroupChange = function(reset)
    groupCheck = groupCheck + 1
    local generation = groupCheck
    syncAutoDock(reset)
    if not settings().autoRoster then return end

    local function retry()
        if groupCheck ~= generation or not syncAutoDock(false) then return false end
        local bridge, comm = MultiBot.bridge, MultiBot.Comm
        if bridge and bridge.connected and comm and comm.RequestRoster then comm.RequestRoster() end
        return true
    end
    MultiBot.TimerAfter(0.2, function()
        if retry() then MultiBot.TimerAfter(1, retry) end
    end)
end
if MultiBot and MultiBot.Comm and type(MultiBot.Comm.ApplyRosterPayload) == "function" then
    hooksecurefunc(MultiBot.Comm, "ApplyRosterPayload", function() syncAutoDock(false) end)
end

local confirmToggle = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
confirmToggle:SetPoint("BOTTOMLEFT", 23, 36)
confirmToggle:SetSize(22, 22)
local confirmLabel = confirmToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
confirmLabel:SetPoint("LEFT", confirmToggle, "RIGHT", 3, 0)
confirmLabel:SetText("Confirm item discard")
confirmToggle:SetScript("OnShow", function(self) self:SetChecked(settings().confirmDiscard ~= false) end)
confirmToggle:SetScript("OnClick", function(self)
    settings().confirmDiscard = not not self:GetChecked()
end)
hooksecurefunc(partyShortcut, "Show", function() confirmToggle:Show() end)
hooksecurefunc(partyShortcut, "Hide", function() confirmToggle:Hide() end)
if not partyShortcut:IsShown() then confirmToggle:Hide() end

local healthToggle = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
healthToggle:SetPoint("LEFT", confirmToggle, "LEFT", 146, 0)
healthToggle:SetSize(22, 22)
local healthLabel = healthToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
healthLabel:SetPoint("LEFT", healthToggle, "RIGHT", 3, 0)
healthLabel:SetText("Show health bars")
healthToggle:SetScript("OnShow", function(self) self:SetChecked(settings().showHealthBars ~= false) end)
healthToggle:SetScript("OnClick", function(self)
    settings().showHealthBars = not not self:GetChecked()
    updateHealthEvents()
    if dock:IsShown() then drawDock() end
end)
hooksecurefunc(partyShortcut, "Show", function() healthToggle:Show() end)
hooksecurefunc(partyShortcut, "Hide", function() healthToggle:Hide() end)
if not partyShortcut:IsShown() then healthToggle:Hide() end

local dockButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
dockButton:SetPoint("RIGHT", partyShortcut, "LEFT", -5, 0)
dockButton:SetSize(94, 22)
dockButton:SetText("Compact roster")
dockButton:SetScript("OnClick", function() if not settings().keepCompactTogether then frame:Hide() end; showDock() end)
hooksecurefunc(partyShortcut, "Show", function() dockButton:Show() end)
hooksecurefunc(partyShortcut, "Hide", function() dockButton:Hide() end)
if not partyShortcut:IsShown() then dockButton:Hide() end

SLASH_MULTIBOTACTIONLISTROSTER1 = "/mbroster"
SlashCmdList.MULTIBOTACTIONLISTROSTER = function()
    if dock:IsShown() then dock:Hide() else showDock() end
end

-- Compact party commands are an independent window from the roster.
local function toggleCompactCommands()
    if page == "commands" and lightweight and frame:IsShown() then frame:Hide(); return end
    if not settings().keepCompactTogether then dock:Hide() end
    refreshRoster()
    page, selected, lightweight, partyCommands = "commands", nil, true, true
    status:SetText("")
    render()
    frame:Show()
end
local rosterDivider = dock:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
rosterDivider:SetPoint("TOPLEFT", 88, -3)
rosterDivider:SetText("||")
local rosterCommands = CreateFrame("Button", nil, dock)
rosterCommands:SetNormalFontObject(GameFontNormalSmall)
rosterCommands:SetHighlightFontObject(GameFontHighlightSmall)
rosterCommands:SetPoint("TOPLEFT", 94, 0)
rosterCommands:SetSize(64, 18)
rosterCommands:SetText("Commands")
rosterCommands:SetScript("OnClick", toggleCompactCommands)
refreshCompactControls = function()
    local enabled = settings().keepCompactTogether
    handle:SetWidth(enabled and 88 or 150)
    if enabled then rosterDivider:Show(); rosterCommands:Show() else rosterDivider:Hide(); rosterCommands:Hide() end
end
SLASH_MULTIBOTACTIONLISTCOMMANDS1 = "/mbcommands"
SlashCmdList.MULTIBOTACTIONLISTCOMMANDS = toggleCompactCommands
