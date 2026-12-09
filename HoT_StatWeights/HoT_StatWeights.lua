local stats = {"Intellect", "Strength", "Agility", "Spirit", "Stamina", "Haste", "Crit", "Spell Power", "Hit",
    "Spell Damage", "Spell Penetration", "Mana per 5", "Life Leech"}
local secondaryTokens = {
    Haste = "ITEM_MOD_HASTE_RATING_SHORT", Crit = "ITEM_MOD_CRIT_RATING_SHORT",
    ["Spell Power"] = "ITEM_MOD_SPELL_POWER_SHORT", Hit = "ITEM_MOD_HIT_RATING_SHORT",
    ["Spell Damage"] = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
    ["Spell Penetration"] = "ITEM_MOD_SPELL_PENETRATION_SHORT",
    ["Mana per 5"] = "ITEM_MOD_MANA_REGENERATION_SHORT",
    ["Life Leech"] = "ITEM_MOD_LIFE_LEECH_RATING_SHORT",
}
local weights, window, refreshCatalog, readAltRanges
local minimapButton
local primaryCount = 5
local pool = {}
local known, statByToken, titles = {}, {}, {}
for i, stat in ipairs(stats) do
    pool[stat] = i <= primaryCount and "main" or "secondary"
    known[stat] = true
    statByToken[secondaryTokens[stat] or ("ITEM_MOD_" .. stat:upper() .. "_SHORT")] = stat
end
local aliases = {
    ["spell power"] = "Spell Power",
    ["spell damage"] = "Spell Damage", ["bonus damage"] = "Spell Damage",
    ["spell penetration"] = "Spell Penetration", ["mana per 5 sec"] = "Mana per 5",
    ["mana per 5"] = "Mana per 5", ["life leech rating"] = "Life Leech",
    ["health leech rating"] = "Life Leech", ["life leech"] = "Life Leech",
    ["restores mana per 5 sec"] = "Mana per 5", ["haste rating"] = "Haste",
    ["critical strike rating"] = "Crit", ["hit rating"] = "Hit",
    ["% increased armor"] = "Armor%",
}

local function registerStat(token)
    if statByToken[token] then return statByToken[token] end
    local raw = token:match("^ITEM_MOD_(.+)_SHORT$")
    if not raw and not token:match("^RESISTANCE%d+_NAME$") then return end
    local title = _G[token]
    if type(title) ~= "string" then title = (raw or token):gsub("_", " "):lower() end
    local stat = aliases[title:lower()] or token
    statByToken[token] = stat
    if not known[stat] then
        known[stat] = true
        pool[stat] = "secondary"
        titles[stat] = title
        stats[#stats + 1] = stat
        weights[stat] = tonumber(weights[stat]) or 0
    end
    return stat
end

local function weightTotals()
    local total = {main = 0, secondary = 0}
    for _, stat in ipairs(stats) do
        local group = pool[stat]
        if group == "main" or weights.confirmed[stat] then
            total[group] = total[group] + weights[stat]
        end
    end
    return total
end

local armorTypes = {Any=true, Cloth=true, Leather=true, Mail=true, Plate=true}

local function buildChecksum(text)
    local sum = 0
    for i = 1, #text do sum = (sum * 31 + text:byte(i)) % 65521 end
    return string.format("%04X", sum)
end

local function encodeKey(key)
    return (key:gsub("[^%w_:%- ]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function exportBuild()
    local entries = {}
    for _, stat in ipairs(stats) do
        if weights[stat] > 0 and (pool[stat] == "main" or weights.confirmed[stat]) then
            entries[#entries+1] = encodeKey(stat) .. "=" .. weights[stat]
        end
    end
    table.sort(entries)
    local body = table.concat({"HOTSW1", weights.armorType or "Any", weights.armorPriority,
        table.concat(entries, ";")}, "/")
    return body .. "#" .. buildChecksum(body)
end

local function importBuild(code)
    local body, check = code:match("^%s*(HOTSW1/[^#]*)#(%x%x%x%x)%s*$")
    if not body or buildChecksum(body) ~= check:upper() then return false end
    local armor, priority, entries = body:match("^HOTSW1/(%a+)/(%d+)/([^/]*)$")
    priority = tonumber(priority)
    if not armorTypes[armor] or not priority or priority > 10 then return false end
    local incoming = {}
    if entries ~= "" then
        for field in (entries .. ";"):gmatch("(.-);") do
            local raw, value = field:match("^(.+)=(%d+)$")
            value = tonumber(value)
            if not raw or not value or value < 1 or value > 10 then return false end
            local stat = raw:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex,16)) end)
            if #stat > 256 or stat:find("[%c|]") or encodeKey(stat) ~= raw or incoming[stat] then return false end
            if not known[stat] and not (stat:match("^roll:.+") or stat:match("^ITEM_MOD_[A-Z0-9_]+_SHORT$")
                or stat:match("^RESISTANCE%d+_NAME$")) then return false end
            incoming[stat] = value
        end
    end
    -- Validate the complete code before changing this character's settings.
    for _, stat in ipairs(stats) do weights[stat] = 0 end
    for stat, value in pairs(incoming) do
        if not known[stat] then
            known[stat], pool[stat] = true, "secondary"
            titles[stat] = _G[stat] or stat:gsub("^roll:", ""):gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " ")
            stats[#stats+1] = stat
        end
        if pool[stat] == "secondary" then weights.confirmed[stat] = titles[stat] or stat end
        weights[stat] = value
    end
    weights.armorType, weights.armorPriority = armor, priority
    return true
end

local function openSettings()
    if window then
        if window:IsShown() then window:Hide() else window:Show() end
        return
    end
    window = CreateFrame("Frame", "HoTStatWeightsSettings", UIParent)
    local minW, minH = 620, 630
    local bannerHeight = 100
    local scale = math.min(1, (UIParent:GetWidth()-20)/minW, (UIParent:GetHeight()-20)/(minH+bannerHeight))
    local maxW, maxH = (UIParent:GetWidth()-20)/scale, (UIParent:GetHeight()-20)/scale-bannerHeight
    local size = weights.windowSize or {}
    window:SetResizable(true)
    window:SetMinResize(minW, minH)
    window:SetMaxResize(maxW, maxH)
    window:SetSize(math.max(minW, math.min(maxW, tonumber(size.width) or 720)),
        math.max(minH, math.min(maxH, tonumber(size.height) or 620)))
    window:SetPoint("CENTER", UIParent, "CENTER", 0, -bannerHeight/2)
    window:SetFrameStrata("DIALOG")
    window:SetScale(scale)
    window:SetClampedToScreen(true)
    window:SetClampRectInsets(0, 0, bannerHeight, 0)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    local shell = CreateFrame("Frame", nil, window)
    shell:SetFrameLevel(window:GetFrameLevel())
    shell:SetPoint("TOPLEFT", window, "TOPLEFT", 0, bannerHeight)
    shell:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT")
    shell:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize=14, insets={left=3,right=3,top=3,bottom=3}})
    shell:SetBackdropColor(0.025, 0.067, 0.072, 0.99)
    shell:SetBackdropBorderColor(0.82, 0.65, 0.36)
    -- Sample the unlettered lower-right corner of the crest. Mirrored edges
    -- keep the grain continuous, including the partial tiles along the frame.
    local crestPath = "Interface\\AddOns\\HoT_StatWeights\\TwilightCrest.blp"
    local grain = {}
    local function layoutGrain(width, height)
        local used = 0
        local tileW, tileH = 148, 135
        local innerW, innerH = width - 12, height + bannerHeight - 12
        for y = 0, math.ceil(innerH / tileH) - 1 do
            for x = 0, math.ceil(innerW / tileW) - 1 do
                used = used + 1
                local tile = grain[used]
                if not tile then
                    tile = shell:CreateTexture(nil, "ARTWORK")
                    tile:SetTexture(crestPath)
                    grain[used] = tile
                end
                local w = math.min(tileW, innerW - x * tileW)
                local h = math.min(tileH, innerH - y * tileH)
                local u, du = 0.88, 0.115
                local v, dv = 0.70, 0.29
                if x % 2 == 1 then u, du = u + du, -du end
                if y % 2 == 1 then v, dv = v + dv, -dv end
                tile:SetTexCoord(u, u + du * w / tileW, v, v + dv * h / tileH)
                tile:SetSize(w, h)
                tile:SetPoint("TOPLEFT", shell, "TOPLEFT", 6 + x * tileW, -6 - y * tileH)
                tile:Show()
            end
        end
        for i = used + 1, #grain do grain[i]:Hide() end
    end
    local function surface(parent, r, g, b, alpha)
        local texture = parent:CreateTexture(nil, "BACKGROUND")
        texture:SetTexture(r, g, b, alpha)
        texture:SetAllPoints()
        return texture
    end
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 6, 0)
    header:SetPoint("TOPRIGHT", -6, 0)
    header:SetHeight(105)
    local banner = CreateFrame("Frame", nil, window)
    banner:SetPoint("BOTTOMLEFT", window, "TOPLEFT", 6, 0)
    banner:SetPoint("BOTTOMRIGHT", window, "TOPRIGHT", -6, 0)
    banner:SetHeight(bannerHeight-6)
    local crest = banner:CreateTexture(nil, "OVERLAY")
    crest:SetTexture(crestPath)
    crest:SetSize(252, 94)
    crest:SetPoint("CENTER")
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", shell, "TOPRIGHT", -4, -4)
    table.insert(UISpecialFrames, window:GetName())

    local function fontSize(label, size)
        local path, _, flags = label:GetFont()
        label:SetFont(path, size, flags)
        label:SetShadowOffset(1, -1)
    end
    local function caption(parent, font, text, x, y)
        local label = parent:CreateFontString(nil, "OVERLAY", font)
        label:SetPoint("TOPLEFT", x, -y)
        fontSize(label, font == "GameFontNormalLarge" and 21 or 17)
        label:SetText(text)
        return label
    end
    local function divider()
        local texture = window:CreateTexture(nil, "ARTWORK")
        texture:SetTexture(0.55, 0.45, 0.29, 0.55)
        texture:SetHeight(1)
        texture:SetPoint("TOPLEFT", 24, -106)
        texture:SetPoint("TOPRIGHT", -24, -106)
    end
    local heading = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOP", header, "TOP", 0, -6)
    heading:SetText("Build Score")
    fontSize(heading, 43)
    heading:SetTextColor(1, 0.85, 0.56)
    local rules = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    rules:SetPoint("TOP", heading, "BOTTOM", 0, -4)
    fontSize(rules, 17)
    rules:SetJustifyH("CENTER")
    rules:SetText("Priority 1–10   ·   0 = off\nEach group shares 100%.")
    divider()
    local mainPage = CreateFrame("Frame", nil, window)
    mainPage:SetAllPoints()
    local minimapCheck = CreateFrame("CheckButton", nil, mainPage, "UICheckButtonTemplate")
    minimapCheck:SetSize(28, 28)
    minimapCheck:SetPoint("BOTTOMLEFT", 25, 12)
    local minimapLabel = minimapCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    minimapLabel:SetPoint("LEFT", minimapCheck, "RIGHT", 4, 0)
    minimapLabel:SetText("Show minimap button  |cffcedbd9(/hotsw)|r")
    fontSize(minimapLabel, 17)
    minimapCheck:SetHitRectInsets(0, -minimapLabel:GetStringWidth()-5, 0, 0)
    minimapCheck:SetChecked(weights.showMinimapButton)
    minimapCheck:SetScript("OnClick", function(self)
        weights.showMinimapButton = self:GetChecked() and true or false
        if weights.showMinimapButton then minimapButton:Show() else minimapButton:Hide() end
    end)
    local formula = CreateFrame("Frame", nil, mainPage)
    formula:SetHeight(132)
    surface(formula, 0.055, 0.135, 0.14, 0.90)
    caption(formula, "GameFontNormalLarge", "How Build Score is calculated", 14, 9)
    caption(formula, "GameFontHighlight", "Build Score = (weighted stats + armor points) × type bonus.", 14, 39)
    caption(formula, "GameFontHighlight", "Pool share = stat priority / total priority in its own group.", 14, 63)
    local example = caption(formula, "GameFontHighlight", "", 14, 89)
    example:SetJustifyH("LEFT")
    local secondaryPage = CreateFrame("Frame", nil, window)
    secondaryPage:SetAllPoints()
    local armorPage = CreateFrame("Frame", nil, window)
    armorPage:SetAllPoints()
    local function priorityRow(row, name)
        row.name = caption(row, "GameFontHighlight", "", 12, 4)
        fontSize(row.name, 20)
        row.name:SetWidth(math.max(1, row:GetWidth()-82))
        row.name:SetJustifyH("LEFT")
        row.value = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.value:SetPoint("TOPRIGHT", -12, -4)
        fontSize(row.value, 20)
        local slider = CreateFrame("Slider", name, row)
        slider:SetOrientation("HORIZONTAL")
        slider:SetPoint("TOPLEFT", 12, -25)
        slider:SetSize(math.max(1, row:GetWidth()-24), 24)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = slider:GetThumbTexture()
        thumb:SetDrawLayer("OVERLAY")
        thumb:SetSize(10, 19)
        thumb:SetVertexColor(1, 0.84, 0.49)
        local rail = slider:CreateTexture(nil, "BACKGROUND")
        rail:SetTexture(0.40, 0.53, 0.54, 1)
        rail:SetHeight(10)
        rail:SetPoint("LEFT", 4, 0)
        rail:SetPoint("RIGHT", -4, 0)
        local groove = slider:CreateTexture(nil, "BORDER")
        groove:SetTexture(0.14, 0.22, 0.24, 1)
        groove:SetPoint("TOPLEFT", rail, "TOPLEFT", 1, -1)
        groove:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", -1, 1)
        row.fill = slider:CreateTexture(nil, "ARTWORK")
        row.fill:SetTexture(0.12, 0.79, 0.72, 1)
        row.fill:SetPoint("LEFT", groove, "LEFT")
        row.fill:SetHeight(8)
        slider:SetMinMaxValues(0, 10)
        slider:SetValueStep(1)
        return slider
    end
    local function armorPanel(y, height)
        local panel = CreateFrame("Frame", nil, armorPage)
        panel:SetPoint("TOPLEFT", 25, -y)
        panel:SetPoint("TOPRIGHT", -29, -y)
        panel:SetHeight(height)
        surface(panel, 0.080, 0.145, 0.15, 0.96)
        return panel
    end
    local typePanel = armorPanel(166, 100)
    fontSize(caption(typePanel, "GameFontHighlight", "Preferred armor type", 12, 4), 20)
    local choices = {}
    local function selectType(choice)
        weights.armorType = choice
        for kind, button in pairs(choices) do
            local active = kind == choice
            button.face:SetTexture(0.08, active and 0.30 or 0.11, active and 0.30 or 0.12, 1)
            button.mark:SetAlpha(active and 1 or 0)
        end
    end
    for i, kind in ipairs({"Any", "Cloth", "Leather", "Mail", "Plate"}) do
        local button = CreateFrame("Button", nil, typePanel)
        button:SetHeight(38)
        button.face = surface(button, 0.08, 0.11, 0.12, 1)
        button.mark = button:CreateTexture(nil, "ARTWORK")
        button.mark:SetTexture(0.91, 0.74, 0.40, 1)
        button.mark:SetHeight(2)
        button.mark:SetPoint("BOTTOMLEFT")
        button.mark:SetPoint("BOTTOMRIGHT")
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("CENTER")
        label:SetText(kind)
        fontSize(label, 19)
        button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        button:SetScript("OnClick", function() selectType(kind) end)
        button.index = i
        choices[kind] = button
    end
    selectType(weights.armorType or "Any")
    local armorRow = armorPanel(276, 48)
    local armorSlider = priorityRow(armorRow, "HoTArmorPrioritySlider")
    armorRow.name:SetText("Armor priority")
    local explanation = armorPanel(340, 132)
    caption(explanation, "GameFontNormalLarge", "How armor affects Build Score", 14, 9)
    caption(explanation, "GameFontHighlight", "Armor points = item Armor × priority / 100.", 14, 39)
    caption(explanation, "GameFontHighlight", "Matching body armor gains 10% on its final Build Score.", 14, 63)
    local armorExample = caption(explanation, "GameFontHighlight", "", 14, 89)
    local function paintArmor()
        local value = weights.armorPriority
        armorRow.value:SetFormattedText("%d   |cffd6e5e3/ 10|r", value)
        armorRow.fill:SetWidth(math.max(1, (armorSlider:GetWidth()-10)*value/10))
        armorRow.fill:SetAlpha(value > 0 and 1 or 0)
        armorExample:SetFormattedText("Example: 100 Armor = |cffffd166%d build points|r", value)
    end
    armorSlider:SetValue(weights.armorPriority)
    armorSlider:SetScript("OnValueChanged", function(_, value)
        weights.armorPriority = math.floor(value + 0.5)
        paintArmor()
    end)
    local tabs = {}
    local pages = {mainPage, secondaryPage, armorPage}
    local function selectPage(index)
        for i, tab in ipairs(tabs) do
            local active = i == index
            if active then pages[i]:Show(); tab:Disable() else pages[i]:Hide(); tab:Enable() end
            tab.face:SetTexture(0.08, active and 0.30 or 0.13, active and 0.30 or 0.14, 1)
            tab.mark:SetAlpha(active and 1 or 0.15)
        end
    end
    local tabX = 24
    for i, label in ipairs({"Main Stats", "Secondary Stats", "Armor"}) do
        local tab = CreateFrame("Button", nil, window)
        local width = ({118, 155, 83})[i]
        tab:SetSize(width, 36)
        tab:SetPoint("TOPLEFT", tabX, -116)
        tabX = tabX + width + 6
        tab.face = surface(tab, 0.06, 0.13, 0.14, 1)
        tab.mark = tab:CreateTexture(nil, "ARTWORK")
        tab.mark:SetTexture(0.91, 0.74, 0.40, 1)
        tab.mark:SetHeight(2)
        tab.mark:SetPoint("BOTTOMLEFT")
        tab.mark:SetPoint("BOTTOMRIGHT")
        local title = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("CENTER")
        title:SetText(label)
        fontSize(title, 19)
        tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        tab:SetScript("OnClick", function() selectPage(i) end)
        tabs[i] = tab
    end
    local function textField(parent, name)
        local box = CreateFrame("EditBox", name, parent)
        box:SetAutoFocus(false)
        box:SetFontObject(GameFontHighlight)
        local path, _, flags = box:GetFont()
        box:SetFont(path, 18, flags)
        box:SetTextInsets(10, 10, 0, 0)
        box:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1})
        box:SetBackdropColor(0.018, 0.045, 0.05, 1)
        box:SetBackdropBorderColor(0.39, 0.52, 0.51)
        box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(0.91, 0.74, 0.40) end)
        box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(0.39, 0.52, 0.51) end)
        return box
    end
    local search = textField(secondaryPage, "HoTStatWeightsSearchBox")
    search:SetSize(186, 32)
    search:SetPoint("TOPRIGHT", -27, -118)
    local placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    placeholder:SetPoint("LEFT", 10, 0)
    fontSize(placeholder, 18)
    placeholder:SetText("Search stats")
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local help = CreateFrame("Frame", nil, secondaryPage)
    help:SetPoint("BOTTOMLEFT", 24, 18)
    help:SetPoint("BOTTOMRIGHT", -36, 18)
    help:SetHeight(100)
    surface(help, 0.055, 0.135, 0.14, 0.90)
    caption(help, "GameFontNormal", "Discovering secondary stats", 12, 6)
    local instructions = caption(help, "GameFontHighlight", "Hover over gear with a roll range to discover new secondary stats.\nSet a stat's priority above 0 to include it in your Build Score.", 12, 33)
    instructions:SetPoint("BOTTOMRIGHT", help, "BOTTOMRIGHT", -12, 5)
    instructions:SetWordWrap(true)
    instructions:SetJustifyV("TOP")
    instructions:SetJustifyH("LEFT")

    local listBottom = 18 + help:GetHeight() + 10
    local list = CreateFrame("Frame", nil, secondaryPage)
    list:SetPoint("TOPLEFT", 24, -166)
    list:SetPoint("BOTTOMRIGHT", -58, listBottom)
    list:EnableMouseWheel(true)
    local bar = CreateFrame("Slider", "HoTStatWeightsListBar", secondaryPage, "UIPanelScrollBarTemplate")
    bar:SetPoint("TOPRIGHT", -26, -183)
    bar:SetWidth(16)
    bar:SetPoint("BOTTOMRIGHT", -26, listBottom + 18)
    bar:SetValueStep(1)
    -- The template's OnValueChanged scrolls the bar's parent as if it were a ScrollFrame, which it isn't here.
    -- Replace it before the first layout; the list is redrawn by refresh (set below).
    bar:SetScript("OnValueChanged", nil)
    local empty = caption(list, "GameFontDisable", "No matching stats", 5, 8)
    local rows, results = {}, {}
    local visible = 7
    local updating = false
    local function refresh()
        updating = true
        local totals = weightTotals()
        local main, secondary
        for _, stat in ipairs(stats) do
            if weights[stat] > 0 then
                if pool[stat] == "main" and (not main or weights[stat] > weights[main]) then
                    main = stat
                elseif pool[stat] == "secondary" and weights.confirmed[stat]
                    and (not secondary or weights[stat] > weights[secondary]) then
                    secondary = stat
                end
            end
        end
        local terms, points = {}, 0
        if main then
            terms[#terms + 1] = "40 " .. main
            points = 40 * weights[main] / totals.main
        end
        if secondary then
            terms[#terms + 1] = "20 " .. (titles[secondary] or secondary)
            points = points + 20 * weights[secondary] / totals.secondary
        end
        if #terms > 0 then
            example:SetFormattedText("Example: %s = |cffffd166%.1f points|r", table.concat(terms, " + "), points)
        else
            example:SetText("Set a priority above 0 to see an example.")
        end
        local offset = math.floor(bar:GetValue() + 0.5)
        for i, row in ipairs(rows) do
            local stat
            if i <= primaryCount then stat = stats[i]
            elseif i <= primaryCount + visible then stat = results[offset + i - primaryCount] end
            row.stat = stat
            if stat then
                local value = weights[stat]
                local total = totals[pool[stat]]
                row.name:SetText(titles[stat] or stat)
                row.value:SetFormattedText("%d   |cffd6e5e3%.1f%%|r", value, total > 0 and value * 100 / total or 0)
                row.slider:SetValue(value)
                row.fill:SetWidth(math.max(1, (row.slider:GetWidth()-10) * value / 10))
                row.fill:SetAlpha(value > 0 and 1 or 0)
                row:Show()
            else
                row:Hide()
            end
        end
        updating = false
    end
    local function scroll(_, delta)
        bar:SetValue(bar:GetValue() - delta * 2)
    end
    list:SetScript("OnMouseWheel", scroll)
    local function createRow(i)
        local main = i <= primaryCount
        local row = CreateFrame("Frame", nil, main and mainPage or list)
        row:SetSize(main and 466 or 430, 48)
        row:SetPoint("TOPLEFT", main and 25 or 3, main and (-166 - (i-1)*60) or (-(i-primaryCount-1)*54))
        surface(row, 0.080, 0.145, 0.15, i%2 == 0 and 0.98 or 0.93)
        local slider = priorityRow(row, "HoTBuildWeightSlider" .. i)
        slider:SetScript("OnValueChanged", function(_, value)
            if updating or not row.stat then return end
            weights[row.stat] = math.floor(value + 0.5)
            refresh()
        end)
        if not main then
            slider:EnableMouseWheel(true)
            slider:SetScript("OnMouseWheel", scroll)
        end
        row.slider = slider
        rows[i] = row
    end
    local function resizeLayout()
        local w, h = window:GetWidth(), window:GetHeight()
        layoutGrain(w, h)
        local choiceWidth = (w-54-24-4*6)/5
        for _, button in pairs(choices) do
            button:SetWidth(choiceWidth)
            button:SetPoint("TOPLEFT", 12+(button.index-1)*(choiceWidth+6), -44)
        end
        armorRow.name:SetWidth(w-179)
        armorSlider:SetWidth(w-78)
        paintArmor()
        local mainSpacing = math.min(68, (h - 406) / (primaryCount - 1))
        formula:SetPoint("TOPLEFT", 25, -(166 + (primaryCount-1)*mainSpacing + 60))
        formula:SetWidth(w-50)
        example:SetWidth(w-80)
        visible = math.max(1, math.floor((h - 166 - listBottom) / 54))
        for i = #rows + 1, primaryCount + visible do createRow(i) end
        for i, row in ipairs(rows) do
            local main = i <= primaryCount
            row:SetWidth(w - (main and 54 or 90))
            row.slider:SetWidth(row:GetWidth()-24)
            row.name:SetWidth(row:GetWidth()-125)
            if main then
                row:SetPoint("TOPLEFT", 25, -166 - (i-1)*mainSpacing)
            end
        end
        local limit = math.max(0, #results-visible)
        bar:SetMinMaxValues(0, limit)
        bar:SetValue(math.min(limit, bar:GetValue()))
        if limit > 0 then bar:Show() else bar:Hide() end
        refresh()
    end
    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(24, 24)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetFrameLevel(window:GetFrameLevel()+5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function finishResize()
        if not grip.sizing then return end
        window:StopMovingOrSizing()
        grip.sizing = nil
        weights.windowSize = {width = math.floor(window:GetWidth()+0.5), height = math.floor(window:GetHeight()+0.5)}
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            grip.sizing = true
            window:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", finishResize)
    window:SetScript("OnHide", finishResize)
    window:SetScript("OnSizeChanged", resizeLayout)
    resizeLayout()
    local function filter()
        local query = search:GetText():lower()
        if query == "" then placeholder:Show() else placeholder:Hide() end
        results = {}
        for i = primaryCount + 1, #stats do
            local stat = stats[i]
            if weights.confirmed[stat] and (titles[stat] or stat):lower():find(query, 1, true) then
                results[#results+1] = stat
            end
        end
        table.sort(results, function(a,b)
            local left, right = titles[a] or a, titles[b] or b
            if left == right then return a < b end
            return left:lower() < right:lower()
        end)
        bar:SetMinMaxValues(0, math.max(0, #results-visible))
        bar:SetValue(0)
        if #results > visible then bar:Show() else bar:Hide() end
        empty:SetText(query == "" and "No secondary stats discovered yet." or "No matching stats")
        if #results == 0 then empty:Show() else empty:Hide() end
        refresh()
    end
    bar:SetScript("OnValueChanged", refresh)
    local share = CreateFrame("Frame", nil, mainPage)
    share:SetFrameLevel(window:GetFrameLevel()+15)
    share:SetSize(550, 178)
    share:SetPoint("CENTER")
    share:EnableMouse(true)
    share:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize=14, insets={left=3,right=3,top=3,bottom=3}})
    share:SetBackdropColor(0.025, 0.075, 0.08, 1)
    share:SetBackdropBorderColor(0.82, 0.65, 0.36)
    local shareTitle = caption(share, "GameFontNormalLarge", "", 16, 14)
    local shareHint = caption(share, "GameFontHighlight", "", 16, 47)
    local codeBox = textField(share, "HoTStatWeightsBuildCodeBox")
    codeBox:SetHeight(38)
    codeBox:SetPoint("TOPLEFT", 16, -80)
    codeBox:SetPoint("TOPRIGHT", -16, -80)
    codeBox:SetScript("OnEscapePressed", function() share:Hide() end)
    share:SetScript("OnHide", function(self) codeBox:ClearFocus(); self:Hide() end)
    local function shareButton(parent, text, callback)
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetSize(116, 30)
        b:SetText(text)
        b:SetScript("OnClick", callback)
        return b
    end
    local dismiss = shareButton(share, "Close", function() share:Hide() end)
    dismiss:SetPoint("BOTTOMRIGHT", -14, 14)
    local apply = shareButton(share, "Apply build", function()
        if not importBuild(codeBox:GetText()) then
            shareHint:SetText("Invalid or incomplete code. Paste the full HOTSW1 code.")
            return
        end
        selectType(weights.armorType)
        armorSlider:SetValue(weights.armorPriority)
        paintArmor()
        filter()
        share:Hide()
        print("HoT Stat Weights: Build imported.")
    end)
    apply:SetPoint("RIGHT", dismiss, "LEFT", -8, 0)
    local function openShare(importing)
        share:Show()
        shareTitle:SetText(importing and "Import build" or "Export build")
        shareHint:SetText(importing and "Paste a code to replace this character's build weights." or "Press Ctrl+C to copy your build code.")
        if importing then apply:Show() else apply:Hide() end
        codeBox:SetText(importing and "" or exportBuild())
        codeBox:SetFocus()
        codeBox:SetCursorPosition(0)
        codeBox:HighlightText()
    end
    share:Hide()
    local importButton = shareButton(mainPage, "Import build", function() openShare(true) end)
    importButton:SetPoint("BOTTOMRIGHT", -35, 12)
    local exportButton = shareButton(mainPage, "Export build", function() openShare(false) end)
    exportButton:SetPoint("RIGHT", importButton, "LEFT", -8, 0)
    search:SetScript("OnTextChanged", filter)
    selectPage(1)
    window:SetScript("OnShow", filter)
    refreshCatalog = filter
    filter()
    window:Show()
end

SLASH_HOTBUILDWEIGHTS1 = "/hotsw"
SlashCmdList.HOTBUILDWEIGHTS = openSettings

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
    HoTBuildWeights = HoTBuildWeights or {}
    weights = HoTBuildWeights
    if weights.Stamina == nil then weights.Stamina = weights.ITEM_MOD_STAMINA_SHORT end
    weights.ITEM_MOD_STAMINA_SHORT = nil
    weights.confirmed = weights.confirmed or {}
    local duplicates = {}
    for stat, label in pairs(weights.confirmed) do
        if stat ~= "Spell Power" and (stat == "roll:spell power" or
            (type(label) == "string" and label:lower():match("^%s*spell power%s*$"))) then
            duplicates[#duplicates + 1] = stat
        end
    end
    for _, stat in ipairs(duplicates) do
        weights["Spell Power"] = math.max(tonumber(weights["Spell Power"]) or 0, tonumber(weights[stat]) or 0)
        weights.confirmed["Spell Power"] = "Spell Power"
        weights[stat], weights.confirmed[stat] = nil, nil
    end
    for stat, label in pairs(weights.confirmed) do
        if not known[stat] then
            known[stat], pool[stat], titles[stat] = true, "secondary", label
            stats[#stats + 1] = stat
        end
    end
    for _, stat in ipairs(stats) do
        local value = tonumber(weights[stat]) or 0
        if weights.scale ~= 10 and value > 0 then value = math.max(1, value / 10) end
        weights[stat] = math.max(0, math.min(10, math.floor(value + 0.5)))
    end
    weights.scale = 10
    weights.armorPriority = math.max(0, math.min(10, math.floor(tonumber(weights.armorPriority) or 0)))
    if weights.showMinimapButton == nil then weights.showMinimapButton = true end
    minimapButton = CreateFrame("Button", "HoTStatWeightsMinimapButton", Minimap)
    minimapButton:SetSize(32, 32)
    -- Drag it around the edge of the minimap; the angle is saved per character.
    local function placeMinimapButton()
        local angle = math.rad(tonumber(weights.minimapAngle) or 225)
        local radius = Minimap:GetWidth() / 2 + 5
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    placeMinimapButton()
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            weights.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
            placeMinimapButton()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    minimapButton:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    local ring = minimapButton:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    minimapButton:SetScript("OnClick", openSettings)
    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("HoT Stat Weights")
        GameTooltip:AddLine("Click to open settings.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move around the minimap.", 1, 1, 1)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if not weights.showMinimapButton then minimapButton:Hide() end
end)

local slots = {
    INVTYPE_HEAD=1, INVTYPE_NECK=2, INVTYPE_SHOULDER=3, INVTYPE_BODY=4,
    INVTYPE_CHEST=5, INVTYPE_ROBE=5, INVTYPE_WAIST=6, INVTYPE_LEGS=7,
    INVTYPE_FEET=8, INVTYPE_WRIST=9, INVTYPE_HAND=10, INVTYPE_FINGER=11,
    INVTYPE_TRINKET=13, INVTYPE_CLOAK=15, INVTYPE_WEAPON=16, INVTYPE_2HWEAPON=16,
    INVTYPE_WEAPONMAINHAND=16, INVTYPE_WEAPONOFFHAND=17, INVTYPE_SHIELD=17,
    INVTYPE_HOLDABLE=17, INVTYPE_RANGED=18, INVTYPE_RANGEDRIGHT=18,
    INVTYPE_THROWN=18, INVTYPE_RELIC=18,
}

local function rollName(label)
    local name = label:lower():gsub("^%s+", ""):gsub("%s+$", "")
    return (aliases[name] or name):lower()
end

-- Roll ranges. HoT adds them to item tooltips only while its "show roll ranges without Alt" setting
-- (GetItemRollRangesAlwaysShown, cvar itemRollRangesAlwaysShown) is on or Alt is held. Read them from a
-- hidden tooltip, turning the setting on only while that tooltip is built, so the player's own setting and
-- HoT's visible tooltips stay as they are.
local function rangesShown()
    if GetItemRollRangesAlwaysShown then return GetItemRollRangesAlwaysShown() and true or false end
    local ok, value = pcall(GetCVar, "itemRollRangesAlwaysShown")
    return ok and tostring(value) == "1"
end

local function setRangesShown(on)
    if SetItemRollRangesAlwaysShown then
        SetItemRollRangesAlwaysShown(on)
    else
        pcall(SetCVar, "itemRollRangesAlwaysShown", on and "1" or "0")
    end
end

local scanner
local function scanRolls(link)
    scanner = scanner or CreateFrame("GameTooltip", "HoTBuildRollScanner", UIParent, "GameTooltipTemplate")
    local wasShown = rangesShown()
    if not wasShown then setRangesShown(true) end
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    local ok = pcall(scanner.SetHyperlink, scanner, link)
    if not wasShown then setRangesShown(false) end
    local rows, readable, rolls = {}, 0, {}
    if ok then rows, readable, rolls = readAltRanges(scanner) end
    scanner:Hide()
    return rows, readable, rolls
end

local armorSlots = {INVTYPE_HEAD=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true, INVTYPE_ROBE=true,
    INVTYPE_WRIST=true, INVTYPE_HAND=true, INVTYPE_WAIST=true, INVTYPE_LEGS=true, INVTYPE_FEET=true}
local function score(link, total)
    local name, _, _, _, _, _, subtype, _, loc = GetItemInfo(link)
    if not name then return end
    local values = GetItemStats(link)
    if not values then return end
    local sum = 0
    local spellPower
    for token, value in pairs(values) do
        local stat = registerStat(token)
        if stat and (pool[stat] == "main" or weights.confirmed[stat]) and weights[stat] > 0 and type(value) == "number" then
            if stat == "Spell Power" then
                spellPower = math.max(spellPower or 0, value)
            else
                sum = sum + weights[stat] * value / total[pool[stat]]
            end
        end
    end
    for stat in pairs(weights.confirmed) do
        if (stat:sub(1,5) == "roll:" or (stat == "Spell Power" and not spellPower)) and weights[stat] > 0 then
            local _, _, rolls = scanRolls(link)
            for _, roll in ipairs(rolls) do
                local name = rollName(roll.label)
                local key = "roll:" .. name
                if name == "spell power" then
                    spellPower = spellPower or roll.value
                elseif weights.confirmed[key] then
                    sum = sum + weights[key] * roll.value / total.secondary
                end
            end
            break
        end
    end
    if spellPower and weights.confirmed["Spell Power"] and weights["Spell Power"] > 0 then
        sum = sum + weights["Spell Power"] * spellPower / total.secondary
    end
    local armor = values.RESISTANCE0_NAME or values.ITEM_MOD_ARMOR_SHORT or 0
    sum = sum + armor * weights.armorPriority / 100
    if armorSlots[loc] and weights.armorType == subtype then return sum * 1.10 end
    return sum
end

local function equipped(slot, total)
    local link = GetInventoryItemLink("player", slot)
    if link then return score(link, total), link end
    if not GetInventoryItemID("player", slot) then return 0 end
end

local function baseline(link, loc, slot, total)
    local first, firstLink = equipped(slot, total)
    if first == nil or firstLink == link then return first end
    if loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" then
        local other, otherLink = equipped(slot + 1, total)
        if other == nil or otherLink == link then return other end
        return math.min(first, other)
    end
    if slot == 16 or slot == 17 then
        local main = GetInventoryItemLink("player", 16)
        local mainLoc = main and select(9, GetItemInfo(main))
        local dual = CanDualWield and CanDualWield()
        local off, offLink = equipped(17, total)
        if offLink == link then return off end
        -- An equipped two-hander plus an off-hand indicates a dual-wield two-hand setup.
        local twoHandPair = mainLoc == "INVTYPE_2HWEAPON" and offLink
        if loc == "INVTYPE_2HWEAPON" and not twoHandPair then
            if off == nil then return end
            return first + off
        elseif (loc == "INVTYPE_WEAPON" and dual and mainLoc ~= "INVTYPE_2HWEAPON") or
                (loc == "INVTYPE_2HWEAPON" and twoHandPair) then
            if off == nil then return end
            return math.min(first, off)
        elseif slot == 17 and mainLoc == "INVTYPE_2HWEAPON" and not offLink then
            return score(main, total)
        end
    end
    return first
end

local function addBuildScore(tip, link)
    if not weights then return end
    local total = weightTotals()
    local loc = select(9, GetItemInfo(link))
    local slot = slots[loc]
    if not slot then return end
    local value = score(link, total)
    if total.main == 0 and total.secondary == 0 and weights.armorPriority == 0 then return end
    if value == nil then return end
    local current = baseline(link, loc, slot, total)
    local text = string.format("%.1f", value)
    tip.hotBuildPoints = text
    if current ~= nil and tip ~= ShoppingTooltip1 and tip ~= ShoppingTooltip2 then
        local difference = value - current
        local color = difference > 0 and "6de681" or difference < 0 and "ff7777" or "aaaaaa"
        local change = current > 0 and string.format("%+.1f%%", difference * 100 / current)
            or string.format("%+.1f pts", difference)
        text = string.format("%s   |cff%s(%s)|r", text, color, change)
    end
    tip:AddDoubleLine("Build Score", text, 1, 0.82, 0.35, 1, 1, 1)
    tip.hotBuildRow = tip:NumLines()
end

local frame = CreateFrame("Frame")

readAltRanges = function(tip)
    local rows = {}
    local rolls = {}
    local readable = 0
    for i = 1, tip:NumLines() do
        local parts = {}
        for _, side in ipairs({"Left", "Right"}) do
            local font = _G[tip:GetName() .. "Text" .. side .. i]
            local text = font and font:IsShown() and font:GetText()
            if text then parts[#parts + 1] = text end
        end
        local line = table.concat(parts, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line:match("^Stat Weights") or line == "Stat Rolls" then break end
        if line:find("%S") then readable = readable + 1 end
        local normalized = line:gsub("–", "-"):gsub("—", "-")
        local prefix, low, high, suffix = normalized:match("^(.-)%s*[%(%[]%s*([%+%-]?%d+%.?%d*)%%?%s*%-%s*([%+%-]?%d+%.?%d*)%%?%s*[%)%]](.*)$")
        if prefix then
            rows[#rows + 1] = line
            local before, amount, after = prefix:match("^(.-)([%+%-]?%d+%.?%d*)(.*)$")
            local value = tonumber(amount)
            low, high = tonumber(low), tonumber(high)
            local baseValue = value
            local isDps = prefix:lower():find("damage per second", 1, true)
            if value then
                local bonus = suffix:match("^%s*%+%s*(%d+%.?%d*)")
                if bonus and (isDps or value > high) then
                    baseValue = tonumber(string.format("%.1f", value - tonumber(bonus)))
                end
            end
            if baseValue and low <= baseValue and baseValue <= high then
                local label = (before .. after):gsub("^%s*%+?%s*", ""):gsub("%s+$", ""):gsub("%s+", " ")
                if isDps then label = "DPS" end
                if label ~= "" then
                    rolls[#rolls + 1] = {label = label, value = value, baseValue = baseValue, low = low, high = high}
                end
            end
        end
    end
    return rows, readable, rolls
end

local function rollColor(percent)
    if percent >= 90 then return "ff8000" end
    if percent >= 70 then return "a335ee" end
    if percent >= 50 then return "0070dd" end
    if percent >= 30 then return "1eff00" end
    if percent >= 15 then return "ffffff" end
    return "9d9d9d"
end

local function addRollRow(tip, label, prefix, value, r, g, b)
    local artifact = ITEM_QUALITY_COLORS[6]
    if not value then
        local fixed = prefix ~= "" and (artifact.hex .. prefix .. "|rFixed") or "Fixed"
        tip:AddDoubleLine(label, fixed, r, g, b, 1, 1, 1)
        return
    end
    local percent = tonumber(string.format("%.0f", value))
    local color = rollColor(percent)
    local width, gap = 54, 9
    tip:AddDoubleLine(label, " ", r, g, b, 1, 1, 1)
    local row = tip:NumLines()
    local anchor = _G[tip:GetName() .. "TextRight" .. row]
    if not anchor then return end
    tip.hotBars = tip.hotBars or {}
    local bar = tip.hotBars[row]
    if not bar then
        bar = CreateFrame("Frame", nil, tip)
        bar:SetSize(width, 7)
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetTexture(0.06, 0.06, 0.07, 1)
        track:SetAllPoints()
        bar.fill = bar:CreateTexture(nil, "ARTWORK")
        bar.fill:SetPoint("LEFT", 1, 0)
        bar.fill:SetHeight(5)
        bar.percent = bar:CreateFontString(nil, "OVERLAY")
        bar.maximum = bar:CreateFontString(nil, "OVERLAY")
        bar.maximum:SetPoint("RIGHT", bar, "LEFT", -gap, 0)
        tip.hotBars[row] = bar
    end
    bar:ClearAllPoints()
    bar.percent:SetFont(anchor:GetFont())
    bar.maximum:SetFont(anchor:GetFont())
    bar.maximum:SetTextColor(artifact.r, artifact.g, artifact.b)
    bar.maximum:SetText(prefix:match("^%S*"))
    bar.percent:SetText("100%")
    local column = math.ceil(bar.percent:GetStringWidth())
    bar:SetPoint("RIGHT", anchor, "RIGHT", -column-gap, 0)
    bar.percent:SetPoint("RIGHT", anchor, "RIGHT")
    bar.percent:SetFormattedText("|cff%s%d%%|r", color, percent)
    -- Let the native tooltip measure an invisible ASCII run. The visible columns are separate regions.
    bar.anchor = anchor
    bar.originalAlpha = anchor:GetAlpha()
    anchor:SetAlpha(0)
    anchor:SetText("0000")
    local unit = math.max(1, anchor:GetStringWidth()/4)
    local needed = math.max(28, bar.maximum:GetStringWidth()) + gap*2 + width + column
    anchor:SetText(string.rep("0", math.ceil(needed/unit)))
    bar.fill:SetTexture(tonumber(color:sub(1,2),16)/255, tonumber(color:sub(3,4),16)/255,
        tonumber(color:sub(5,6),16)/255, 1)
    if percent > 0 then
        bar.fill:SetWidth((width-2) * math.min(percent, 100) / 100)
        bar.fill:Show()
    else
        bar.fill:Hide()
    end
    bar:Show()
end

local function displayRolls(tip, rolls)
    if not rolls or tip.hotRollPositions then return end
    tip.hotRollPositions = true
    tip:AddLine(" ")
    tip:AddLine("Stat Rolls", 0.7, 0.8, 1)
    local total, count = 0, 0
    for _, roll in ipairs(rolls) do
        local percent
        if roll.high > roll.low then
            percent = 100 * ((roll.baseValue or roll.value) - roll.low) / (roll.high - roll.low)
            total = total + percent
            count = count + 1
        end
        local label = roll.label:lower():find("damage per second", 1, true) and "DPS" or roll.label
        addRollRow(tip, label, string.format("%g   ", roll.high), percent, 1, 1, 1)
    end
    tip:AddLine(" ")
    addRollRow(tip, "Overall Roll", "", count > 0 and total / count or nil, 1, 0.82, 0.35)
end

local function captureRolls(tip)
    local _, link = tip:GetItem()
    if not link then return end
    local _, _, rolls = scanRolls(link)
    if #rolls == 0 then
        -- HoT asks the server for an item's roll data the first time it's needed. GetItemStatGroup marks the
        -- item so HOT_ITEM_STAT_GROUP_UPDATE fires when the data arrives (see the event handler below).
        if GetItemStatGroup then GetItemStatGroup(link) end
        return
    end
    local loc = select(9, GetItemInfo(link))
    if weights and slots[loc] then
        local names = {}
        for token in pairs(GetItemStats(link) or {}) do
            local stat = registerStat(token)
            if stat then
                names[rollName(titles[stat] or stat)] = stat
                if type(_G[token]) == "string" then names[rollName(_G[token])] = stat end
            end
        end
        local changed = false
        for _, roll in ipairs(rolls) do
            local name = rollName(roll.label)
            local key = names[name]
            if roll.high > roll.low and name ~= "armor" and name ~= "dps"
                and pool[key] ~= "main" and pool[roll.label] ~= "main" then
                local fallback = "roll:" .. name
                if name == "spell power" then
                    key = "Spell Power"
                elseif weights.confirmed[fallback] or not key then
                    key = fallback
                end
                if not weights.confirmed[key] then
                    weights.confirmed[key] = titles[key] or (known[key] and key) or roll.label
                    if not known[key] then
                        known[key], pool[key], titles[key] = true, "secondary", roll.label
                        stats[#stats + 1] = key
                        weights[key] = 0
                    end
                    changed = true
                end
            end
        end
        if changed and window and window:IsShown() then refreshCatalog() end
    end
    displayRolls(tip, rolls)
    return true
end

local function tooltip(tip)
    if tip.hotRollShown then return end
    local _, link = tip:GetItem()
    if not link or select(9, GetItemInfo(link)) == "INVTYPE_TABARD" then return end
    tip.hotRollShown = true
    tip.hotAltRead = captureRolls(tip)
    tip.hotRangeAttempts = 0
    addBuildScore(tip, link)
end

-- Roll data can arrive from the server a moment after the first hover: try again a few times.
local function pollAlt(tip, elapsed)
    if not tip.hotRollShown or tip.hotAltRead then return end
    if tip.hotRangeAttempts >= 20 then return end
    tip.hotAltWait = (tip.hotAltWait or 0) + elapsed
    if tip.hotAltWait < 0.25 then return end
    tip.hotAltWait = 0
    tip.hotRangeAttempts = tip.hotRangeAttempts + 1
    tip.hotAltRead = captureRolls(tip)
    if tip.hotAltRead then tip:Show() end
end

local hookedTips = {}

-- Roll data arrived for an item: show its rolls in any open tooltip that is still waiting for them.
local rollData = CreateFrame("Frame")
pcall(rollData.RegisterEvent, rollData, "HOT_ITEM_STAT_GROUP_UPDATE")
rollData:SetScript("OnEvent", function(_, _, itemId)
    for _, tip in ipairs(hookedTips) do
        if tip:IsShown() and tip.hotRollShown and not tip.hotAltRead then
            local _, link = tip:GetItem()
            if link and tonumber(link:match("item:(%d+)")) == tonumber(itemId) then
                tip.hotAltRead = captureRolls(tip)
                if tip.hotAltRead then tip:Show() end
            end
        end
    end
end)

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    for _, tip in ipairs({GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2}) do
        tip:HookScript("OnTooltipCleared", function(t)
            if t.hotBars then
                for _, bar in pairs(t.hotBars) do
                    if bar.anchor then
                        bar.anchor:SetAlpha(bar.originalAlpha)
                        bar.anchor = nil
                    end
                    bar:Hide()
                end
            end
            t.hotBuildRow, t.hotBuildPoints = nil, nil
            t.hotRollShown = nil
            t.hotRollPositions, t.hotAltRead, t.hotAltWait = nil, nil, nil
        end)
        hookedTips[#hookedTips + 1] = tip
        tip:HookScript("OnTooltipSetItem", tooltip)
        -- The setter identifies the actual equipment slot even when a bag copy has the same link.
        hooksecurefunc(tip, "SetInventoryItem", function(t, unit, slot)
            if not t.hotBuildRow or not UnitIsUnit(unit, "player") or slot < 1 or slot > 19 then return end
            local right = _G[t:GetName() .. "TextRight" .. t.hotBuildRow]
            if right then right:SetText(t.hotBuildPoints) end
        end)
        tip:HookScript("OnUpdate", pollAlt)
    end
end)
